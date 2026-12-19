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
Output as committed: evidence/dirkeep_gap_20261219.out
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
FDC = {"CF": NATIONAL, "CB": NATIONAL, "HB": "3FF8,7FF8", "M2": "3FF8,7FF8", "M5": "3FF8,7FF8"}
DISK_CALLS = {"0F", "10", "11", "12", "13", "14", "15", "16", "21", "22", "27", "28", "2F", "30"}


def main():
    keys = sys.argv[1:] or ["CF", "HB", "M2", "CB"]
    os.makedirs(T, exist_ok=True)
    lines = open(os.path.join(REPO, "probes", "dos", "runs", "cmd_progenv.txt")).read().split("\n")
    end = lines.index("K:PROGENV A\\r")
    script = os.path.join(T, "progenv_a.txt")
    open(script, "w").write("\n".join(lines[:end + 4] + ["S:"]) + "\n")   # ... K:x, U:Ignore? / its answer
    for k in keys:
        log = os.path.join(T, k + ".log")
        cmd = [sys.executable, "-u", "probes/dos/session_probe.py", k, "--script", script]
        if k == "CB":                                  # Microsoft's pair on zerobas's ROM, its own blank disk
            cmd[4:4] = ["--base", "cb"]
        with open(log, "w") as f:
            subprocess.run(cmd, cwd=REPO, env=dict(os.environ, ZB_IRQ="0:900", ZB_FDCW=FDC[k],
                                                CB_MACHINE=os.environ.get("CB_MACHINE", "ZBDOS_6786e4305")), stdout=f, stderr=subprocess.STDOUT)
        calls, irqs, fdcw = [], [], []
        for ln in open(log, errors="replace"):
            if " FDCW " in ln:
                fdcw.append((float(re.findall(r"t=([\d.]+)", ln)[-1]), ln.split()[-1]))
                continue
            if " IRQ " in ln:
                irqs.append(float(re.findall(r"t=([\d.]+)", ln)[-1]))
                continue
            f = ln.split()
            if len(f) >= 4 and f[0] == "CL" and f[2] == "0005":
                calls.append((float(f[1][2:]), f[3][2:]))
        waits = [i for i, (t, c) in enumerate(calls) if c == "08"]
        if not waits:
            print(f"{k}: no 08h wait seen ({log})")
            continue
        w = waits[-1]
        fopen = next((t for t, c in calls[w:] if c == "0F"), None)
        last = max((t for t, c in calls[:w] if c in DISK_CALLS), default=None)
        frames = [t for i, t in enumerate(irqs) if i == 0 or t - irqs[i - 1] > 0.001]   # a frame's IRQ seen twice
        before = [(t, v) for t, v in fdcw if t < calls[w][0]]
        lastw = before[-1] if before else (None, "")
        after = [(t, v) for t, v in fdcw if fopen and calls[w][0] < t < fopen + 0.5]
        n = sum(1 for t in frames if lastw[0] is not None and fopen is not None and lastw[0] < t < fopen)
        text = open(log, errors="replace").read()
        ans = "Not ready question" if "Not ready" in text.split("PROGENV A")[-1] else \
            ("R=" + re.findall(r"R=(\w+)", text.split("PROGENV A")[-1])[0] if "R=" in text.split("PROGENV A")[-1]
             else "?")
        print(f"{k}: last disk call (entry) t={last}  last FDC command t={lastw[0]} ({lastw[1]})  08h t={calls[w][0]:.4f}"
              f"  FOPEN t={fopen}\n    interrupts from the last FDC command to FOPEN's entry: {n}"
              f"  ({(fopen - lastw[0]) if fopen and lastw[0] else 0:.3f} s)"
              f"\n    FDC commands from the 08h wait to 0.5 s after FOPEN: "
              f"{' '.join(f'{t:.4f}:{v}' for t, v in after) or 'none'}\n    -> {ans}", flush=True)


if __name__ == "__main__":
    main()
