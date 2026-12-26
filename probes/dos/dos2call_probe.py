#!/usr/bin/env python3
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
"""dos2call_probe -- D-DOS2SYS, contract C: the same table of $0005 calls (dos2call.asm) under the original MSXDOS2.SYS and
under ours ($DOS2SUBJECT, build/ by default), the original COMMAND2.COM both times; every register back, the alternate
ones, and the data areas compared. Two things count as alike (alike()): the Z80's two undocumented flag bits, and a
register that under both holds an address of the system's own work area, $A200-$BFFF or $DB00 up -- what a call happened to
leave there (63h and 64h: in HL), a different one because the two MSXDOS2.SYS lie differently in memory.

    DOS2DISK=... DOS2SYS=... python3 -u probes/dos/dos2call_probe.py [--all] [C20 ST GT]
--all: print every call's answer, not only the ones that differ.
"""
import os
import struct
import sys
import threading

import dos2_lib as L
from session_probe import CLOCK_TCL  # the emulated clock at a fixed time: some calls return a file's

LOCSETS = ((0x3000, 0x4800, 0x3F20, 0x3FF8, 0x9000), (0xC800,))         # two runs: the records of six would not fit
SUBJECT = os.environ.get("DOS2SUBJECT") or L.ours("MSXDOS2.SYS")
LOCK = threading.Lock()
D, H, X, LAST, KEEP, FILL, STR = 1, 2, 4, 8, 16, 32, 64
Z = lambda s: s.encode() + b"\0"  # noqa: E731
FCB = lambda n: b"\0" + n.encode() + bytes(25)  # noqa: E731
T0 = (12 << 11) | (34 << 5)                  # a fixed time, set where a later answer would show the clock's
D0 = (6 << 9) | (2 << 5) | 18

# fn, A, B, flags, DE, HL, IX, S1, S2, S3
ROWS = [
    (0x0C, 0, 0, 0, 0, 0, 0), (0x19, 0, 0, 0, 0, 0, 0), (0x18, 0, 0, 0, 0, 0, 0), (0x6F, 0, 0, 0, 0, 0, 0),
    (0x57, 0, 0, 0, 0, 0, 0), (0x58, 0, 0, 0, 0, 0, 0), (0x70, 0, 0, 0, 0, 0, 0), (0x68, 0, 0xFF, 0, 0, 0, 0),
    (0x69, 0, 0, 0, 0, 0, 0), (0x6E, 0, 0, 0, 0, 0, 0), (0x6A, 0, 1, 0, 0xFF00, 0, 0), (0x0D, 0, 0, 0, 0, 0, 0),
    (0x0E, 0, 0, 0, 0, 0, 0), (0x0E, 0, 0, 0, 7, 0, 0), (0x0E, 0, 0, 0, 0x55, 0, 0), (0x0E, 0, 0, 0, 0, 0, 0), (0x5D, 0, 0, 0, 0x0061, 0, 0), (0x02, 0, 0, 0, 0x41, 0, 0), (0x06, 0, 0, 0, 0x42, 0, 0),
    (0x06, 0, 0, 0, 0xFF, 0, 0), (0x0B, 0, 0, 0, 0, 0, 0), (0x2E, 0, 0, 0, 0, 0, 0), (0x30 + 2, 0, 0, 0, 0, 0, 0),
    (0x1C, 0, 0, 0, 0x1111, 0x2222, 0x3333), *[(f, 0, 0, 0, 0x1111, 0x2222, 0x3333) for f in (0x1D, 0x1E, 0x1F, 0x20, 0x25, 0x29, 0x33, 0x3F)],
    (0x71, 0, 0, 0, 0x1111, 0x2222, 0x3333), (0x80, 0, 0, 0, 0x1111, 0x2222, 0x3333),
    (0x09, 0, 0, D, 0, 0, 0, b"by function 9\r\n$"),
    (0x09, 0, 0, D, 0, 0, 0, b"a string longer than one buffer can hold: " + b"0123456789 " * 18 + b"\r\n$"),
    (0x6C, 0, 0, D | H, 0x40, 0, 0, Z("FOO"), Z("bar baz")),
    (0x6B, 0, 0xFF, D | H | FILL | STR, 0xC0, 0, 0, Z("FOO")),
    (0x6B, 0, 4, D | H | FILL, 0xC0, 0, 0, Z("FOO")),
    (0x6B, 0, 0xFF, D | H | FILL | STR, 0xC0, 0, 0, Z("NONE")),
    (0x6D, 0, 0xFF, H | FILL | STR, 1, 0xC0, 0),
    (0x6D, 0, 0xFF, H | FILL | STR, 99, 0xC0, 0),
    (0x6C, 0, 0, D | H, 0x40, 0, 0, Z("FOO"), Z("")),
    (0x43, 0, 0, D | KEEP, 0, 0, 0, Z("DATA.TXT")),
    (0x5E, 0, 0, D | FILL | STR, 0xC0, 0, 0),
    (0x4B, 0, 0, LAST, 0, 0, 0), (0x4B, 4, 1, 0, 0, 0, 0),
    (0x48, 0, 0, D | LAST | FILL, 0xC0, 100, 0),
    (0x4A, 0, 0, LAST, 0, 5, 0), (0x48, 0, 0, D | LAST | FILL, 0xC0, 9, 0),
    (0x4C, 0, 0, D | LAST, 0, 0, 0, Z("\\DATA.TXT")), (0x4C, 0, 0, D | LAST, 0, 0, 0, Z("OTHER.TXT")),
    (0x55, 0, 0, LAST, 0, 0, 0), (0x56, 0, 0, LAST, 0, 0, 0), (0x45, 0, 0, LAST, 0, 0, 0), (0x45, 0, 0, LAST, 0, 0, 0),
    (0x43, 0, 0, D, 0, 0, 0, Z("NONE.TXT")), (0x65, 0, 0, 0, 0, 0, 0), (0x43, 0, 0, D, 0, 0, 0, Z("Z:X")),
    (0x43, 0, 0, D, 0, 0, 0, Z("A" * 60)),
    (0x40, 0, 0, D | X | FILL, 0, 0, 0x80, Z("*.TXT")), (0x41, 0, 0, X, 0, 0, 0x80), (0x41, 0, 0, X, 0, 0, 0x80),
    (0x41, 0, 0, X, 0, 0, 0x80),
    (0x40, 0, 0x10, D | X | FILL, 0, 0, 0x80, Z("SUB")), (0x40, 0, 0, D | H | X, 0x80, 0x40, 0xC0, None, Z("*.*")),
    (0x43, 0, 0, D | KEEP, 0xC0, 0, 0), (0x45, 0, 0, LAST, 0, 0, 0),
    (0x44, 0, 0, D | KEEP, 0, 0, 0, Z("NEW.TXT")), (0x49, 0, 0, D | LAST, 0, 7, 0), (0x46, 0, 0, LAST, 0, 0, 0),
    (0x47, 0, 0, LAST, 0, 0, 0), (0x53, 0, 0, H | LAST, 0, 0x40, 0, None, Z("NEW2.TXT")),
    (0x54, 0, 0, H | LAST, 0, 0x40, 0, None, Z("\\SUB")), (0x45, 0, 0, LAST, 0, 0, 0),
    (0x51, 1, 0, D, 0, D0, T0, Z("SUB\\NEW2.TXT")), (0x51, 0, 0, D, 0, 0, 0), (0x50, 0, 0, D, 0, 0, 0), (0x50, 1, 0, D, 0, 1, 0),
    (0x4D, 0, 0, D, 0, 0, 0), (0x50, 1, 0, D, 0, 0, 0),
    (0x4E, 0, 0, D | H, 0, 0x40, 0, None, Z("NEW3.TXT")),
    (0x4F, 0, 0, D | H, 0, 0x40, 0, Z("SUB\\NEW3.TXT"), Z("\\")), (0x4D, 0, 0, D, 0, 0, 0, Z("NEW3.TXT")),
    (0x44, 0, 0, D | KEEP, 0, 0, 0, Z("GONE.TXT")), (0x52, 0, 0, LAST, 0, 0, 0),
    (0x59, 0, 0, D | FILL | STR, 0xC0, 0, 0), (0x5A, 0, 0, D, 0, 0, 0, Z("\\SUB")), (0x59, 0, 0, D | FILL | STR, 0xC0, 0, 0),
    (0x5A, 0, 0, D, 0, 0, 0, Z("\\")), (0x5A, 0, 0, D, 0, 0, 0, Z("\\NONE")),
    (0x5B, 0, 0, D, 0, 0, 0, Z("A:\\SUB\\FILE.TXT rest")), (0x5B, 0, 0, D, 0, 0, 0, Z("")), (0x5B, 0, 0, D, 0, 0, 0, Z("*.* x")),
    (0x5C, 0, 0, D | H | FILL, 0, 0xC0, 0, Z("name.t? x")), (0x5C, 0, 0, D | H | FILL, 2, 0xC0, 0, Z("b:file.txt")),
    (0x66, 0, 0xFC, D | FILL | STR, 0xC0, 0, 0), (0x66, 0, 40, D | FILL | STR, 0xC0, 0, 0), (0x31, 0, 0, D | FILL, 0xC0, 0, 0),
    (0x1B, 0, 0, 0, 0, 0, 0),
    (0x1A, 0, 0, D, 0x140, 0, 0), (0x57, 0, 0, 0, 0, 0, 0),
    (0x0F, 0, 0, D | FILL, 0, 0, 0, FCB("DATA    TXT")), (0x14, 0, 0, D, 0, 0, 0), (0x24, 0, 0, D, 0, 0, 0),
    (0x23, 0, 0, D, 0, 0, 0), (0x21, 0, 0, D, 0, 0, 0), (0x27, 0, 0, D, 0, 1, 0), (0x27, 0, 0, D, 0, 1, 0), (0x10, 0, 0, D, 0, 0, 0),
    (0x0F, 0, 0, D, 0, 0, 0, FCB("NONE    TXT")),
    (0x11, 0, 0, D | FILL, 0, 0, 0, FCB("????????TXT")), (0x12, 0, 0, 0, 0, 0, 0), (0x12, 0, 0, 0, 0, 0, 0), (0x12, 0, 0, 0, 0, 0, 0),
    (0x16, 0, 0, D, 0, 0, 0, FCB("FNEW    TXT")), (0x15, 0, 0, D, 0, 0, 0), (0x22, 0, 0, D, 0, 0, 0), (0x26, 0, 0, D, 0, 1, 0),
    (0x28, 0, 0, D, 0, 0, 0), (0x10, 0, 0, D, 0, 0, 0),
    (0x17, 0, 0, D, 0, 0, 0, b"\0FNEW    TXT\0\0\0\0\0FREN    TXT" + bytes(9)), (0x13, 0, 0, D, 0, 0, 0, FCB("FREN    TXT")),
    (0x2F, 0, 0, 0, 0, 0x0100, 0),
    (0x1A, 0, 0, 0, 0x80, 0, 0),
    (0x63, 0, 0, 0, 0, 0, 0), (0x64, 0, 0, 0, 0, 0, 0),
    (0x0A, 0, 0, D | FILL, 0xC0, 0, 0, None, None, bytes(64) + b"\x20"),
    (0x5F, 0, 0xFF, 0, 0, 0, 0), (0x60, 0, 0, KEEP, 0, 0, 0), (0x61, 0, 0, LAST, 0, 0, 0),
]


def alike(a, b, fn):
    x, y = list(struct.unpack("<8H", a)), list(struct.unpack("<8H", b))
    x[0] &= 0xFFD7
    y[0] &= 0xFFD7
    for i in (1, 2, 3):
        if all(0xA200 <= v < 0xC000 or v >= 0xDB00 for v in (x[i], y[i])):
            x[i] = y[i]
    if fn in (0x63, 0x64):
        x[3] = y[3]                                # HL: the original's own cell
    return x == y


def program():
    binary, syms = L.assemble("dos2call.asm")
    base = syms["rows"] + 18 * len(ROWS) + 1
    rows, strs, at = b"", b"", {}
    for fn, a, b, fl, de, hl, ix, *s in ROWS:
        ptr = []
        for x in (s + [None] * 3)[:3]:
            if x is None:
                ptr.append(0)
                continue
            if x not in at:
                at[x] = base + len(strs)
                strs += bytes([len(x)]) + x
            ptr.append(at[x])
        rows += struct.pack("<4B7H", fn, a, b, fl, de, hl, ix, *ptr, 0)
    out = binary + rows + b"\xFF" + strs
    if 0x100 + len(out) > 0x3000:
        raise SystemExit("the table reaches the first LOC")
    return out, syms


SECOND = next((a[9:] for a in sys.argv if a.startswith("--second=")), "1")     # where the clock starts: a file's time counts in steps of 2 s


def main():
    keys = [a for a in sys.argv[1:] if not a.startswith("--")] or list(L.REFERENCES)
    com, syms = program()
    bad = 0
    with L.ThreadPoolExecutor(len(LOCSETS)) as ex:
        for text, b in ex.map(lambda locs: compare(keys, com, syms, locs), LOCSETS):
            print(text, end="")
            bad += b
    return 1 if bad else 0


def compare(keys, com, syms, LOCS):
    out = []
    print = lambda t: out.append(t + "\n")  # noqa: A001,E731
    com = bytearray(com)
    at = syms["locs"] - 0x100
    com[at:at + 12] = struct.pack("<6H", *LOCS, *[0] * (6 - len(LOCS)))
    com = bytes(com)
    n = len(ROWS) * len(LOCS)
    img = {}
    sub = SUBJECT
    for who in ("original", "ours"):
        with LOCK:
            os.environ.pop("DOS2SUBJECT", None)
            if who == "ours":
                os.environ["DOS2SUBJECT"] = sub
            img[who] = L.make_disk(files=[("CALLS", "COM", com), ("DATA", "TXT", bytes(33 + n % 90 for n in range(300))),
                                          ("OTHER", "TXT", b"other\r\n")], original=("MSXDOS2.SYS", "COMMAND2.COM"))
    tcl = "\n".join([CLOCK_TCL.replace("13 0  0 0 ", f"13 0  0 {SECOND} "), 'after time 16 { type "MD SUB\\r" }', 'after time 19 { type "COPY DATA.TXT SUB\\r" }', 'after time 24 { type "CALLS\\r" }',
                     "proc poll {} { if {[cap::byte 0x9FFF] == 1} { set f [open {OUT} w]; "
                     f"puts $f \"REC [cap::read 0x9FFF 0x{1 + 16 * n:X}]\"; puts $f \"SCREEN [cap::screen]\"; close $f; exit }}; after time 0.5 poll }}",
                     # function 0Ah waits: a line for it. Our own label: from outside, page 0 is the kernel's while it waits
                     f"debug set_bp {syms['thecall']} {{([reg bc] & 255) == 10 && [get_selected_slot 0] eq [get_selected_slot 3]}} "
                     "{ after time 1 { type \"ab\\r\" } }",
                     "after time 26 poll", f"after time 130 {{ set f [open {{OUT}} w]; puts $f \"AT [cap::word {syms['nextl']}] [cap::word {syms['nextr']}] [cap::byte {syms['c_fn']}]\"; puts $f \"SCREEN [cap::screen]\"; close $f; exit }}", ""])
    jobs = [(w, k) for w in img for k in keys]
    with L.ThreadPoolExecutor(6) as ex:
        res = dict(zip(jobs, ex.map(lambda j: L.run(j[1], img[j[0]], tcl, f"dos2call_{j[0]}{len(LOCS)}",
                                                    [(0x9FFF, 0xA000 + 16 * n, "dos2call's records"),
                                                     (syms["nextl"], syms["c_a"], "dos2call's own cells")]), jobs)))
    bad = 0
    for k in keys:
        recs = {}
        for w in img:
            lines, err = res[w, k]
            kv = {l.split(" ", 1)[0]: l.split(" ", 1)[1] for l in lines}
            seg = [s for s in L.DC.segments(kv.get("REC", "")) if s["kind"] == "D"]
            r = b"".join(s["data"] for s in seg)
            if len(r) != 1 + 16 * n:
                print(f"{k} {w}: DID NOT FINISH, LOC list / row / function: {kv.get('AT')} (rows at {syms['rows']}) {'' if lines else err}")
                for row in L.screen_text(kv["SCREEN"])[-8:] if "SCREEN" in kv else []:
                    print(f"   |{row}")
                bad += 1
                continue
            recs[w] = [r[1 + 16 * i:17 + 16 * i] for i in range(n)]
        if len(recs) < 2:
            continue
        diff = 0
        for i in range(n):
            a, b = recs["original"][i], recs["ours"][i]
            same = alike(a, b, ROWS[i % len(ROWS)][0])
            if not same or "--all" in sys.argv:
                row = ROWS[i % len(ROWS)]
                show = lambda x: "AF=%04X BC=%04X DE=%04X HL=%04X IX=%04X IY=%04X alt,$0004=%04X data=%04X" % struct.unpack("<8H", x)  # noqa: E731
                print(f"{k} LOC={LOCS[i // len(ROWS)]:04X} #{i % len(ROWS)} fn {row[0]:02X}: {show(a)}")
                if a != b:
                    print(f"{'':>{len(k) + 15}}ours: {show(b)}")
            diff += not same
        bad += diff
        print(f"{k}: {n - diff} of {n} calls answered alike")
    return "".join(out), bad


if __name__ == "__main__":
    sys.exit(main())
