#!/usr/bin/env python3
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
"""args_probe -- completeness map C1, C4 (and C7's parameters): what a .COM receives from COMMAND.COM.

One boot of an unmodified COPY of the oracle disk plus ARGS.COM (probes/dos/args.asm) and ARGB.BAT ("ARGS %1 %2 %0").
After the date, each command line of LINES is typed; when ARGS's run counter moves, its record at $B000 (its own area)
is read through capture.tcl: entry registers, SP and the word on its top, IFF, port A8h, ($0006), and $005C-$00FF.

    python3 -u probes/dos/args_probe.py [CF HB M2]   (--subject DIR: with DIR's MSXDOS.SYS / COMMAND.COM, ours)
"""
import os
import shutil
import signal
import struct
import subprocess
import sys
import time

REPO = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(REPO, "probes", "lib"))
sys.path.insert(0, HERE)
import omsx_preflight  # noqa: E402
import probe_tmp  # noqa: E402
import dos_capture as DC  # noqa: E402
from disk_probe_bdos import fat12_add  # noqa: E402
from absbuf_probe import MACHINES, DOS, OMSX, PASMO, screen_text  # noqa: E402

LINES = [
    "ARGS", "ARGS A", "ARGS a b", "ARGS FOO.TXT BAR.DAT", "ARGS B:X.Y C:Z", "ARGS *.COM ?A*.B*",
    "ARGS VERYLONGNAME.EXTENSION X", "ARGS   lead   spaces  ", "ARGS,comma;semi=eq", "ARGS/SW /X Y",
    "ARGS +plus", 'ARGS "quoted name"', "args lower.case", "ARGS A:", "ARGS .ext", "ARGS 12345678.1234 1.2.3",
    "ARGS A:*.* B:?", "A:ARGS X", "ARGS X<Y>Z", "ARGS |pipe", "ARGS :colon x:y", "ARGS NUL CON",
    "ARGB one two", "ARGB", " ARGS leading",
]


def assemble(name="args"):
    out = probe_tmp.tmp(f"{name.upper()}.COM")
    p = subprocess.run([PASMO, f"{name}.asm", out], cwd=HERE, capture_output=True, text=True, timeout=60)
    if p.returncode:
        raise SystemExit(p.stderr)
    return open(out, "rb").read()


def tcl(log):
    lines = " ".join("{%s}" % l for l in LINES)
    return r"""
set ::log [open {%(log)s} w]
proc say {s} { puts $::log $s; flush $::log }
set ::lines {%(lines)s}
set ::i 0; set ::last 0; set ::waits 0
proc counter {} { set c [cap::byte 0xB004]; expr {$c eq {} ? 0 : $c} }
proc next {} {
  if {$::i >= [llength $::lines]} { say "END"; exit }
  set ::cur [lindex $::lines $::i]; incr ::i
  set ::last [counter]; set ::waits 0
  type "$::cur\r"
  after time 1 check }
proc check {} {
  incr ::waits
  if {[counter] != $::last} {
    say "LINE {$::cur} REC [cap::read 0xB000 0xC4] SCREEN [cap::screen]"
    after time 2 next; return }
  if {$::waits > 8} { say "LINE {$::cur} NORUN SCREEN [cap::screen]"; after time 1 next; return }
  after time 0.5 check }
after time 14 { type "\r"; after time 3 next }
after time 300 { say "TIMEOUT"; exit }
""" % {"log": log, "lines": lines}


def show(line, rec):
    w = lambda o: struct.unpack_from("<H", rec, o)[0]  # noqa: E731
    fcb = lambda b: f"{b[0]:02X}:{b[1:9].decode('latin-1')!r}.{b[9:12].decode('latin-1')!r}"  # noqa: E731
    p0 = rec[0x20:0x20 + 0xA4]           # $005C-$00FF
    f1, f2, tail = p0[0:16], p0[16:36], p0[0x24:]
    n = tail[0]
    t = tail[1:1 + n].decode("latin-1")
    return (f"   regs AF={w(6):04X} BC={w(8):04X} DE={w(10):04X} HL={w(12):04X} IX={w(14):04X} IY={w(16):04X} "
            f"SP={w(18):04X} (SP)={w(20):04X} IFF={rec[22]} A8={rec[23]:02X} TPA={w(24):04X}\n"
            f"   FCB1 {fcb(f1)}  FCB2 {fcb(f2)}  tail[{n}]={t!r}  after-tail={tail[1 + n] if n < 127 else '-':}")


def main():
    args = sys.argv[1:]
    global LINES
    if "--first" in args:            # a quick check: only the first N command lines
        i = args.index("--first")
        LINES = LINES[:int(args[i + 1])]
        del args[i:i + 2]
    name = "args"
    if "--asm" in args:              # another program of ours with the same record header ($B000, counter at +4)
        i = args.index("--asm")
        name = args[i + 1]
        del args[i:i + 2]
    lines = []
    while "--line" in args:
        i = args.index("--line")
        lines.append(args[i + 1])
        del args[i:i + 2]
    if lines:
        LINES = lines
    elif name != "args":
        LINES = [name.upper()]
    subject = None
    if "--subject" in args:          # --subject DIR: ours (DIR's MSXDOS.SYS, COMMAND.COM) in place of Microsoft's
        i = args.index("--subject")
        subject = args[i + 1]
        del args[i:i + 2]
    claim = 0
    if "--claim" in args:            # --claim N: a cartridge of ours claims N bytes before the disk ROM (runs/m4_claim.asm,
        i = args.index("--claim")    # as commandcom_probe's --claim): MSX-DOS sits whole pages lower (2026-12-19: the
        claim = int(args[i + 1])     # registers a program gets there, the docs review)
        del args[i:i + 2]
    keys = args or ["CF"]
    com = assemble(name)
    cart = []
    if claim:
        rom = probe_tmp.tmp("args_claim.rom")
        subprocess.run(["pasmo", os.path.join(os.path.dirname(os.path.abspath(__file__)), "runs", "m4_claim.asm"), rom],
                       check=True, stdout=subprocess.DEVNULL)
        b = bytearray(open(rom, "rb").read())
        b[0x10:0x12] = claim.to_bytes(2, "little")
        open(rom, "wb").write(bytes(b) + bytes(16384 - len(b)))
        cart = ["-cart", rom]
        print(f"claim {claim}")
    for key in keys:
        log = probe_tmp.tmp(f"args_{key}.log")
        dsk = probe_tmp.tmp(f"args_{key}.dsk")
        img = bytearray(open(DOS, "rb").read())          # a copy: the original is never attached
        fat12_add(img, name.upper(), "COM", com)
        fat12_add(img, "ARGB", "BAT", b"ARGS %1 %2 %0\r\n\x1a")
        if subject:
            from bootin_probe import delete_file
            for f in ("MSXDOS.SYS", "COMMAND.COM"):
                delete_file(img, f)
                fat12_add(img, *f.split("."), open(os.path.join(subject, f), "rb").read())
        open(dsk, "wb").write(img)
        script = probe_tmp.tmp(f"args_{key}.tcl")
        open(script, "w").write("set throttle off\n" + DC.tcl_prelude(own=[(0xB000, 0xB0C4, "ARGS's record")]) + tcl(log))
        proc = subprocess.Popen(omsx_preflight.guarded(
            [OMSX] + MACHINES[key] + cart + ["-diska", dsk, "-command", "set renderer none; set sound_driver null",
                                      "-script", script]),
            stdout=subprocess.DEVNULL, stderr=subprocess.PIPE, start_new_session=True)
        deadline = time.time() + 600
        while proc.poll() is None and time.time() < deadline:
            time.sleep(0.5)
        if proc.poll() is None:
            os.killpg(os.getpgid(proc.pid), signal.SIGTERM)
        print(f"\n===== {key}")
        for l in open(log).read().splitlines() if os.path.exists(log) else ["NO LOG"]:
            if not l.startswith("LINE"):
                print(l)
                continue
            line = DC._tcl_split(l)[1]
            if " NORUN " in l:
                scr = screen_text(l.split(" SCREEN ", 1)[1])
                print(f"{line!r}: did not run; screen: {scr[-2:]}")
                continue
            rec_s = l.split(" REC ", 1)[1].split(" SCREEN ", 1)[0]
            seg = [s for s in DC.segments(rec_s) if s["kind"] == "D"]
            print(f"{line!r}:")
            if not seg:
                print("   (record unreadable)")
            elif name == "args":
                print(show(line, seg[0]["data"]))
            else:
                rec = seg[0]["data"]
                for o in range(0, 0x40, 8):
                    print(f"   +{o:02X}: " + " ".join(f"{b:02X}" for b in rec[o:o + 8]))
    return 0


if __name__ == "__main__":
    sys.exit(main())
