#!/usr/bin/env python3
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
"""D-DIRKEEP, zerobas's question (2026-12-19): in cmd_progenv's PROGENV A row, how many interrupts pass between the
last disk work before the eject and the FOPEN after it?

PROGENV A prints "E", waits on 08h (the script ejects the disk and types a key), then calls FOPEN (0Fh). The last
disk work before it is COMMAND.COM loading PROGENV.COM. Per machine, cmd_progenv's first steps up to that row run
under Microsoft's pair (DOSDISK; for CB, on zerobas's ROM -- CB_MACHINE, default its 6786e4305 build -- from
zerobas's own blank disk) with every $0005 call timed (always
recorded) and every interrupt at the $0038 vector timed (ZB_IRQ): the interface crossings only. Printed per machine:
the time of COMMAND's last disk call (27h, random block read) before the 08h wait, of the 08h call, of FOPEN, the
interrupts counted from the last disk call to FOPEN, and the screen's answer (a "Not ready" question or R=).

    DOSDISK=<the reference disk> python3 -u probes/dos/runs/dirkeep_gap.py [CF HB M2 CB ...]
    DOSDISK=... python3 -u probes/dos/runs/dirkeep_gap.py --variants [CF HB OURS ...]
CFCB: the CF-3300 booted from the CB base disk (--base cb), the root CB sees -- whether a difference is the ROM's or
the base disk's.
--variants (zerobas's D-DIRKEEPDOS, 2026-12-19): probes/dos/ejectw.asm's three modes instead of PROGENV A -- FOPEN
after a JIFFY wait with no console call (1), after an 08h whose key is already typed (2), after a 09h (3), after a FOPEN of the program's own with the disk in (4); OURS is
our pair on the CF-3300.
    DOSDISK=... python3 -u probes/dos/runs/dirkeep_gap.py --second [--delays 50,55,...] [CF HB ...]
--second (zerobas's second D-DIRKEEPDOS sweep, 2026-12-19): EJECTW 5 nn, the disk left in -- a FOPEN, nn interrupts
(5, 20, 45, 70) with no $0005 call, a second FOPEN: the FDC commands each FOPEN wrote (with Tnn / Snn: the track and sector registers written before them).
Output as committed: evidence/dirkeep_gap_20261219.out, evidence/dirkeep_variants_20261219.out,
evidence/dirkeep_second_20261219.out, evidence/zb_cd8668ff1_20261219.out (CFCB, CB)
"""
import os
import re
import subprocess
import sys

REPO = os.path.dirname(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))))
sys.path.insert(0, os.path.join(REPO, "probes", "lib"))
import probe_tmp  # noqa: E402

T = os.path.join(probe_tmp.ROOT, "dirkeep_gap")
# the FDC command register's addresses, mirrors included (openMSX src/fdc NationalFDC.cc: address & 3FC7h = 3F80h;
# PhilipsFDC.cc: address & 3FFFh = 3FF8h) -- the hardware's, written by whichever disk ROM drives it
NATIONAL = ",".join(f"{b + o:04X}" for b in (0x3F80, 0x7F80) for o in range(0, 0x40, 8))
FDC = {"CF": NATIONAL, "CB": NATIONAL, "CFCB": NATIONAL, "HB": "3FF8,7FF8", "M2": "3FF8,7FF8", "M5": "3FF8,7FF8"}
# --second: the track and sector registers too (command +0, track +1, sector +2 in both FDCs' maps)
FDC_TS = {k: ",".join(f"{int(a, 16) + r:04X}" for a in v.split(",") for r in (0, 1, 2)) for k, v in FDC.items()}
DISK_CALLS = {"0F", "10", "11", "12", "13", "14", "15", "16", "21", "22", "27", "28", "2F", "30"}


def run(k, script, log, fdc=FDC):
    cmd = [sys.executable, "-u", "probes/dos/session_probe.py", k, "--script", script]
    if k == "CB":                                  # Microsoft's pair on zerobas's ROM, its own blank disk
        cmd[4:4] = ["--base", "cb"]
    if k == "CFCB":                                # Microsoft's pair on the CF-3300, from the CB base disk: the same
        cmd[3:4] = ["CF", "--base", "cb"]          # root as CB's (a handful of entries, SIMPLE.BAS not there)
    if k == "OURS":                                # ours on the CF-3300
        cmd = [sys.executable, "-u", "probes/dos/session_probe.py", "CF", "--subject", os.path.join(REPO, "build"),
               "--script", script]
    with open(log, "w") as f:
        subprocess.run(cmd, cwd=REPO, stdout=f, stderr=subprocess.STDOUT,
                       env=dict(os.environ, ZB_IRQ="0:900", ZB_FDCW=fdc.get(k, NATIONAL),
                                CB_MACHINE=os.environ.get("CB_MACHINE", "ZBDOS_6786e4305")))


def judge(k, log, mark):
    """the program's FOPEN (DE = 8100h): the FDC commands and interrupts before it, its calls, the screen's answer"""
    calls, irqs, fdcw = [], [], []
    for ln in open(log, errors="replace"):
        if " FDCW " in ln:
            fdcw.append((float(re.findall(r"t=([\d.]+)", ln)[-1]), ln.split()[-1]))
            continue
        if " IRQ " in ln:
            irqs.append(float(re.findall(r"t=([\d.]+)", ln)[-1]))
            continue
        f = ln.split()
        if len(f) >= 5 and f[0] == "CL" and f[2] == "0005":
            calls.append((float(f[1][2:]), f[3][2:], f[4][3:]))
    fo = [i for i, (t, c, de) in enumerate(calls) if c == "0F" and de == "8100"]
    if not fo:
        return f"{k}: no FOPEN of the program's FCB seen ({log})"
    w = fo[-1]
    fopen = calls[w][0]
    before = [(t, v) for t, v in fdcw if t < fopen]
    lastw = before[-1] if before else (None, "")
    between = [c for t, c, de in calls if lastw[0] is not None and lastw[0] < t < fopen]
    after = [(t, v) for t, v in fdcw if fopen <= t < fopen + 0.5]
    frames = [t for i, t in enumerate(irqs) if i == 0 or t - irqs[i - 1] > 0.001]   # a frame's IRQ seen twice
    n = sum(1 for t in frames if lastw[0] is not None and lastw[0] < t < fopen)
    tail = open(log, errors="replace").read().split(mark)[-1]
    ans = "Not ready question" if "Not ready" in tail else \
        ("R=" + re.findall(r"R=(\w+)", tail)[0] if "R=" in tail else "?")
    return (f"{k}: last FDC command t={lastw[0]} ({lastw[1]})  FOPEN t={fopen:.4f}\n"
            f"    interrupts from the last FDC command to FOPEN's entry: {n}"
            f"  ({(fopen - lastw[0]) if lastw[0] else 0:.3f} s)\n"
            f"    $0005 calls in between: {' '.join(between) or 'none'}\n"
            f"    FDC commands from FOPEN to 0.5 s after: {' '.join(f'{t:.4f}:{v}' for t, v in after) or 'none'}\n"
            f"    -> {ans}")


def judge2(k, log):
    """EJECTW 5: the two FOPENs (DE = 8100h), the interrupts between them, the FDC commands each wrote (up to the
    next $0005 call)"""
    calls, irqs, fdcw = [], [], []
    for ln in open(log, errors="replace"):
        if " FDCW " in ln:
            fdcw.append((float(re.findall(r"t=([\d.]+)", ln)[-1]), ln.split()[-1]))
        elif " IRQ " in ln:
            irqs.append(float(re.findall(r"t=([\d.]+)", ln)[-1]))
        else:
            f = ln.split()
            if len(f) >= 5 and f[0] == "CL" and f[2] == "0005":
                calls.append((float(f[1][2:]), f[3][2:], f[4][3:]))
    fo = [i for i, (t, c, de) in enumerate(calls) if c == "0F" and de == "8100"]
    if len(fo) < 2:
        return f"{k}: {len(fo)} FOPEN(s) of the program's FCB seen ({log})"
    frames = [t for i, t in enumerate(irqs) if i == 0 or t - irqs[i - 1] > 0.001]   # a frame's IRQ seen twice
    out = [f"{k}:"]
    for n, i in enumerate(fo[-2:], 1):
        t0 = calls[i][0]
        t1 = calls[i + 1][0] if i + 1 < len(calls) else t0 + 1.0
        seq, ncmd = [], 0
        for t, v in fdcw:                       # "XXXX=VV": by the address's low 2 bits, T: track, S: sector, a command
            if t0 <= t < t1:
                a, val = v.split("=")
                r = int(a, 16) & 3
                seq.append(("T" if r == 1 else "S" if r == 2 else "") + val)
                ncmd += r == 0
        out.append(f"    FOPEN {n} t={t0:.4f}: {ncmd} FDC command(s): {' '.join(seq) or 'none'}")
    a, b = calls[fo[-2]][0], calls[fo[-1]][0]
    between = [c for t, c, de in calls if a < t < b]
    out.append(f"    interrupts between the two FOPENs' entries: {sum(1 for t in frames if a < t < b)}"
               f"  ({b - a:.3f} s); $0005 calls between: {' '.join(between) or 'none'}")
    tail = open(log, errors="replace").read()
    out.append("    -> " + ("R=" + re.findall(r"R=(\w+)", tail)[-1] if "R=" in tail else "?"))
    return "\n".join(out)


def ejectw():
    """EJECTW.COM from probes/dos/ejectw.asm, as an F: line"""
    out = os.path.join(T, "EJECTW.COM")
    subprocess.run(["pasmo", "ejectw.asm", out], cwd=os.path.join(REPO, "probes", "dos"), check=True,
                   capture_output=True)
    return "F:EJECTW.COM=" + open(out, "rb").read().hex().upper()


def main():
    args = sys.argv[1:]
    variants = "--variants" in args
    if "--second" in args:
        delays = ["05", "20", "45", "70"]
        if "--delays" in args:                   # --delays 50,55,...: other waits (two digits each)
            i = args.index("--delays")
            delays = ["%02d" % int(d) for d in args[i + 1].split(",")]
            del args[i:i + 2]
        keys = [a for a in args if not a.startswith("--")] or ["CF", "HB"]
        os.makedirs(T, exist_ok=True)
        prog = ejectw()
        for nn in delays:
            script = os.path.join(T, f"ejectw_5_{nn}.txt")
            open(script, "w").write("\n".join([prog, 'F:KEEP.TXT="keep\\r\\n"', "P:", f"K:EJECTW 5 {nn}\\r",
                                               "U:R=", "S:"]) + "\n")
            print(f"######## EJECTW 5 {nn}: {int(nn)} interrupts between the two FOPENs", flush=True)
            for k in keys:
                log = os.path.join(T, f"{k}_second{nn}.log")
                run(k, script, log, FDC_TS)
                print(judge2(k, log), flush=True)
        return
    keys = [a for a in args if not a.startswith("--")] or (["CF", "HB", "OURS"] if variants else ["CF", "HB", "M2", "CB"])
    os.makedirs(T, exist_ok=True)
    if variants:
        prog = ejectw()
        for mode in "1234":
            script = os.path.join(T, f"ejectw_{mode}.txt")
            key = ["K:x"] if mode == "2" else []      # 08h's key, typed during the wait (with the command line,
            open(script, "w").write("\n".join([prog, 'F:KEEP.TXT="keep\\r\\n"', "P:", f"K:EJECTW {mode}\\r",
                                               "U:E", "D:eject"] + key + ["S:"]) + "\n")   # the HBD-F1 lost it)
            print(f"######## EJECTW {mode}", flush=True)
            for k in keys:
                log = os.path.join(T, f"{k}_ejectw{mode}.log")
                run(k, script, log)
                print(judge(k, log, f"EJECTW {mode}"), flush=True)
        return
    lines = open(os.path.join(REPO, "probes", "dos", "runs", "cmd_progenv.txt")).read().split("\n")
    end = lines.index("K:PROGENV A\\r")
    script = os.path.join(T, "progenv_a.txt")
    open(script, "w").write("\n".join(lines[:end + 4] + ["S:"]) + "\n")   # ... K:x, U:Ignore? / its answer
    for k in keys:
        log = os.path.join(T, k + ".log")
        run(k, script, log)
        print(judge(k, log, "PROGENV A"), flush=True)


if __name__ == "__main__":
    main()
