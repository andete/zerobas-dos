#!/usr/bin/env python3
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
"""fmkslot -- zerobas's D-DOSWALKS question (2026-12-19): FMAKE over an existing file when a deleted slot lies before
it in the root. Which slot does the new entry take, and is the old one left?

Files of ours, in this slot order: FMKSLOT.COM, FMKA.TXT, FMKX.TXT, FMKB.TXT (6 bytes). DEL FMKA.TXT frees the
slot before FMKX; then FMKSLOT FMKB.TXT (FMAKE + CLOSE, probes/dos/fmkslot.asm) and DIR FMK*.TXT:
    FMKX then FMKB (0 bytes)    -> FMKB kept its own slot
    FMKB (0) then FMKX          -> the new entry took the freed slot, the old one is gone
    FMKB (0), FMKX, FMKB (6)    -> the new entry took the freed slot, the old one is left
Microsoft's pair on the reference machines (DOSDISK), and --subject build for ours, --base cb for a zerobas ROM
(CB_MACHINE). One session per machine; the answer screen per machine.
    DOSDISK=... python3 -u probes/dos/runs/fmkslot.py [CF HB M2 ...] [--subject DIR] [--base cb]
Output as committed: evidence/fmkslot_20261219.out
"""
import os
import re
import subprocess
import sys

REPO = os.path.dirname(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))))
sys.path.insert(0, os.path.join(REPO, "probes", "lib"))
import probe_tmp  # noqa: E402

T = os.path.join(probe_tmp.ROOT, "fmkslot")


def main():
    args = sys.argv[1:]
    extra = []
    for opt in ("--subject", "--base"):
        if opt in args:
            i = args.index(opt)
            extra += args[i:i + 2]
            del args[i:i + 2]
    keys = args or ["CF", "HB", "M2"]
    os.makedirs(T, exist_ok=True)
    com = os.path.join(T, "FMKSLOT.COM")
    subprocess.run(["pasmo", "fmkslot.asm", com], cwd=os.path.join(REPO, "probes", "dos"), check=True,
                   capture_output=True)
    script = os.path.join(T, "fmkslot.txt")
    open(script, "w").write("\n".join([
        "F:FMKSLOT.COM=" + open(com, "rb").read().hex().upper(),
        'F:FMKA.TXT="AAAA\\r\\n"', 'F:FMKX.TXT="XXXX\\r\\n"', 'F:FMKB.TXT="BBBB\\r\\n"',
        "P:", "T:DIR FMK*.TXT", "T:DEL FMKA.TXT", "T:FMKSLOT FMKB.TXT", "T:DIR FMK*.TXT", "S:"]) + "\n")
    for k in keys:
        log = os.path.join(T, f"{k}.log")
        with open(log, "w") as f:
            subprocess.run([sys.executable, "-u", "probes/dos/session_probe.py", k, *extra, "--script", script],
                           cwd=REPO, stdout=f, stderr=subprocess.STDOUT)
        text = open(log, errors="replace").read()
        steps = re.split(r"(?m)^-- step ", text)
        last = steps[-1] if len(steps) > 1 else text
        print(f"===== {k}", flush=True)
        shown = [ln for ln in last.splitlines() if ln.startswith("   |")]
        # from the first listing on: both DIRs, the program's answer
        start = next((i for i, ln in enumerate(shown) if "DIR FMK" in ln), 0)
        print("\n".join(shown[start:]) or f"(no screen: {log})", flush=True)


if __name__ == "__main__":
    main()
