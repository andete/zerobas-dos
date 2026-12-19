#!/usr/bin/env python3
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
"""D-MSWEEP, step 2: our pair against Microsoft's on every openMSX machine that starts here.

Reads msweep_roms.py's machines.json. Per machine (the reference machines CF-3300, NMS 8250 and NMS 8255 left out:
tests/recorded/ covers them) and per smoke script: Microsoft's MSXDOS.SYS + COMMAND.COM recorded on that machine
from $DOSDISK (session_probe key SW, SWEEP_MACHINE = the config; SWEEP_CLOCK / SWEEP_TWO from its <RTC> and drive
count), then both our files on the same disk (--subject), then compare_recorded.py judges ours against that answer,
as subject.sh does against tests/recorded/. A single-sided machine (<singlesided/> in its config) cannot read the
720 KB disks: there both runs boot from the 360 KB blank disk of the release (make_release.single_sided() of
zerobas's cb_formatted disk, --base), Microsoft's two files or ours copied onto it. A timeout in Microsoft's own
run is printed with the verdict: the script did not fit the machine, and an AGREE there proves nothing. The
recordings stay in the temp root.

    DOSDISK=... python3 -u probes/dos/runs/msweep_roms.py
    DOSDISK=... python3 -u probes/dos/runs/msweep_run.py [machine ...] [--scripts a,b,...]
Output as committed: evidence/msweep_run_20261219.out
"""
import json
import os
import subprocess
import sys
import time

REPO = os.path.dirname(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))))
sys.path.insert(0, os.path.join(REPO, "probes", "lib"))
import probe_tmp  # noqa: E402
T = os.path.join(probe_tmp.ROOT, "msweep")
SMOKE = ["cmd_dir", "cmd_type", "cmd_copy", "cmd_progenv", "cmd_edit", "cmd_open_wp", "cmd_attrs", "cmd_wpdel"]
REFS = {"National_CF-3300", "Philips_NMS_8250", "Philips_NMS_8255"}
# keys held from power-on to skip a machine's built-in software (machines_bootkey.py, machines_bootkey_20261219.out)
BOOTKEYS = {"Panasonic_FS-A1F": "8:0x08"}           # DEL: skips A1 Cockpit


def run(cmd, env, log):
    with open(log, "w") as f:
        return subprocess.run(cmd, cwd=REPO, env=env, stdout=f, stderr=subprocess.STDOUT).returncode


def main():
    args = sys.argv[1:]
    scripts = SMOKE
    if "--scripts" in args:
        i = args.index("--scripts")
        scripts = args[i + 1].split(",")
        del args[i:i + 2]
    rows = json.load(open(os.path.join(T, "machines.json")))
    todo = [r for r in rows if r["start"] == "OK" and r["name"] not in REFS and (not args or r["name"] in args)]
    subprocess.run(["make", "-s", "dos"], cwd=REPO, check=True)
    files = os.path.join(T, "files")
    os.makedirs(files, exist_ok=True)
    for n in ("MSXDOS.SYS", "COMMAND.COM"):
        open(os.path.join(files, n), "wb").write(open(os.path.join(REPO, "build", n), "rb").read())
    sys.path.insert(0, os.path.join(REPO, "tools"))
    import gzip
    from make_release import single_sided
    ss_base = os.path.join(T, "base_360k.dsk")
    open(ss_base, "wb").write(single_sided(bytearray(gzip.open(os.path.join(REPO, "tests", "base",
                                                                         "cb_formatted.dsk.gz")).read())))
    print(f"{len(todo)} machines x {len(scripts)} scripts: {' '.join(scripts)}", flush=True)
    for r in todo:
        m = r["name"]
        d = os.path.join(T, m)
        os.makedirs(d, exist_ok=True)
        env = dict(os.environ, SWEEP_MACHINE=m, SWEEP_CLOCK="1" if r["clock"] else "0",
                   SWEEP_TWO="1" if r["drives"] >= 2 else "0", SWEEP_BOOTKEYS=BOOTKEYS.get(m, ""))
        print(f"\n######## {m}  ({r['type']}, {r['fdc']}, {r['drives']} drive(s), clock {int(r['clock'])}, "
              f"mapper {int(r['mapper'])})", flush=True)
        base = ["--base", ss_base] if r.get("single_sided") else []
        for s in scripts:
            t0 = time.time()
            sp = os.path.join("probes", "dos", "runs", s + ".txt")
            ms, ours = os.path.join(d, s + ".ms.json"), os.path.join(d, s + ".ours.json")
            for old in (ms, ours, ms[:-5] + ".log", ours[:-5] + ".log"):   # never judge an earlier run's answer
                if os.path.exists(old):
                    os.remove(old)
            run([sys.executable, "-u", "probes/dos/session_probe.py", "SW", *base, "--script", sp,
                 "--record", ms], env, ms[:-5] + ".log")
            run([sys.executable, "-u", "probes/dos/session_probe.py", "SW", *base, "--subject", files,
                 "--script", sp, "--record", ours], env, ours[:-5] + ".log")
            if not (os.path.exists(ms) and os.path.exists(ours)):
                print(f"{s}: NO RECORDING (see {d}/*.log)", flush=True)
                continue
            p = subprocess.run([sys.executable, "tools/compare_recorded.py", "--wording", "src/wording.json",
                                ms, ours, "SW"], cwd=REPO, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                               text=True)
            lines = p.stdout.rstrip().splitlines()
            to = open(ms[:-5] + ".log", errors="replace").read().count("TIMEOUT")
            flag = f"  [Microsoft's run: {to} timeout(s) -- the script does not fit this machine]" if to else ""
            print(f"{s} ({time.time() - t0:.0f} s): " + (lines[0] if lines else "(no verdict)") + flag, flush=True)
            for ln in lines[1:]:
                print("   " + ln[:220], flush=True)


if __name__ == "__main__":
    main()
