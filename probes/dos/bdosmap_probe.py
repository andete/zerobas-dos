#!/usr/bin/env python3
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
"""bdosmap_probe -- completeness map S7: which ROM entries MSXDOS.SYS's $0005 uses for each BDOS function.

Ruling 2026-12-03: calls of Microsoft's code into the ROMs are calls on an external interface (targets, registers).
A copy of the oracle disk with our BDOSMAP.COM (probes/dos/bdosmap.asm, started from AUTOEXEC.BAT) and SECOND.DAT.
From BDOSMAP's start until it writes FFh to its ROW cell, every move of control from RAM code outside the TPA (page 0,
MSXDOS.SYS's resident part from ($0006) up, the RAM routines and hooks) into a ROM is recorded, and (ruling 2026-12-03)
every call from MSXDOS.SYS's code into the ROMs' RAM-resident routines ($F100-$F37F, $F380-$F3AD); never a move into
MSXDOS.SYS's own code with the row it belongs
to, its source class, target, slot and registers. Returns into a ROM (SP two higher) are not addressed.

    python3 -u probes/dos/bdosmap_probe.py [CF HB M2]
    python3 -u probes/dos/bdosmap_probe.py --com rdseq.asm --equ ROWS=1 M2     (another exerciser of ours)
    python3 -u probes/dos/bdosmap_probe.py --com wpabort.asm --ro M2           (from a write-protected disk)
    ... --then "COPY SECOND.DAT W1.TXT"     another AUTOEXEC.BAT line after the exerciser, recorded too
ZB_CALLS_IN_ORDER=1 adds the calls into the ROMs and their RAM routines in order, repeats folded (m1_wp.sh), with
MSXDOS.SYS's own writes from the disk ROM's RAM up (KW: address only) among them.
"""
import collections
import os
import re
import signal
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
from absbuf_probe import MACHINES, DOS, OMSX, PASMO  # noqa: E402
from f37d_probe import FUNC, SECOND  # noqa: E402

TCL = r"""
set ::log [open {%(log)s} w]
proc say {s} { puts $::log $s; flush $::log }
set ::on 0; set ::prevk tpa; set ::prevsp 0; set ::frames {}
set ::p0calls {}
proc slots {} { set r {}; foreach p {0 1 2 3} { lappend r [string map {" " "-"} [get_selected_slot $p]] }; join $r , }
proc ramp {p} { expr {[get_selected_slot $p] eq $::ram} }
proc klass {a} {
  set p [expr {$a >> 14}]
  if {$p < 3 && ![ramp $p]} { return rom }
  if {$a < 0x100} { return page0 }
  if {$a < $::top} { return tpa }
  if {$a < $::dfloor} { return kernel }
  if {$a < 0xF100} { return diskrom-code }
  if {$a < 0xF380} { return diskrom-ram }
  if {$a < 0xF3AE} { return bios-ram }
  if {$a >= 0xFD9A && $a < 0xFFCA} { return hooks }
  return workarea }
proc at0100 {} {
  if {$::on || [get_selected_slot 0] ne [get_selected_slot 3]} { return }
  if {[cap::read 0x0100 3] ne {{D 256 %(first)s}}} { return }
  set ::on 1; set ::ram [get_selected_slot 3]; set ::top [cap::word 6]
  say "OPEN [machine_info time] tpatop=[format %%04X $::top]"
  debug set_condition {[trk]} {} }
proc trk {} {
  set pc [reg pc]; set sp [reg sp]
  set k [klass $pc]
  if {$k ne $::prevk} {
    set row [cap::byte 0xB000]
    # review pass 1: does the ROM (or its RAM code) ever move into MSXDOS.SYS's code? class and stack direction only --
    # never the address, which would be a PC inside Microsoft's code
    if {$k eq "kernel" && $::prevk in {rom diskrom-code diskrom-ram bios-ram}} {
      say "XK $row $::prevk [expr {$sp - $::prevsp}]" }
    # and the ROM entering its own RAM code directly (not through page 0): a count, no address (the ROM's internals)
    if {$k eq "diskrom-code" && $::prevk in {rom diskrom-ram bios-ram}} {
      say "XD $row $::prevk [expr {$sp - $::prevsp}]" }
    # the same into page 0: the target only when it is a published entry (the BIOS's restarts and slot routines, $0000,
    # $0005), else "other"
    if {$k eq "page0" && $::prevk in {rom diskrom-code diskrom-ram bios-ram}} {
      if {$pc in {0 5 8 12 16 20 24 28 32 36 40 48 56}} { set t [format x%%04X $pc] } else {
        # ruling 2026-12-14 (Joost: "Yes, record it"): the non-published page-0 address is named, with the registers
        # and slots at the call and at its return -- never its bytes
        set t [format o%%04X $pc]
        if {$sp == $::prevsp - 2} {
          lappend ::p0calls $sp
          say [format "XO %%s %%04X in  AF=%%04X BC=%%04X DE=%%04X HL=%%04X IX=%%04X IY=%%04X SP=%%04X slots=%%s" $row $pc \
            [reg af] [reg bc] [reg de] [reg hl] [reg ix] [reg iy] $sp [slots]] } }
      say "XP $row $::prevk [expr {$sp - $::prevsp}] $t" }
    if {$::prevk eq "page0" && [llength $::p0calls] && $sp == [lindex $::p0calls end] + 2} {
      set ::p0calls [lrange $::p0calls 0 end-1]
      say [format "XO %%s %%04X out AF=%%04X BC=%%04X DE=%%04X HL=%%04X IX=%%04X IY=%%04X SP=%%04X slots=%%s" $row $pc \
        [reg af] [reg bc] [reg de] [reg hl] [reg ix] [reg iy] $sp [slots]] }
    # a ROM calling out pushes a return address: remember that stack depth, so the matching return into the ROM can be
    # told from an entry into it made by RET (MSXDOS.SYS dispatching), which is recorded with its target
    if {$::prevk eq "rom" && $sp == $::prevsp - 2} { lappend ::frames $sp }
    if {$k in {rom diskrom-ram bios-ram diskrom-code} && $sp == $::prevsp + 2 && ($k eq "rom" || $::prevk in {kernel page0})} {
      set i [lsearch -exact $::frames [expr {$sp - 2}]]
      if {$i >= 0} { set ::frames [lreplace $::frames $i end] } elseif {$::prevk in {kernel page0}} {
        say [format "CALL %%s %%s-by-RET %%04X %%s AF=%%04X BC=%%04X DE=%%04X HL=%%04X IX=%%04X IY=%%04X SP=%%04X" $row $::prevk $pc \
          [string map {" " "-"} [get_selected_slot [expr {$pc >> 14}]]] [reg af] [reg bc] [reg de] [reg hl] [reg ix] [reg iy] $sp] } }
    if {$row == 255 && $k eq "tpa"} { say "DONE"; exit }
    # recorded: a call into a ROM from RAM code outside the TPA; and (ruling 2026-12-03, "that hop only") a call from
    # MSXDOS.SYS's code (kernel, page 0) into the ROMs' RAM-resident routines. Never a move into MSXDOS.SYS's own code.
    if {$sp != $::prevsp + 2 && (($k eq "rom" && $::prevk ne "tpa") ||
                                 ($k in {diskrom-ram bios-ram diskrom-code} && $::prevk in {kernel page0}))} {
      say [format "CALL %%s %%s %%04X %%s AF=%%04X BC=%%04X DE=%%04X HL=%%04X IX=%%04X IY=%%04X" $row $::prevk $pc \
        [string map {" " "-"} [get_selected_slot [expr {$pc >> 14}]]] [reg af] [reg bc] [reg de] [reg hl] [reg ix] [reg iy]] } }
  set ::prevk $k; set ::prevsp $sp
  return 0 }
set ::dfloor %(dfloor)s
proc romrd {} {
  set pc [reg pc]
  if {!$::on || [klass $pc] ne "rom"} { return }
  set a $::wp_last_address
  if {$a >= 0xF100 || ($a >= $::top && $a < 0xF100)} { say "RD [cap::byte 0xB000] [format %%04X $a]" } }
if {%(reads)s} { debug set_watchpoint read_mem {0xD000 0xFFFF} {} romrd }
# MSXDOS.SYS's own writes into the disk ROM's RAM and the system area (from $4030's answer up): the address and the
# writer's class only -- never a value, never the PC
proc kwr {} {
  set pc [reg pc]
  if {!$::on || [klass $pc] ni {kernel page0}} { return }
  set a $::wp_last_address
  if {$a >= $::dfloor} { say "KW [cap::byte 0xB000] [klass $pc] [format %%04X $a]" } }
if {%(reads)s} { debug set_watchpoint write_mem {0xD000 0xFFFF} {} kwr }
debug set_bp 0x0100 {} at0100
after time 120 { say "TIMEOUT"; exit }
"""


# the bottom of the disk ROM's RAM under DOS: $4030's answer per machine (rom-surface.md). Below it, from ($0006) up,
# is MSXDOS.SYS ("kernel"); from it to $F0FF the disk ROM's own RAM code ("diskrom-code").
DFLOOR = {"CF": "0xDD0E", "HB": "0xDD08", "M2": "0xDD09", "M5": "0xDD09"}


def table_functions():
    """the function of each row, read from bdosmap.asm's own `rows` table"""
    src = open(os.path.join(HERE, "bdosmap.asm")).read()
    body = src[src.index("rows:"):]
    return [int(m, 16) for m in re.findall(r"db (?:rows:\s*)?([0-9A-F]{2})h,\d", body)]


def main():
    args = sys.argv[1:]
    src = "bdosmap.asm"
    if "--com" in args:              # another exerciser of ours using the same ROW cell (ctlc.asm)
        i = args.index("--com")
        src = args[i + 1]
        del args[i:i + 2]
    equ = []
    while "--equ" in args:           # NAME=VALUE for the exerciser's assembly (rdseq.asm: ROWS=1)
        i = args.index("--equ")
        equ += ["--equ", args[i + 1]]
        del args[i:i + 2]
    then = b""
    if "--then" in args:             # another AUTOEXEC.BAT line after the exerciser (wpabort.asm COPY=2: a COPY)
        i = args.index("--then")
        then = args[i + 1].encode() + b"\r\n"
        del args[i:i + 2]
    ro = "--ro" in args              # the disk write-protected: a read-only image file (wpabort.asm)
    if ro:
        args.remove("--ro")
    keys = args or ["CF"]
    com_path = probe_tmp.tmp("BDOSMAP.COM")
    p = subprocess.run([PASMO] + equ + [src, com_path], cwd=HERE, capture_output=True, text=True, timeout=60)
    if p.returncode:
        raise SystemExit(p.stderr)
    com = open(com_path, "rb").read()
    funcs = table_functions() if src == "bdosmap.asm" else []
    for key in keys:
        log = probe_tmp.tmp(f"bdosmap_{key}.log")
        dsk = probe_tmp.tmp(f"bdosmap_{key}.dsk")
        img = bytearray(open(DOS, "rb").read())          # a copy: the original is never attached
        fat12_add(img, "BDOSMAP", "COM", com)
        fat12_add(img, "SECOND", "DAT", SECOND)
        fat12_add(img, "AUTOEXEC", "BAT", b"BDOSMAP\r\n" + then + b"\x1a")
        if os.path.exists(dsk):
            os.chmod(dsk, 0o644)
        open(dsk, "wb").write(img)
        if ro:
            os.chmod(dsk, 0o444)                     # read-only: openMSX write-protects it
        script = probe_tmp.tmp(f"bdosmap_{key}.tcl")
        open(script, "w").write("set throttle off\n" + DC.tcl_prelude(own=[(0x0100, 0x0103, "BDOSMAP's first bytes"),
                                                                           (0xB000, 0xB001, "BDOSMAP's row cell")])
                                + TCL % {"log": log, "first": com[:3].hex(), "dfloor": DFLOOR.get(key, "0xF100"),
                                                        "reads": int(src != "bdosmap.asm")})
        proc = subprocess.Popen(omsx_preflight.guarded(
            [OMSX] + MACHINES[key] + ["-diska", dsk, "-command", "set renderer none; set sound_driver null",
                                      "-script", script]),
            stdout=subprocess.DEVNULL, stderr=subprocess.PIPE, start_new_session=True)
        deadline = time.time() + 600
        while proc.poll() is None and time.time() < deadline:
            time.sleep(0.5)
        if proc.poll() is None:
            os.killpg(os.getpgid(proc.pid), signal.SIGTERM)
        print(f"\n===== {key}")
        lines = open(log).read().splitlines() if os.path.exists(log) else ["NO LOG"]
        # a line written while ROW ($B000) was not readable (page 2 not RAM: cap::byte gives nothing) gets row 0
        lines = [(lambda w: " ".join(w[:1] + ["0"] + w[1:]) if len(w) > 1 and w[0] in ("CALL", "XP", "XD", "XK", "RD", "KW")
                  and not w[1].isdigit() else l)(l.split()) for l in lines]
        per = collections.OrderedDict()
        xk = collections.Counter()
        xo = []
        for l in lines:
            if l.startswith("XP "):
                _, row, src, d, t = l.split()
                xk[(int(row), src, {"-2": "call", "2": "return"}.get(d, f"sp{int(d):+d}") + " p0:" + t)] += 1
                continue
            if l.startswith("KW "):
                xo.append(l)
                continue
            if l.startswith("XO "):
                xo.append(l)
                continue
            if l.startswith("XD "):
                _, row, src, d = l.split()
                xk[(int(row), src, {"-2": "call", "2": "return"}.get(d, f"sp{int(d):+d}") + " ->ramcode")] += 1
                continue
            if l.startswith("XK "):
                _, row, src, d = l.split()
                xk[(int(row), src, {"-2": "call", "2": "return"}.get(d, f"sp{int(d):+d}"))] += 1
                continue
            if not l.startswith("CALL "):
                print(f"   {l}")
                continue
            _, row, src, tgt, slot, *regs = l.split()
            per.setdefault(int(row), []).append((src, tgt, slot, " ".join(regs)))
        for row, calls in per.items():
            f = funcs[row] if row < len(funcs) else None
            name = f"{f:02X} {FUNC.get(f, '?')}" if f is not None else "?"
            seen = collections.OrderedDict()
            for src, tgt, slot, regs in calls:
                seen.setdefault((src, tgt, slot), [0, regs])[0] += 1
            print(f"   row {row:2d} {name:10s} " + "  ".join(f"{s}->${t}({sl})x{n}" for (s, t, sl), (n, _) in seen.items()))
            for (s, t, sl), (n, regs) in seen.items():
                if s.endswith("-by-RET") or (s in ("kernel", "page0") and (sl != "3-0" or t == "F368")):
                    print(f"          {s}->${t}: {regs}")
        if os.environ.get("ZB_CALLS_IN_ORDER"):     # the calls into the ROMs and their RAM routines in order, repeats
            print("   calls in order (row, from, target, slot, registers; KW row class address; xN: repeated):")   # folded (wpabort.asm)
            prev, n = None, 0
            for l in lines + [None]:
                if l is not None and not l.startswith(("CALL ", "KW ")):   # KW: MSXDOS.SYS's own write, address
                    continue
                k = " ".join(l.split()[1:5]) if l else None
                if k == prev:
                    n += 1
                    continue
                if prev is not None:
                    print(f"     {first}" + (f"  x{n}" if n > 1 else ""))
                prev, n, first = k, 1, " ".join(l.split()[1:]) if l else ""
        if src != "bdosmap.asm":    # the exerciser's rows in order: moves into page 0 / MSXDOS.SYS, and ROM reads
            print("   in order (row 1 and on):")
            for l in lines:
                if l.split()[:2] in (["XK", "1"], ["XP", "1"], ["XD", "1"], ["RD", "1"], ["XK", "2"], ["XP", "2"]):
                    print("     " + l)
        if xo:                       # the non-published page-0 call: distinct in/out records, with counts
            print("   the non-published page-0 call (row, address, in / out, registers, slots):")
            for l, n in collections.Counter(" ".join(x.split()[1:]) for x in xo).items():
                print(f"     {l}  x{n}")
        print("   into MSXDOS.SYS's code, and into page 0 (p0: the published entry or other) (row, from, how: count):")
        for (row, src, how), n in sorted(xk.items()):
            f = funcs[row] if row < len(funcs) else None
            name = f"{f:02X} {FUNC.get(f, '?')}" if f is not None else "?"
            print(f"     row {row:3d} {name:10s} from {src:12s} {how:16s} x{n}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
