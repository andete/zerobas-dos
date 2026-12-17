#!/usr/bin/env python3
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
"""commandcom_probe -- D-P0SURFACE, contract D: COMMAND.COM's interface beyond $0005, and MSXDOS.SYS's use of the TPA.

Rulings 2026-12-03 (docs/spec-plan.md): calls between Microsoft's COMMAND.COM, MSXDOS.SYS and the ROMs are calls on an
external interface -- targets and registers may be recorded -- and so are the ADDRESSES of cells one reads or writes in
the other's memory. Never a value, never a PC inside either side.

An unmodified COPY of the oracle disk, plus two programs of ours: TINY.COM (prints "T", returns) and CLOBBER.COM
(zeroes $0200 up to 64 bytes below its own stack, then returns: COMMAND.COM's transient part is gone, so MSXDOS.SYS's
checksum must notice). The window opens at COMMAND.COM's start (the second arrival at $0100 with RAM in page 0, MSX2 TH
ch.3 1.3). Phases, by typed keys: date (Enter), TINY, DIR, CLOBBER, after.

Per phase it records:
  OUT   each move of control from TPA code (PC in $0100..TPA top on a page showing RAM) to outside it: the target, its
        class (page0 / kernel / diskrom-ram / bios-ram / hooks / rom), the registers of the first one; $0005 tallied
        by function (C), $0038 as interrupts; returns (SP two higher) counted per class, not addressed;
  IN    each move from outside into the TPA that is not a return: the target (where MSXDOS.SYS enters COMMAND.COM);
  TRD / TWR  addresses outside the TPA (page 0, from TPA top up) that TPA code reads / writes;
  KRD   TPA addresses that code outside the TPA reads (where MSXDOS.SYS looks, e.g. its checksum).
  HRD   with ZB_HRD=LO (hex, environment; M4 2026-12-17): TPA addresses from LO up to TPA top that TPA code
        below LO reads -- where a program looks into COMMAND.COM's resident part (addresses only; with LO above the
        program, COMMAND.COM's own reads are left out); and HJP: moves of control from below LO into LO..TPA top that
        are not returns (target, the registers of the first).
--kcells (build-design blockers, 2026-12-14) adds, from MSXDOS.SYS's own entry (the first arrival at $0100) on:
  KCRD / KCWR  addresses in $0000-$0007 ($0000-$005B with --kcells-p0), $D613-$D6FF (2026-12-15: COMMAND.COM's
        batch area reaches $D6D4), $F323-$F326 (and each --kc LO-HI range) that MSXDOS.SYS's own code reads / writes (code on
        a RAM page below the disk ROM's RAM code, bdosmap's DFLOOR: before COMMAND.COM starts any such code, after it
        only from TPA top up) -- addresses only, as the 2026-12-03 ruling allows; never a value, never a PC;
  FW    writes to $F323-$F326 (and each --fw LO-HI range) by anyone from power-on, as address + the writer's class;
  ENTRY1 / ENTRY2  the registers at MSXDOS.SYS's entry and at COMMAND.COM's first entry (interface crossings).
  The extra phase "msxstart" runs from MSXDOS.SYS's entry to COMMAND.COM's.

--claim N (D-M4RELOC) boots with a cartridge of ours claiming N bytes before the disk ROM (runs/m4_claim.asm): the
  disk ROM's floor (bdosmap's DFLOOR) N lower, and MSXDOS.SYS's base and --kcells' $D613-$D6FF moved down by the
  whole pages the measured rule gives (m4_claim_20261216.out); the TPA top is ($0006) as always.

--subject DIR (M4's corpus, 2026-12-17) boots with DIR's MSXDOS.SYS and COMMAND.COM (ours) in place of Microsoft's on
  the disk copy: the same lines, from our code, so a corpus program's moves and reads can be set against Microsoft's.

    python3 -u probes/dos/commandcom_probe.py [CF HB M2]
"""
import os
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
from absbuf_probe import MACHINES, DOS, OMSX  # noqa: E402
from bdosmap_probe import DFLOOR  # noqa: E402
from bootin_probe import delete_file  # noqa: E402

# TINY.COM: ld e,'T' / ld c,2 / call 5 / ret
TINY = bytes.fromhex("1E540E02CD0500C9")
# CLOBBER.COM: ld hl,0 / add hl,sp / ld de,-64 / add hl,de  (HL = SP - 64)
#              ld de,0200h / or a / sbc hl,de / ld b,h / ld c,l  (BC = count)
#              ld hl,0200h / ld (hl),0 / ld d,h / ld e,l / inc de / dec bc / ldir / ret
CLOBBER = bytes.fromhex("210000" "39" "11C0FF" "19" "110002" "B7" "ED52" "44" "4D"
                        "210002" "3600" "54" "5D" "13" "0B" "EDB0" "C9")

TCL = r"""
set ::log [open {%(log)s} w]
proc say {s} { puts $::log $s; flush $::log }
set ::hits 0; set ::open 0; set ::phase boot
proc ramp {p} { expr {[get_selected_slot $p] eq $::ram} }
proc klass {a} {
  set p [expr {$a >> 14}]
  if {$p < 3 && ![ramp $p]} { return rom }
  if {$a < 0x100} { return page0 }
  if {$a < $::top} { return tpa }
  if {$a < 0xF100} { return kernel }
  if {$a < 0xF380} { return diskrom-ram }
  if {$a < 0xF3AE} { return bios-ram }
  if {$a >= 0xFD9A && $a < 0xFFCA} { return hooks }
  return workarea }
proc kcode {} {
  set pc [reg pc]
  if {![ramp [expr {$pc >> 14}]] || $pc >= $::dfloor} { return 0 }
  if {$::phase eq "msxstart"} { return 1 }
  expr {$pc >= $::top} }
proc wclass {} {
  set pc [reg pc]
  if {![info exists ::ram]} { return boot }
  if {![ramp [expr {$pc >> 14}]]} { return rom }
  if {$pc < $::dfloor} { if {[kcode]} { return msxdos } else { return tpa } }
  if {$pc < 0xF380} { return diskrom-ram }
  return bios-ram }
proc reset_phase {} {
  array unset ::kcrd; array unset ::kcwr; array unset ::fw; array set ::kcrd {}; array set ::kcwr {}; array set ::fw {}
  array unset ::out; array unset ::outr; array unset ::bdos; array unset ::rets; array unset ::in
  array unset ::trd; array unset ::twr; array unset ::krd; array unset ::hrd; array set ::hrd {}; array unset ::hjp; array set ::hjp {}; array unset ::hjpr; array set ::hjpr {}; array unset ::inr; array set ::inr {}
  array set ::out {}; array set ::outr {}; array set ::bdos {}; array set ::rets {}; array set ::in {}
  array set ::trd {}; array set ::twr {}; array set ::krd {} }
proc poke {ph} {
  # --poke: OUR bytes written at the start of a phase, never a read (the cells' meanings by their effect)
  foreach p $::pokes { lassign $p pp a hx
    if {$pp eq $ph} { debug write_block memory $a [binary format H* $hx]; say "POKE $ph [format %%04X $a] $hx" } } }
proc flush_phase {} {
  say "PHASE $::phase"
  say "SCREEN [cap::screen]"
  foreach k [lsort [array names ::out]] { say "OUT $k x$::out($k) $::outr($k)" }
  foreach k [lsort -integer [array names ::bdos]] { say "BDOS [format %%02X $k] x$::bdos($k)" }
  foreach k [lsort [array names ::rets]] { say "RET $k x$::rets($k)" }
  foreach k [lsort [array names ::in]] { say "IN $k x$::in($k) $::inr($k)" }
  foreach k [lsort [array names ::hjp]] { say "HJP $k x$::hjp($k) $::hjpr($k)" }
  foreach {n a} {TRD trd TWR twr KRD krd HRD hrd} { say "$n [lsort -integer [array names ::$a]]" }
  if {$::kcells} {
    foreach {n a} {KCRD kcrd KCWR kcwr} { say "$n [lsort -integer [array names ::$a]]" }
    say "FW [lsort [array names ::fw]]" }
  reset_phase }
proc regs {} { format "AF=%%04X BC=%%04X DE=%%04X HL=%%04X IX=%%04X IY=%%04X SP=%%04X" [reg af] [reg bc] [reg de] [reg hl] [reg ix] [reg iy] [reg sp] }
proc at0100 {} {
  if {![expr {[get_selected_slot 0] eq [get_selected_slot 3]}]} { return }
  incr ::hits
  if {$::kcells && $::hits == 1} {
    set ::ram [get_selected_slot 3]; set ::top %(base)s; set ::phase msxstart; reset_phase
    say "ENTRY1 [regs]"
    foreach r [list [list 0x0000 $::p0top] {%(cells)s} {0xF323 0xF326} %(kcr)s] {
      debug set_watchpoint read_mem $r {[kcode]} {set ::kcrd($::wp_last_address) 1}
      debug set_watchpoint write_mem $r {[kcode]} {set ::kcwr($::wp_last_address) 1} }
    return }
  if {$::kcells && $::hits == 2 && !$::open} { say "ENTRY2 [regs]"; flush_phase }
  if {$::hits != 2 || $::open} { return }
  set ::open 1; set ::ram [get_selected_slot 3]; set ::top [cap::word 6]
  say "OPEN [machine_info time] ram=$::ram tpatop=[format %%04X $::top]"
  poke open
  set ::prevk tpa; set ::prevsp [reg sp]; reset_phase
  debug set_condition {[trk]} {}
  # only accesses to a page that shows RAM count: a ROM reading itself is never recorded
  debug set_watchpoint read_mem {0x0000 0x00FF} {[tpacode] && [ramp 0]} {set ::trd($::wp_last_address) 1}
  debug set_watchpoint write_mem {0x0000 0x00FF} {[tpacode] && [ramp 0]} {set ::twr($::wp_last_address) 1}
  debug set_watchpoint read_mem [list $::top 0xFFFF] {[tpacode]} {set ::trd($::wp_last_address) 1}
  debug set_watchpoint write_mem [list $::top 0xFFFF] {[tpacode]} {set ::twr($::wp_last_address) 1}
  debug set_watchpoint read_mem [list 0x0100 [expr {$::top - 1}]] {![tpacode] && [ramacc]} {set ::krd($::wp_last_address) 1}
  if {$::hrdlo} { debug set_watchpoint read_mem [list $::hrdlo [expr {$::top - 1}]] {[tpacode] && [reg pc] < $::hrdlo} {set ::hrd($::wp_last_address) 1} }
  set ::phase start
  after time 4 { flush_phase; set ::phase date; poke date; type "\r" }
  after time 8 { flush_phase; set ::phase tiny; poke tiny; type "$::cmd(tiny)\r" }
  after time 12 { flush_phase; set ::phase dir; poke dir; type "$::cmd(dir)\r" }
  after time 20 { flush_phase; set ::phase clobber; poke clobber; type "$::cmd(clobber)\r" }
  after time 30 { flush_phase; set ::phase after; poke after; type "$::cmd(after)\r" }
  after time 38 { flush_phase; exit } }
proc ramacc {} { ramp [expr {$::wp_last_address >> 14}] }
proc tpacode {} {
  set pc [reg pc]
  expr {$pc >= 0x100 && $pc < $::top && [ramp [expr {$pc >> 14}]]} }
proc trk {} {
  set pc [reg pc]; set sp [reg sp]
  set k [klass $pc]
  # the last 12 steps outside the TPA: class (0038 for page 0's interrupt entry), SP, IFF -- never a PC
  if {$k ne "tpa"} { lappend ::hist [format "%%s/%%04X/%%d" [expr {$pc == 0x38 ? "INT" : $k}] $sp [expr {[reg iff] & 1}]]
    if {[llength $::hist] > 12} { set ::hist [lrange $::hist end-11 end] } }
  if {$k ne $::prevk} {
    set ret [expr {$sp == $::prevsp + 2}]
    if {$::prevk eq "tpa"} {
      if {$ret} { incr ::rets($k) } elseif {$pc == 0x0005} { incr ::bdos([reg c]) } elseif {$pc == 0x0038} {
        incr ::out(0038-interrupt) ; set ::outr(0038-interrupt) "" } else {
        set key [format "%%04X-%%s" $pc $k]
        if {![info exists ::out($key)]} { set ::out($key) 0; set ::outr($key) [format "AF=%%04X BC=%%04X DE=%%04X HL=%%04X IX=%%04X IY=%%04X SP=%%04X" [reg af] [reg bc] [reg de] [reg hl] [reg ix] [reg iy] $sp] }
        incr ::out($key) } } elseif {$k eq "tpa" && $ret && $::prevk eq "kernel" && $::retin} {
      # --ret-in: also the kernel's returns into the TPA, by address (an entry made by RET looks like a return)
      set key [format R%%04X $pc]
      if {![info exists ::in($key)]} { set ::in($key) 0; set ::inr($key) [format "AF=%%04X BC=%%04X DE=%%04X HL=%%04X IX=%%04X IY=%%04X SP=%%04X from=%%s pSP=%%04X last: %%s" [reg af] [reg bc] [reg de] [reg hl] [reg ix] [reg iy] $sp $::prevk $::prevsp [join $::hist " "]] }
      incr ::in($key) } elseif {$k eq "tpa" && !$ret} {
      set key [format %%04X $pc]
      if {![info exists ::in($key)]} { set ::in($key) 0; set ::inr($key) [format "AF=%%04X BC=%%04X DE=%%04X HL=%%04X IX=%%04X IY=%%04X SP=%%04X from=%%s pSP=%%04X last: %%s" [reg af] [reg bc] [reg de] [reg hl] [reg ix] [reg iy] $sp $::prevk $::prevsp [join $::hist " "]] }
      incr ::in($key) } }
  if {$::hrdlo && $k eq "tpa" && $pc >= $::hrdlo && $::prevpc < $::hrdlo && $::prevpc >= 0x100 && $sp != $::prevsp + 2} {
    # HJP (with ZB_HRD): control from TPA code below LO to LO..TPA top, not by a return -- the target and the registers
    # of the first, as OUT records a move out of the TPA (a corpus program running on into COMMAND.COM's part)
    set key [format %%04X $pc]
    if {![info exists ::hjp($key)]} { set ::hjp($key) 0; set ::hjpr($key) [format "AF=%%04X BC=%%04X DE=%%04X HL=%%04X SP=%%04X" [reg af] [reg bc] [reg de] [reg hl] $sp] }
    incr ::hjp($key) }
  set ::prevk $k; set ::prevsp $sp; set ::prevpc $pc
  return 0 }
set ::prevpc 0
set ::hist {}
set ::retin %(retin)s
set ::kcells %(kcells)s
set ::p0top %(p0top)s
set ::hrdlo %(hrdlo)s
set ::dfloor %(dfloor)s
array set ::fw {}
if {$::kcells} { foreach r {{0xF323 0xF326} %(fwr)s} { debug set_watchpoint write_mem $r {} {set ::fw([format %%04X-%%s $::wp_last_address [wclass]]) 1} } }
set ::pokes {%(pokes)s}
array set ::cmd {%(cmds)s}
debug set_bp 0x0100 {} at0100
after time 200 { say "TIMEOUT hits=$::hits"; exit }
"""


def ranges(nums):
    nums = sorted(int(x) for x in nums)
    out, i = [], 0
    while i < len(nums):
        j = i
        while j + 1 < len(nums) and nums[j + 1] == nums[j] + 1:
            j += 1
        out.append(f"${nums[i]:04X}" + (f"-${nums[j]:04X}" if j > i else ""))
        i = j + 1
    return " ".join(out) if out else "-"


def main():
    args = sys.argv[1:]
    retin = 0
    kcells = 0
    if "--kcells" in args:           # MSXDOS.SYS's own reads / writes of the shared cells, by address
        args.remove("--kcells")
        kcells = 1
    p0top = "0x0007"
    if "--kcells-p0" in args:        # --kcells over all of page 0 below the FCBs ($0000-$005B), not $0000-$0007
        args.remove("--kcells-p0")
        p0top = "0x005B"
    kcr = []
    while "--kc" in args:            # --kc LO-HI (hex): more cells for KCRD / KCWR (--kcells), by address
        i = args.index("--kc")
        lo, hi = args[i + 1].split("-")
        kcr.append("{0x%s 0x%s}" % (lo, hi))
        del args[i:i + 2]
    fwr = []
    while "--fw" in args:            # --fw LO-HI (hex): more cells whose writers FW names, by address and class (--kcells)
        i = args.index("--fw")
        lo, hi = args[i + 1].split("-")
        fwr.append("{0x%s 0x%s}" % (lo, hi))
        del args[i:i + 2]
    if "--ret-in" in args:           # also log the kernel's returns into the TPA, by address
        args.remove("--ret-in")
        retin = 1
    pokes = []
    while "--poke" in args:          # --poke phase:ADDR=hexbytes (our bytes, written at that phase's start)
        i = args.index("--poke")
        ph, rest = args[i + 1].split(":")
        a, hx = rest.split("=")
        pokes.append("{%s 0x%s %s}" % (ph, a, hx))
        del args[i:i + 2]
    cmds = {"tiny": "TINY", "dir": "DIR", "clobber": "CLOBBER", "after": "DIR"}
    while "--cmd" in args:           # --cmd phase=TEXT: what is typed in that phase
        i = args.index("--cmd")
        ph, text = args[i + 1].split("=", 1)
        cmds[ph] = text
        del args[i:i + 2]
    files = []
    while "--file" in args:          # --file NAME.EXT=@path or NAME.EXT=text: one more file of ours on the disk
        i = args.index("--file")
        name, val = args[i + 1].split("=", 1)
        data = open(val[1:], "rb").read() if val.startswith("@") else val.replace("\\r", "\r").replace("\\n", "\n").encode()
        files.append((name, data))
        del args[i:i + 2]
    subject = None
    if "--subject" in args:          # --subject DIR: ours (DIR's MSXDOS.SYS, COMMAND.COM) instead of Microsoft's
        i = args.index("--subject")
        subject = args[i + 1]
        del args[i:i + 2]
    claim = 0
    if "--claim" in args:            # --claim N: a cartridge of ours claims N bytes before the disk ROM (m4_claim.asm,
        i = args.index("--claim")    # D-M4RELOC): MSXDOS.SYS sits whole pages lower, by the measured rule
        claim = int(args[i + 1])     # (m4_claim_20261216.out): its end the highest $xx80 not above the floor
        del args[i:i + 2]
    keys = args or ["CF"]
    for key in keys:
        log = probe_tmp.tmp(f"cc_{key}.log")
        dsk = probe_tmp.tmp(f"cc_{key}.dsk")
        img = bytearray(open(DOS, "rb").read())          # a copy: the original is never attached
        fat12_add(img, "TINY", "COM", TINY)
        fat12_add(img, "CLOBBER", "COM", CLOBBER)
        for name, data in files:
            n, e = name.split(".")
            fat12_add(img, n, e, data)
        if subject:
            for name in ("MSXDOS.SYS", "COMMAND.COM"):
                delete_file(img, name)
                fat12_add(img, *name.split("."), open(os.path.join(subject, name), "rb").read())
        open(dsk, "wb").write(img)
        floor = int(DFLOOR.get(key, "0xF100"), 16) - claim
        shift = 0
        while 0xDC80 - shift > floor:
            shift += 0x100
        cart = []
        if claim:
            rom = probe_tmp.tmp(f"cc_{key}_claim.rom")
            asm = os.path.join(HERE, "runs", "m4_claim.asm")
            subprocess.run(["pasmo", asm, rom], check=True, stdout=subprocess.DEVNULL)
            b = bytearray(open(rom, "rb").read())
            b[0x10:0x12] = claim.to_bytes(2, "little")
            open(rom, "wb").write(bytes(b) + bytes(16384 - len(b)))
            cart = ["-cart", rom]
            print(f"claim {claim}: floor ${floor:04X}, MSXDOS.SYS expected ${shift:04X} lower")
        script = probe_tmp.tmp(f"cc_{key}.tcl")
        open(script, "w").write("set throttle off\n" + DC.tcl_prelude() + TCL % {"log": log, "retin": retin, "kcells": kcells, "p0top": p0top, "hrdlo": "0x" + os.environ.get("ZB_HRD", "0"), "fwr": " ".join(fwr), "kcr": " ".join(kcr), "dfloor": "0x%04X" % floor, "base": "0x%04X" % (0xD606 - shift),
                                                                            "cells": "0x%04X 0x%04X" % (0xD613 - shift, 0xD6FF - shift), "pokes": " ".join(pokes),
                                                                            "cmds": " ".join("%s {%s}" % kv for kv in cmds.items())})
        t0 = time.time()
        proc = subprocess.Popen(omsx_preflight.guarded(
            [OMSX] + MACHINES[key] + cart + ["-diska", dsk, "-command", "set renderer none; set sound_driver null",
                                      "-script", script]),
            stdout=subprocess.DEVNULL, stderr=subprocess.PIPE, start_new_session=True)
        deadline = time.time() + 1200
        while proc.poll() is None and time.time() < deadline:
            time.sleep(1)
        if proc.poll() is None:
            os.killpg(os.getpgid(proc.pid), signal.SIGTERM)
        print(f"\n===== {key} (wall {time.time() - t0:.0f} s)")
        if not os.path.exists(log):
            print("NO READING", proc.stderr.read().decode(errors="replace")[-400:])
            continue
        for line in open(log).read().splitlines():
            tag = line.split(" ", 1)[0]
            if tag in ("TRD", "TWR", "KRD", "KCRD", "KCWR"):
                print(f"   {tag} {ranges(line.split()[1:])}")
            elif tag == "SCREEN":
                w, hx = DC._tcl_split(line.split(" ", 1)[1])
                w, b = int(w), bytes.fromhex(hx)
                rows = ["".join(chr(c) if 32 <= c < 127 else "." for c in b[r * w:(r + 1) * w]).rstrip()
                        for r in range(24)]
                while rows and not rows[-1]:
                    rows.pop()
                for t in rows[-4:]:
                    print(f"   |{t}")
            elif tag == "PHASE":
                print(f"-- {line}")
            else:
                print(f"   {line}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
