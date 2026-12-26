#!/usr/bin/env python3
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
"""dos2time_probe -- D-DOS2SYS: how fast MSXDOS2.SYS is, ours ($DOS2SUBJECT, default build/) next to the original.
Starts: from the machine's power-on to the first character printed and to the prompt; from CALL SYSTEM in BASIC to the
prompt, and the steps of our own warm boot, at our own labels. Calls: dos2time.asm, ticks for so many calls of one function.

    DOS2DISK=... DOS2SYS=... python3 -u probes/dos/dos2time_probe.py [C20 ST GT]
"""
import os
import re
import struct
import sys

import dos2_lib as L
import session_probe as SP

STEPS = ("wboot", "wb1", "wbread", "wbclos", "wbgo")
WHAT = ["2000 x 19h", "1000 x 02h", "1000 x 06h", "100 x 09h", "500 x 6Bh, page 2", "500 x 6Bh, page 1", "500 x 2Ch"]


def main():
    keys = sys.argv[1:] or list(L.REFERENCES)
    com, _ = L.assemble("dos2time.asm")
    img = {}
    for who in ("original", "ours"):
        os.environ.pop("DOS2SUBJECT", None)
        if who == "ours":
            os.environ["DOS2SUBJECT"] = os.path.join(L.HERE, "..", "..", "build")
        img[who] = L.make_disk(files=[("TIMES", "COM", com)], original=("MSXDOS2.SYS", "COMMAND2.COM"))
    ours = {l.split()[0]: int(l.split()[2].rstrip("H"), 16) for l in open(os.path.join(L.HERE, "..", "..", "build", "resident2.sym"))
            if "EQU" in l}
    jobs = [(k, w, part) for k in keys for w in img for part in ("start", "calls")]

    def one(j):
        k, who, part = j
        out = L.probe_tmp.tmp(f"dos2time_{part}_{who}_{k}.out")
        key = {"start": [(20, 'type "BASIC\\r"'), (32, "clsay CALL; type \"CALL SYSTEM\\r\"")], "calls": [(20, 'type "TIMES\\r"')]}[part]
        end = {"start": 45, "calls": 60}[part]
        steps = [f'debug set_bp {ours[n]} {{}} {{ clsay "OURS {n}" }}' for n in STEPS] if who == "ours" and part == "start" else []
        tcl = "\n".join([SP.calls_tcl(out, dos2=True), *steps, *[f"after time {t} {{ {c} }}" for t, c in key],
                         f"after time {end} {{ set f [open {{OUT}} a]; puts $f \"REC [cap::read 0xA000 0x100]\"; close $f; exit }}", ""])
        return L.run(k, img[who], tcl, f"dos2time_{part}_{who}", [(0xA000, 0xA100, "dos2time's record")])

    with L.ThreadPoolExecutor(6) as ex:
        res = dict(zip(jobs, ex.map(one, jobs)))
    for k in keys:
        for who in img:
            chars = [(float(re.search(r"t=([\d.]+)", l).group(1)), SP.stream_char(l) or ("CALL" if l.endswith("CALL") else ""))
                     for l in res[k, who, "start"][0] if l.startswith("CL ")]
            chars = [(t, c) for t, c in chars if c]
            call = next((i for i, (t, c) in enumerate(chars) if c == "CALL"), len(chars))
            prompt = lambda cs: next((b[0] for a, b in zip(cs, cs[1:]) if a[1] == "A" and b[1] == ">"), 0)  # noqa: E731
            t0 = chars[call][0] if call < len(chars) else 0
            print(f"{k} {who:8}: first character {chars[0][0] if chars else 0:.2f} s, prompt {prompt(chars[:call]):.2f} s; "
                  f"CALL SYSTEM to the prompt " + (f"{prompt(chars[call:]) - t0:.2f} s" if prompt(chars[call:]) else "not seen"))
        at = [(float(re.search(r"t=([\d.]+)", l).group(1)), l.split()[-1]) for l in res[k, "ours", "start"][0] if " OURS " in l]
        print(f"{k} our warm boots: " + " ".join(f"{n} {t:.2f}" for t, n in at))
        for who in img:
            rec = [l for l in res[k, who, "calls"][0] if l.startswith("REC ")]
            d = next((s["data"] for s in L.DC.segments(rec[0][4:]) if s["kind"] == "D"), b"") if rec else b""
            ok = len(d) > 0xFE and d[0xFE] == 0x5A
            print(f"{k} {who:8} ticks: " + (", ".join(f"{w}: {v}" for w, v in zip(WHAT, struct.unpack_from("<7H", d))) if ok else "DID NOT FINISH"))


if __name__ == "__main__":
    main()
