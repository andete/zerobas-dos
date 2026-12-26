#!/usr/bin/env python3
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
"""dos2hand_probe -- D-DOS2SYS: a program's own error and abort routines and the BIOS table (dos2hand.asm), under the
original MSXDOS2.SYS and under ours ($DOS2SUBJECT, default build/): what the program finds, line by line, and the
console. HL, DE and C in the abort routine and after it are leftovers in both, and left out; so are F and HL after the BIOS.

    DOS2DISK=... DOS2SYS=... python3 -u probes/dos/dos2hand_probe.py [--all]
"""
import os
import struct
import sys

import dos2_lib as L
import session_probe as SP

TAGS = {1: "error routine", 2: "abort routine", 3: "after the call", 4: "after BIOS"}
KEYS = [(20, 'type "HAND\\r"'), (30, 'type "A"'), 
        (38, 'type "HAND X\\r"'), (43, 'type "A"'), (45, 'type "\\r"'),
        (47, 'type "HAND K >F.TXT\\r"'), (50, 'type "k"'), (51, 'type "\\r"'), (52, 'type "\\x03"'), (53, 'type "\\x13"'), (54, 'type "\\x1b"'),
        (57, 'type "\\r"'), (58, 'type "TYPE F.TXT\\r"')]


def main():
    com, _ = L.assemble("dos2hand.asm")
    img = {}
    for who in ("original", "ours"):
        os.environ.pop("DOS2SUBJECT", None)
        if who == "ours":
            os.environ["DOS2SUBJECT"] = os.path.join(L.HERE, "..", "..", "build")
        img[who] = L.make_disk(files=[("HAND", "COM", com)], original=("MSXDOS2.SYS", "COMMAND2.COM"))

    def one(who):
        out = L.probe_tmp.tmp(f"dos2hand_{who}_D20.out")
        trace, stack, own = [], "", [(0x8FFC, 0x9800, "dos2hand's records")]
        if who == "ours":                         # --trace=label,...: the registers at labels of OUR file
            sym = {l.split()[0]: int(l.split()[2].rstrip("H"), 16) for l in open(os.path.join(L.HERE, "..", "..", "build", "resident2.sym")) if "EQU" in l}
            low = sym["EXPL"]                     # our own variables, cleared at the start: how much of the stacks was used
            stack = f'puts $f "STK [cap::read {low} {sym["STKW"] - low}]"; '
            own.append((low, sym["STKW"], "our own variables and stacks"))
            trace = [f"debug set_bp {sym[t]} {{}} {{ clsay [format {{TRACE {t} AF=%04X BC=%04X DE=%04X HL=%04X IX=%04X SP=%04X}} [reg af] [reg bc] "
                     "[reg de] [reg hl] [reg ix] [reg sp]] }" for a in sys.argv if a.startswith("--trace=") for t in a[8:].split(",")]
        tcl = "\n".join([SP.calls_tcl(out, dos2=True), *trace, *[f"after time {t} {{ {c} }}" for t, c in KEYS],
                         "after time 62 { set f [open {OUT} a]; puts $f \"REC [cap::read 0x9000 0x800]\"; " + stack + "close $f; exit }", ""])
        lines, err = L.run("D20", img[who], tcl, f"dos2hand_{who}", own)
        rec = [l for l in lines if l.startswith("REC ")]
        d = next((s["data"] for s in L.DC.segments(rec[0][4:]) if s["kind"] == "D"), b"") if rec else b""
        rows = []
        for i in range(0, len(d) - 19, 20):
            if not d[i]:
                break
            if d[i] in (2, 3):                     # HL and DE: left there by the system's own calls
                d = d[:i + 4] + b"\0" + d[i + 5:i + 6] + bytes(4) + d[i + 10:]
            if d[i] == 4:                         # after a BIOS entry A is the answer; HL the machine's own
                d = d[:i + 2] + b"\0" + d[i + 3:i + 8] + bytes(2) + d[i + 10:]
            d = d[:i + 2] + bytes([d[i + 2] & 0xD7]) + d[i + 3:]     # without the two undocumented flags
            if d[i] in (1, 3):                     # the error routine's F: the kernel's or ours, nothing published
                d = d[:i + 2] + b"\0" + d[i + 3:]
            rows.append(f"{TAGS.get(d[i], d[i])} #{d[i + 1]:02X}: " + "AF=%04X BC=%04X DE=%04X HL=%04X IX=%04X IY=%04X alt=%04X %04X %04X"
                        % struct.unpack_from("<9H", d, i + 2))
        for l in lines:
            if l.startswith("STK "):
                m = next((x["data"] for x in L.DC.segments(l[4:]) if x["kind"] == "D"), b"")
                for top, size in ((sym["STK0"], 128), (sym["STKW"], 288)):
                    part = m[top - size - low:top - low]
                    print(f"   our stack below ${top:04X}: {size - len(part) + len(part.lstrip(bytes(1)))} of {size} bytes used")
            if " TRACE " in l:
                print("   " + l[3:])
        return rows, "".join(SP.stream_char(l) or "" for l in lines if l.startswith("CL ")), err

    with L.ThreadPoolExecutor(2) as ex:
        a, b = ex.map(one, img)
    print("console: " + ("the same" if a[1].replace(*COPY) == b[1] else "different"))
    x, y = a[1].replace(*COPY), b[1]
    if x != y:
        i = next((i for i, (p, q) in enumerate(zip(x, y)) if p != q), min(len(x), len(y)))
        print(f"  at {i}: original {x[max(0, i - 60):i + 80]!r}\n  ours {y[max(0, i - 60):i + 80]!r}")
    n = 0
    for i in range(max(len(a[0]), len(b[0]))):
        x, y = (r[0][i] if i < len(r[0]) else "-" for r in (a, b))
        n += x != y
        if x != y or "--all" in sys.argv:
            print(x + ("" if x == y else f"\n    ours: {y}"))
    print(f"{len(a[0])} records, {n} differ" + ("" if a[0] else " NO OUTPUT " + a[2] + b[2]))


COPY = ("Copyright (1990) ASCII Corporation", "zerobas-dos, BSD-2-Clause")
if __name__ == "__main__":
    main()
