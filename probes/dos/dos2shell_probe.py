#!/usr/bin/env python3
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
"""dos2shell_probe -- D-DOS2SYS, contract D: what MSXDOS2.SYS gives the command interpreter, and what it does when that
one ends. Our dos2shell.asm stands in for COMMAND2.COM; the MSXDOS2.SYS is the original, or ours by $DOS2SUBJECT.

    DOS2DISK=... DOS2SYS=... python3 -u probes/dos/dos2shell_probe.py [--on ST] [CASE ...]
--state: what is left in memory at the first start: how many bytes per page, and the machine's variables.
--trace (with $DOS2SUBJECT): the registers at labels of OUR file, build/resident2.sym and msxdos2.sym: --trace=go,wboot,...
"""
import os
import re
import struct
import sys

import dos2_lib as L
import session_probe as SP

REPO = SP.REPO

# name: (how it leaves, AUTOEXEC.BAT there, keys: (time, Tcl)); a third part of the name is 62h's code, in hex
STOP = "keymatrixdown 6 0x02; keymatrixdown 7 0x10; after time 0.3 { keymatrixup 7 0x10; keymatrixup 6 0x02 }"
CTRLC = "keymatrixdown 6 0x02; keymatrixdown 3 0x01; after time 0.3 { keymatrixup 3 0x01; keymatrixup 6 0x02 }"
OUT = 'set ::dsk [lindex [diska] 1]; diska eject; type "x"'
CASES = {
    "ret": (0, False, []), "jp0": (1, False, []), "term": (2, False, []), "term0": (3, False, []),
    "auto": (1, True, []), "ctrlc": (4, False, [(16, CTRLC), (19, CTRLC)]), "shell": (5, False, []),
    "stop": (4, False, [(16, STOP)]),
    "term_01": (2, False, []), "term_1F": (2, False, []), "term_20": (2, False, []), "term_9D": (2, False, []),
    "term_8C": (2, False, []), "term_8D": (2, False, []), "term_8E": (2, False, []), "term_8F": (2, False, []), "term_C1": (2, False, []),
    "none": (None, False, [(16, 'type "x"')]),
    "drive": (6, False, []),                     # D20: the shell goes to drive B, where there is none
    "fromb": (1, False, []),                     # D20: the system on the disk in B only
    "rename": (7, False, [(16, 'type "x"')]),
    "handle_8C": (9, False, []), "handle_14": (9, False, []),
    "rename_8C": (7, False, [(16, 'type "x"')]),
    "abort": (8, False, [(16, 'set ::dsk [lindex [diska] 1]; diska eject; type "x"'), (19, 'type "Q"'), (20, 'type "I"'),
                         (21.7, 'type "\\r"'), (23, "diska $::dsk; type A")]),
    "akeys": (8, False, [(15, OUT), *[(17 + i / 2, 'type "%s"' % k) for i, k in enumerate(("5", " ", "\\r", "\\x1b", "\\x08", "\\t", "\\x7f", "a"))]]),
    "actrlc": (8, False, [(15, OUT), (18, CTRLC), (20, 'type "x"')]),
    "astop": (8, False, [(15, OUT), (18, STOP), (20, 'type "x"')]),
    "aahead": (8, False, [(15, OUT[:-2] + 'A"')]),
    "ikeys": (None, False, [(16 + 2 * i, 'type "%s"' % k) for i, k in enumerate((" ", "\\r", "\\x1b", "\\x08"))]),
    "ictrlc": (None, False, [(16, CTRLC), (18, STOP)]),
    "iahead": (7, False, [(16, 'type "x"')]),
    "inodisk": (None, False, [(15, "diska eject"), (16, 'type "x"'), (19, 'type "R"'), (22, 'type "A"')]),
    "retry": (8, False, [(16, 'set ::dsk [lindex [diska] 1]; diska eject; type "x"'), (20, "diska $::dsk; type r")]),
}


def main():
    av = sys.argv[1:]
    on = list(L.REFERENCES)
    if "--on" in av:
        i = av.index("--on")
        on = av[i + 1].split(",")
        del av[i:i + 2]
    tr = next((a[8:].split(",") for a in av if a.startswith("--trace=")), [])
    av = [a for a in av if not a.startswith("--")]
    ours = {}
    for f in ("resident2.sym", "msxdos2.sym") if tr else ():
        ours.update({l.split()[0]: int(l.split()[2].rstrip("H"), 16) for l in open(os.path.join(REPO, "build", f)) if "EQU" in l})
    trace = [f"debug set_bp {ours[t]} {{}} {{ clsay [format {{TRACE {t} AF=%04X BC=%04X DE=%04X HL=%04X SP=%04X}} [reg af] [reg bc] "
             "[reg de] [reg hl] [reg sp]] }" for t in tr]
    binary, syms = L.assemble("dos2shell.asm")
    jobs = [(c, k) for c in av or CASES for k in (("D20",) if c in ("drive", "fromb") else on)]

    def one(job):
        case, k = job
        how, auto, keys = CASES[case]
        b = bytearray(binary)
        b[syms["how"] - 0x100] = how or 0
        if "_" in case:
            b[syms["code"] - 0x100] = int(case.split("_")[1], 16)
        files = [("AUTOEXEC", "BAT", b"ECHO never read\r\n")] if auto else []
        if how is not None:
            files.append(("COMMAND2", "COM", bytes(b)))
        if case == "shell":                       # the one SHELL names: leaves by JP 0 as well
            b[syms["how"] - 0x100] = 1
            b[syms["msg"] - 0x100:syms["msg"] - 0x100 + 5] = b"OTHER"
            files.append(("OTHER", "COM", bytes(b)))
        img = L.make_disk(files=files, original=("MSXDOS2.SYS",))
        out = L.probe_tmp.tmp(f"dos2shell_{case}_{k}.out")
        tcl = "\n".join([SP.calls_tcl(out, dos2=True), *trace, *[f"after time {t} {{ {c} }}" for t, c in keys if c],
                         f"after time {27 if case in ('abort', 'ikeys', 'inodisk') else 24} {{ set f [open {{OUT}} a]; puts $f \"SCREEN [cap::screen]\"",
                         "  puts $f \"REC [cap::read 0x8000 0x1800]\"; puts $f \"VARS [cap::read 0x9800 0xF6B]\"; puts $f \"N [cap::byte 0xBFFE]\"; close $f; exit }", ""])
        own = [(0x8000, 0xA76B, "dos2shell's records"), (0xBFFE, 0xBFFF, "its count")]
        args, segs = L.KERNELS[k]
        extra = []
        if k in L.TWO_DRIVES:
            other = L.make_disk(files=[("EMPTY", "TXT", b"ours")])
            open(out + ".b", "wb").write(img if case == "fromb" else other)
            img = other if case == "fromb" else img
            extra = ["-diskb", out + ".b"]
        return L.run(k, img, tcl, f"dos2shell_{case}", own, extra=extra)

    with L.ThreadPoolExecutor(8) as ex:
        res = list(ex.map(one, jobs))
    for (case, k), (lines, err) in zip(jobs, res):
        stream = "".join(SP.stream_char(l) or "" for l in lines if l.startswith("CL "))
        kv = {l.split(" ", 1)[0]: l.split(" ", 1)[1] for l in lines}
        n = int(kv.get("N", "0") or 0)
        print(f"\n===== {case} {k}: {n if n < 7 else 0} starts" + ("" if lines else " NO OUTPUT " + err))
        print("   " + repr(stream))
        for l in lines:
            if " TRACE " in l:
                print("   " + l[3:])
        seg = [s for s in L.DC.segments(kv.get("REC", "")) if s["kind"] == "D"]
        r = seg[0]["data"] if seg else b""
        seg = [s for s in L.DC.segments(kv.get("VARS", "")) if s["kind"] == "D"]
        state = {"pages in use": r[836:1024], "vars": seg[0]["data"] if seg else b""}
        if "--state" in sys.argv:                 # what is left in memory at the first start
            print("   pages $14-$CF, bytes not zero: " + " ".join(f"{0x14 + j:02X}:{v}" for j, v in enumerate(state["pages in use"]) if v))
            v = state["vars"]
            for j in range(0, len(v), 32):
                print(f"   ${(0xF100 + j) & 0xFFFF:04X} {v[j:j + 32].hex(' ')}")
        prev = None
        for i in range(n if n < 7 else 0):
            x = r[1024 * i:1024 * i + 1024]
            w = struct.unpack_from("<8H", x)
            cl = x[24 + 0x24:24 + 0xA4]
            env, vals = x[192:], []
            while env and env[0] and len(vals) < 20:
                a, v, env = env.split(b"\0", 2)
                vals.append((a.decode("latin-1"), v.decode("latin-1")))
            text = ("AF=%04X BC=%04X DE=%04X HL=%04X IX=%04X IY=%04X SP=%04X (SP)=%04X" % w
                    + f"\n      $0000: {x[16:24].hex(' ')}  FCBs: {x[24:24+12].hex()} {x[40:52].hex()}  DMA={x[189]:02X}{x[188]:02X} drive={x[190]} $F340={x[191]:02X} $0037={x[819]:02X} {'the same copy again' if x[818] else 'loaded'}"
                    + f"\n      $0080: {cl[:32].hex(' ')} {re.sub('[^ -~]', '.', cl[:32].decode('latin-1'))}\n      after it, to $00FF: {cl[32:].hex(" ") if any(cl[32:]) else "zero"}"
                    + f"\n      env: {vals}"
                    f"\n      5Eh: {x[768:832].split(bytes(1))[0].decode('latin-1')!r} error {x[832]:02X}; HL, DE after it {x[820] + 256 * x[821]:04X} {x[822] + 256 * x[823]:04X}; free handle {x[833]}; parent process {x[834]}; 65h {x[835]:02X}")
            print(f"   {i + 1}: " + (text if text != prev else "the same"))
            prev = text


if __name__ == "__main__":
    main()
