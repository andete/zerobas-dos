#!/usr/bin/env python3
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
"""absbridge_transplant -- D-ABSBRIDGE step 2: which cells make the CF-3300's page-0 WRABS work.

Rulings 2026-12-03 (docs/spec-plan.md): bytes may be copied between two machines inside one openMSX process as long
as they never leave it; afterwards the cells found may be read. So, in ONE openMSX process:
  machine A: Microsoft's MSX-DOS, our exerciser as a .COM (absbridge.asm variant 6), paused before the page-0 WRABS
             -- the write works from this state (variant 3);
  machine B: our stand-in MSXDOS.SYS (variant 7), paused at the same point, with rewind on -- the write hangs from
             this state (variant 5).
cap::diff lists the addresses whose bytes differ (addresses only); each trial rewinds B to the pause, cap::transplant
copies a subset of them from A to B, releases B and records whether the write returned. Controls: nothing
transplanted must hang, everything transplanted must work, and A released at the end must work. A ddmin search then
shrinks the set to a minimal one. Output: addresses and outcomes only.

    python3 -u probes/dos/absbridge_transplant.py [CF|M2|HB] [--ranges 0xDE00-0xF380,0xF3AE-0xFD9A]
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
from absbuf_probe import MACHINES, DOS, OMSX, PASMO  # noqa: E402
from absbridge_probe import build, replace_file  # noqa: E402

TCL = r"""
set ::log [open {%(log)s} w]
proc say {s} { puts $::log $s; flush $::log }
set ::A [activate_machine]
set ::ranges {%(ranges)s}
set cap::pair_code %(code)s
set ::fixedr {%(fixed)s}
set ::ctlonly %(ctlonly)s
set ::phase bootA
set ::polls 0
set ::selftest %(selftest)s
set ::setupA 0; set ::setupB 0
# selftest: our own program on a C-BIOS machine -- pause, then "works" only if $D123 holds 5Ah; A has it, and the two
# machines also differ in 16 noise bytes at $D200. The method must find exactly $D123.
proc plant {which} {
  debug write_block memory 0xC000 [binary format H* {%(prog)s}]
  debug write_block memory 0xC700 [binary format H* [string repeat 00 48]]
  debug write memory 0xC726 0xFF
  if {$which eq "A"} { debug write memory 0xD123 0x5A } else { debug write memory 0xD123 0x00 }
  for {set i 0} {$i < 16} {incr i} { debug write memory [expr {0xD200 + $i}] [expr {($which eq "A" ? 17 : 91) * ($i + 1) & 255}] }
  reg pc 0xC000 }
proc waiting {} { expr {[cap::byte 0xC707] eq 1} }
proc result {} {
  set d [cap::byte 0xC705]; set s0 [cap::byte 0xC716]; set st [cap::byte 0xC726]
  if {$d == 1 && $s0 == 0 && $st == 0} { return works }
  return "hangs(done=$d,status=$s0/$st)" }
proc poll {} {
  incr ::polls
  if {$::polls > 400} { say "TIMEOUT in $::phase"; exit }
  if {$::phase eq "bootA"} {
    if {$::selftest && !$::setupA && $::polls >= 4} { plant A; set ::setupA 1 }
    if {[waiting]} {
      say "A paused at [machine_info time]"
      set ::phase bootB
      set ::B [create_machine]
      ${::B}::load_machine %(machine)s
      if {!$::selftest} { ${::B}::diska {%(dskb)s} }
      ${::B}::reverse start
      activate_machine $::B
      set ::polls 0
    }
    after time 0.5 poll; return }
  if {$::phase eq "bootB"} {
    if {$::selftest && !$::setupB && $::polls >= 4} { plant B; set ::setupB 1; set ::plantB [machine_info time] }
    # a rewind replays from the last snapshot (one a second) and does not replay debugger writes: the selftest's
    # planting must lie before a snapshot, so its rewind point is taken 1.5 s after it
    if {[waiting] && (!$::selftest || [machine_info time] > $::plantB + 1.5)} {
      set ::t0 [machine_info time]
      say "B paused at $::t0; reverse [reverse status]"
      foreach m [list $::A $::B] {
        activate_machine $m
        say "SLOTS $m [get_selected_slot 0] | [get_selected_slot 1] | [get_selected_slot 2] | [get_selected_slot 3]" }
      activate_machine $::B
      if {$cap::pair_code} { say "RAM pages (both machines) [cap::pair_ram $::A $::B]" }
      if {[catch {set ::D [cap::diff $::A $::B $::ranges]} e]} { say "ERROR diff: $e"; exit }
      set ::F [expr {[llength $::fixedr] ? [cap::diff $::A $::B $::fixedr] : {}}]
      say "DIFF [llength $::D] $::D"
      say "FIXED [llength $::F] (always transplanted)"
      set ::phase trials
      set ::queue [list {} $::D]
      set ::ctl 0
      # nothing is written AT the rewind point: openMSX records debugger writes in its replay history, so a write at
      # t0 would come back with every rewind to t0 (measured 2026-12-03, the selftest)
      after time 0.2 next_trial; return }
    after time 0.5 poll; return }
}
proc start_trial {set} {
  set ::cur $set
  # reverse goto replaces the machine: it comes back under a NEW id (measured on C-BIOS, 2026-12-03)
  if {[catch {reverse goto $::t0} e]} { say "ERROR reverse goto: $e"; finish; return }
  set ::B [activate_machine]
  # after a rewind openMSX replays the old future (our earlier writes included) until told not to
  if {[catch {reverse truncatereplay} e]} { say "ERROR truncatereplay: $e"; finish; return }
  after time 0.2 continue_trial }
proc continue_trial {} {
  if {![waiting]} {
    say "ERROR rewind: B is not at its pause at [machine_info time]; trial not valid; machines [list_machines] active [activate_machine] A=$::A flag=[cap::byte 0xC707] pc=[reg pc] slots=[get_selected_slot 2]|[get_selected_slot 3]"
    finish; return }
  if {[catch {cap::transplant $::A $::B [concat $::F $::cur]} e]} { say "ERROR transplant: $e"; finish; return }
  debug write memory 0xC707 2
  after time 4 check }
proc next_trial {} {
  if {$::ctl < 2} { start_trial [lindex $::queue $::ctl]; return }
  ddmin_next }
proc check {} {
  if {[catch check_body e]} { say "ERROR check: $e"; exit } }
proc check_body {} {
  set r [result]
  incr ::ntrial
  say "TRIAL $::ntrial size [llength $::cur] $r"
  if {$::ctl < 2} {
    if {$::ctl == 0} { say "CONTROL none-transplanted $r" } else { say "CONTROL all-transplanted $r" }
    incr ::ctl
    if {$::ctl == 2} {
      if {$r ne "works"} { say "STOP: transplanting everything does not make it work"; finish; return }
      if {$::ctlonly} { finish; return }
      set ::C $::D; set ::n 2; set ::i 0; mkchunks
    }
    next_trial; return }
  ddmin_result $r }
proc mkchunks {} {
  set ::chunks {}
  set len [llength $::C]
  for {set k 0} {$k < $::n} {incr k} {
    set a [expr {$k * $len / $::n}]; set b [expr {($k + 1) * $len / $::n - 1}]
    lappend ::chunks [lrange $::C $a $b] } }
proc minus {set chunk} { set out {}; foreach x $set { if {[lsearch -exact $chunk $x] < 0} { lappend out $x } }; return $out }
proc ddmin_next {} {
  if {[llength $::C] <= 1} { finish; return }
  start_trial [minus $::C [lindex $::chunks $::i]] }
proc ddmin_result {r} {
  if {$r eq "works"} {
    set ::C [minus $::C [lindex $::chunks $::i]]
    set ::n [expr {max($::n - 1, 2)}]; if {$::n > [llength $::C]} { set ::n [llength $::C] }
    set ::i 0; mkchunks; ddmin_next; return }
  incr ::i
  if {$::i >= [llength $::chunks]} {
    if {$::n >= [llength $::C]} { finish; return }
    set ::n [expr {min(2 * $::n, [llength $::C])}]; set ::i 0; mkchunks }
  ddmin_next }
proc finish {} {
  if {[info exists ::C]} { say "MIN [llength $::C] $::C" }
  activate_machine $::A
  debug write memory 0xC707 2
  after time 4 { say "CONTROL A-released [result]"; exit } }
set ::ntrial 0
after time 3 poll
"""


def selftest_prog():
    """The self-test's program (ours), assembled: pause at $C707, then works only if ($D123) = 5Ah."""
    d = probe_tmp.tmp("tp_selftest")
    os.makedirs(d, exist_ok=True)
    open(os.path.join(d, "st.asm"), "w").write(
        "        org 0C000h\n        di\n        ld a,1\n        ld (0C707h),a\n"
        "wait:   ld a,(0C707h)\n        cp 2\n        jr nz,wait\n        ld a,(0D123h)\n        cp 5Ah\n"
        "        jr nz,hang\n        ld a,1\n        ld (0C705h),a\n        xor a\n        ld (0C726h),a\n"
        "done:   jr done\nhang:   jr hang\n        end\n")
    p = subprocess.run([PASMO, "st.asm", "st.bin"], cwd=d, capture_output=True, text=True, timeout=60)
    if p.returncode:
        raise SystemExit(p.stderr)
    return open(os.path.join(d, "st.bin"), "rb").read().hex()


def main():
    args = sys.argv[1:]
    ranges = "0xDE00-0xF380,0xF3AE-0xFD9A"
    if "--ranges" in args:
        i = args.index("--ranges")
        ranges = args[i + 1]
        del args[i:i + 2]
    fixed = ""
    if "--fixed" in args:
        i = args.index("--fixed")
        fixed = args[i + 1]
        del args[i:i + 2]
    ctlonly = "--controls-only" in args
    if ctlonly:
        args.remove("--controls-only")
    code = "--code" in args
    if code:
        args.remove("--code")
    selftest = "--selftest" in args
    if selftest:
        args.remove("--selftest")
    key = args[0] if args else "CF"
    machine = ("C-BIOS_MSX1_EU" if selftest else
               MACHINES[key][1] if MACHINES[key][0] == "-machine" and len(MACHINES[key]) == 2 else None)
    if machine is None:
        raise SystemExit(f"{key}: a single-machine-file key is needed for create_machine")
    tcl_ranges = " ".join("{%s %s}" % tuple(r.split("-")) for r in ranges.split(","))
    if selftest:
        ranges = "0xD000-0xD300"
        tcl_ranges = "{0xD000 0xD300}"
    prog = selftest_prog() if selftest else ""
    com_a, _ = build(6)
    com_b, _ = build(7)
    dska, dskb = probe_tmp.tmp(f"tp_{key}_A.dsk"), probe_tmp.tmp(f"tp_{key}_B.dsk")
    img = bytearray(open(DOS, "rb").read())                 # copies: the original is never attached
    fat12_add(img, "ABSBRIDG", "COM", com_a)
    fat12_add(img, "AUTOEXEC", "BAT", b"ABSBRIDG\r\n\x1a")
    open(dska, "wb").write(img)
    img = bytearray(open(DOS, "rb").read())
    replace_file(img, "MSXDOS.SYS", com_b)
    open(dskb, "wb").write(img)
    log = probe_tmp.tmp(f"tp_{key}.log")
    script = probe_tmp.tmp(f"tp_{key}.tcl")
    open(script, "w").write("set throttle off\n" + DC.tcl_prelude(own=[(0xC700, 0xC730, "absbridge's records")])
                            + TCL % {"log": log, "ranges": tcl_ranges, "machine": machine, "dskb": dskb,
                                     "selftest": int(selftest), "prog": prog, "code": int(code),
                                     "ctlonly": int(ctlonly),
                                     "fixed": " ".join("{%s %s}" % tuple(r.split("-")) for r in fixed.split(",") if r)})
    first = ["-machine", machine] if selftest else MACHINES[key] + ["-diska", dska]
    proc = subprocess.Popen(omsx_preflight.guarded(
        [OMSX] + first + [ "-command", "set renderer none; set sound_driver null",
                                  "-script", script]),
        stdout=subprocess.DEVNULL, stderr=subprocess.PIPE, start_new_session=True)
    deadline = time.time() + int(os.environ.get("TP_WALL", "900"))
    while proc.poll() is None and time.time() < deadline:
        time.sleep(1)
    if proc.poll() is None:
        os.killpg(os.getpgid(proc.pid), signal.SIGTERM)
    if not os.path.exists(log):
        print(f"{key}: NO READING {proc.stderr.read().decode(errors='replace')[-500:]}")
        return 2
    for line in open(log):
        line = line.rstrip()
        if line.startswith("DIFF "):
            parts = line.split()
            addrs = [int(x) for x in parts[2:]]
            print(f"DIFF {parts[1]} addresses: " + " ".join(f"${a:04X}" for a in addrs))
        elif line.startswith("MIN "):
            parts = line.split()
            print(f"MIN {parts[1]}: " + " ".join(f"${int(a):04X}" for a in parts[2:]))
        else:
            print(line)
    return 0


if __name__ == "__main__":
    sys.exit(main())
