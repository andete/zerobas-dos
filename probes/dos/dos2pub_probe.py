#!/usr/bin/env python3
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
"""dos2pub_probe -- D-DOS2SIZE: does the original COMMAND2.COM run on a stand-in MSXDOS2.SYS that uses only the
kernel's published entries (dos2pub.asm)? Types commands and prints the text screen after each.

    DOS2DISK=... DOS2SYS=... python3 -u probes/dos/dos2pub_probe.py [--original] [C20 ST GT]
--original: the control, the same commands on the original MSXDOS2.SYS.
"""
import struct
import sys

import dos2_lib as L

CMDS = ("VER", "MD SUB", "COPY OWN.TXT SUB", "DIR SUB", "TYPE SUB\\\\OWN.TXT", "SET FOO=BAR", "SET FOO", "HELLO", "DOS2RD", "!ctrlc", "!eject", "VER")
# ours: prints a line by function 09h, reads its string from page 0
HELLO = bytes([0x11, 0x09, 0x01, 0x0E, 0x09, 0xCD, 0x05, 0x00, 0xC9]) + b"HELLO RAN\r\n$"


def step(c):
    """A command line to type, or: Ctrl-C half-way a line; the disk taken out, DIR, then A for the question it asks,
    and the disk back in."""
    if c == "!ctrlc":
        return "type {ABC}; after time 1 { keymatrixdown 6 0x02; keymatrixdown 3 0x01 }; " \
               "after time 1.3 { keymatrixup 3 0x01; keymatrixup 6 0x02 }"
    if c == "!eject":
        return "set ::dsk [lindex [diska] 1]; diska eject; type \"DIR\\r\"; after time 4 { dump {DIR, no disk}; type A }; " \
               "after time 5 { diska $::dsk }"
    return f'type "{c}\\r"'


def main():
    orig = "--original" in sys.argv
    keys = [a for a in sys.argv[1:] if not a.startswith("--")] or list(L.REFERENCES)
    files = [("OWN", "TXT", b"a file of ours\r\n\x1a"), ("HELLO", "COM", HELLO), ("DOS2RD", "COM", L.assemble("dos2rd.asm")[0]),
             ("DATA", "BIN", bytes((n ^ n >> 8) & 255 for n in range(0x8000)))]
    if not orig:
        resident, syms = L.assemble("dos2pub.asm")
        # LD HL,010Eh / LD DE,BASE / LD BC,length / LDIR / JP start
        binary = struct.pack("<BHBHBHHBH", 0x21, 0x010E, 0x11, syms["BASE"], 0x01, len(resident), 0xB0ED, 0xC3,
                             syms["start"]) + resident
        files.insert(0, ("MSXDOS2", "SYS", binary))
    img = L.make_disk(files=files, original=("MSXDOS2.SYS", "COMMAND2.COM") if orig else ("COMMAND2.COM",))
    trace = []
    if not orig and "--trace" in sys.argv:       # breakpoints in our own code: the registers of each forwarded call
        trace = ["set ::n 0",
                 "proc t {w} { incr ::n; if {$::n > 1200} return; set f [open {{OUT}} a]; puts $f [format "
                 "{TRACE %s AF=%04X BC=%04X DE=%04X HL=%04X IX=%04X} $w [reg af] [reg bc] [reg de] [reg hl] [reg ix]];"
                 " close $f }",
                 f"debug set_bp {syms['kcall']} {{}} {{ t call }}", f"debug set_bp {syms['kret']} {{}} {{ t ret }}",
                 f"debug set_bp {syms['wboot']} {{}} {{ t wboot }}", f"debug set_bp {syms['fail']} {{}} {{ t fail }}"]
    if not orig and "--reads" in sys.argv:       # which of OUR resident part's addresses the program below it reads
        lo, hi = syms["BASE"], syms["BASE"] + len(resident)
        # while VER runs, in order
        trace = ["set ::order {}",
                 f"debug set_watchpoint read_mem {{{lo} {hi - 1}}} {{[reg pc] < {lo} || [reg pc] >= {hi}}} "
                 f"{{ if {{$::wp_last_address ni {{{syms['entry']} {syms['dos']}}}}} {{ lappend ::order [format %04X $::wp_last_address] }} }}",
                 "after time 22.5 { set ::order {} }",
                 "after time 28 { set f [open {OUT} a]; puts $f \"TRACE read while VER prints: $::order\"; close $f; exit }"]
    tcl = "\n".join([*trace,
        "proc dump {w} { set f [open {{OUT}} a]; puts $f \"AT $w\"; puts $f \"SCREEN [cap::screen]\"; close $f }",
        "after time 20 { dump boot }",
        *[f"after time {21 + 8 * i} {{ type \"CLS\\r\" }}\nafter time {23 + 8 * i} {{ {step(c)} }}\n"
          f"after time {28.5 + 8 * i} {{ dump {{{c}}} }}" for i, c in enumerate(CMDS)],
        f"after time {30 + 8 * len(CMDS)} exit", ""])
    print("MSXDOS2.SYS: " + ("the original" if orig else f"dos2pub.asm, {len(binary)} bytes"))
    for k, (lines, err) in L.on_all(keys, lambda k: L.run(k, img, tcl, "dos2pub_o" if orig else "dos2pub")):
        print(f"\n===== {k} {'' if lines else 'NO OUTPUT ' + err}")
        for l in lines:
            if l.startswith("AT "):
                print(f"-- {l[3:]}")
            elif l.startswith("TRACE"):
                print("   " + l[6:])
            else:
                for row in L.screen_text(l.split(' ', 1)[1]):
                    if row.strip():
                        print(f"   |{row.rstrip()}")


if __name__ == "__main__":
    main()
