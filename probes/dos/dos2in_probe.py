#!/usr/bin/env python3
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
"""dos2in_probe -- D-DOS2SIZE, contract A: what an MSXDOS2.SYS finds at its entry, on kernels 2.20, 2.30 and 2.31.

Our dos2in.asm is the only file on the disk, named MSXDOS2.SYS; none of the original files is there. It records what
it finds and calls published entries (dos2in.asm says which). A call that has not returned after 5 s is resumed at the
next one.

    DOS2DISK=... python3 -u probes/dos/dos2in_probe.py [C20 ST GT]
    DOS2DISK=... DOS2SYS=... python3 -u probes/dos/dos2in_probe.py --com [C20 ST GT]
--com: the original MSXDOS2.SYS and COMMAND2.COM (from $DOS2SYS, an image or a folder, by default $DOS2DISK) start the same program
as D2IN.COM, from AUTOEXEC.BAT: what a program finds, contract C.
"""
import struct
import sys

import dos2_lib as L

FN = {0x6F: "DOSVER", 0x19: "CURDRV", 0x0C: "CPMVER", 0x18: "LOGIN", 0x57: "GETDTA", 0x6D: "FENV", 0x70: "REDIR",
      0x68: "RAMD"}


def main():
    com = "--com" in sys.argv
    keys = [a for a in sys.argv[1:] if not a.startswith("--")] or list(L.REFERENCES)
    binary, syms = L.assemble("dos2in.asm")
    if com:
        img = L.make_disk(files=[("D2IN", "COM", binary), ("AUTOEXEC", "BAT", b"D2IN one Two\r\n")],
                          original=("MSXDOS2.SYS", "COMMAND2.COM"))
        for e in L.DC.disk_contents(img)["entries"][:2]:
            print(f"{e['name']} {e['sha1'][:8]} {e['size']} bytes")
    else:
        img = L.make_disk(files=[("MSXDOS2", "SYS", binary)])
    tcl = "\n".join([
        "set ::last {}; set ::same 0; set ::polls 0; set ::resumed {}",
        "proc dump {why} { set f [open {{OUT}} w]; puts $f \"WHY $why\"; puts $f \"REC [cap::read 0x8000 0x180]\"",
        "  puts $f \"SCREEN [cap::screen]\"; close $f; exit }",
        "proc poll {} { incr ::polls",
        "  set armed [expr {[cap::word 0x8000] eq 12868}]",          # "D2"
        "  if {$armed && [cap::byte 0x8005] == 1} { dump \"done resumed=$::resumed\"; return }",
        f"  set now [list [cap::byte 0x8004] [cap::byte {syms['testi']}]]",
        "  if {$armed && $now eq $::last} { incr ::same } else { set ::same 0; set ::last $now }",
        f"  if {{$::same >= 10}} {{ lappend ::resumed [lindex $now 1]; reg pc {syms['next']}; set ::same 0 }}",
        "  if {$::polls > 160} { dump timeout; return }",
        "  after time 0.5 poll }",
        "after time 5 poll", ""])
    own = [(0x8000, 0x8180, "dos2in's records"), (syms["testi"], syms["testi"] + 1, "dos2in's test counter")]
    print(f"{'D2IN.COM' if com else 'stand-in MSXDOS2.SYS'}: {len(binary)} bytes")
    for k, (lines, err) in L.on_all(keys, lambda k: L.run(k, img, tcl, "dos2in", own)):
        kv = {l.split(" ", 1)[0]: l.split(" ", 1)[1] for l in lines}
        print(f"\n===== {k}: {kv.get('WHY', 'NO OUTPUT ' + err)}")
        seg = [s for s in L.DC.segments(kv.get("REC", "")) if s["kind"] == "D"]
        r = seg[0]["data"] if seg else b""
        if r[:4] != b"D2IN" or len(r) != 0x180:
            print("   NOT ENTERED (no record)")
            for line in L.screen_text(kv["SCREEN"])[-6:] if "SCREEN" in kv else []:
                print(f"   |{line}")
            continue
        w = lambda o: struct.unpack_from("<H", r, o)[0]  # noqa: E731
        print(f"   entry AF={w(8):04X} BC={w(10):04X} DE={w(12):04X} HL={w(14):04X} IX={w(16):04X} IY={w(18):04X} SP={w(20):04X}"
              f"  AF'={w(22):04X} BC'={w(24):04X} DE'={w(26):04X} HL'={w(28):04X} I={r[30]:02X} interrupts={'on' if r[31] else 'off'}")
        print(f"   A8h={r[32]:02X} FFFFh={r[33]:02X}  mapper ports={r[34:38].hex(' ')}  HIMEM={w(48):04X}  HOKVLD={r[51]:02X}"
              f"  whole file loaded: {'yes' if r[52] else 'NO'}")
        print(f"   $0000={r[38:41].hex(' ')}  $0005={r[41:44].hex(' ')}  $0080={r[44:48].hex(' ')}"
              f"  entries set (000C 14 1C 24 30 38): {r[50]:06b}")
        print(f"   EXTBIO 4/1: A={r[56]:02X} table={w(57):04X}: {r[60:68].hex(' ')}")
        print(f"   EXTBIO 4/2: A={r[68]:02X} B={r[70]:02X} C={r[69]:02X} jump table={w(71):04X}; GET_P0-P3 = {r[74:78].hex(' ')}")
        for i in range(11):
            t = r[80 + 12 * i:92 + 12 * i]
            how = "$0005" if i >= 9 else "$F37D"
            res = {0: f"AF={t[3]:02X}{t[2]:02X} BC={t[5]:02X}{t[4]:02X} DE={t[7]:02X}{t[6]:02X} HL={t[9]:02X}{t[8]:02X}",
                   2: "DID NOT RETURN"}.get(t[0], "?")
            print(f"   {how} {t[1]:02X} {FN.get(t[1], ''):7} {res}")
        b = r[256:].split(b"\0")[0]
        print(f"   FENV's last name: {b.decode('latin-1')!r}; after: mapper ports={r[240:244].hex(' ')} A8h={r[244]:02X}")


if __name__ == "__main__":
    main()
