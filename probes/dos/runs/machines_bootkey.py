#!/usr/bin/env python3
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
"""D-MSWEEP: which key, held from power-on, skips a machine's built-in software, so MSX-DOS boots.

The National FS-4600F / FS-4700F and the Panasonic FS-A1F start their built-in software (a word processor, A1
Cockpit) at power-on and have no firmware switch for openMSX's `firmwareswitch`. Per machine and candidate key:
boot the release's layout -- zerobas's blank disk with our two files (--base cb --subject build; no DOSDISK) -- with the key held for the first 10 s
(session_probe SW, SWEEP_BOOTKEYS), and see whether MSX-DOS reaches A> within 20 s of booting (SWEEP_BOOTWAIT).
The keys are named by their MSX keyboard-matrix row and bit (the MSX standard matrix). The keys tried are the
ones the MSX Wiki names (2026-12-19): the FS-A1F skips A1 Cockpit with DEL held during boot; the FS-4600F /
FS-4700F skip their menu only by DIP switches, which openMSX does not emulate (CTRL+STOP on the FS-4600F only
keeps its drawing program from starting) -- tried here with nothing held, as a baseline.

    make dos && python3 -u probes/dos/runs/machines_bootkey.py [machine ...]
Output as committed: evidence/machines_bootkey_20261219.out
"""
import os
import subprocess
import sys

REPO = os.path.dirname(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))))
sys.path.insert(0, os.path.join(REPO, "probes", "lib"))
import probe_tmp  # noqa: E402
T = os.path.join(probe_tmp.ROOT, "msweep", "bootkey")
KEYS = {"Panasonic_FS-A1F": [("none", None), ("DEL", "8:0x08")],
        "National_FS-4600F": [("none", None), ("CTRL+STOP", "6:0x02 7:0x10")],
        "National_FS-4700F": [("none", None)]}
MACHINES = list(KEYS)


def main():
    machines = sys.argv[1:] or MACHINES
    os.makedirs(T, exist_ok=True)
    script = os.path.join(T, "wait.txt")
    open(script, "w").write("S:\n")
    for m in machines:
        print(f"######## {m}", flush=True)
        for name, key in KEYS.get(m, [("none", None)]):
            env = dict(os.environ, SWEEP_MACHINE=m, SWEEP_CLOCK="1", SWEEP_BOOTWAIT="20",
                       SWEEP_BOOTKEYS=key or "")
            log = os.path.join(T, f"{m}_{name.replace('/', '_')}.log")
            with open(log, "w") as f:
                subprocess.run([sys.executable, "-u", "probes/dos/session_probe.py", "SW", "--base", "cb",
                                "--subject", os.path.join(REPO, "build"), "--script", script],
                               cwd=REPO, env=env, stdout=f, stderr=subprocess.STDOUT)
            text = open(log, errors="replace").read()
            booted = "boot TIMEOUT" not in text and "A>" in text
            dos = "MSX-DOS version" in text or "COMMAND version" in text
            print(f"  {name:10s} {'A> (MSX-DOS booted)' if booted else 'no A>' + (' (DOS text seen)' if dos else '')}",
                  flush=True)


if __name__ == "__main__":
    main()
