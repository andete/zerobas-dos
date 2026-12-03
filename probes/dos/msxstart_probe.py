#!/usr/bin/env python3
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
"""msxstart_probe -- D-P0SURFACE: MSXDOS.SYS's own start, as calls into the ROMs (targets and registers).

Ruling 2026-12-03 (docs/spec-plan.md): Microsoft's MSXDOS.SYS calling into the disk ROM or the BIOS is a call on an
external interface; its target (an entry address) and the registers may be recorded. Never a PC inside either side,
never a byte.

An unmodified COPY of the oracle disk boots. The window opens when control reaches $0100 with RAM in page 0
(MSXDOS.SYS's entry, MSX2 TH ch.3 1.3) and closes at the next such arrival (COMMAND.COM's start, same section). Inside
it, a per-instruction check records each move of control from RAM into a ROM in pages 0-2: the target address, the
ROM's slot, and AF BC DE HL IX IY SP. A move that comes with SP two higher than the instruction before is a RET back
into a ROM that had called RAM code: counted, never given an address.

    python3 -u probes/dos/msxstart_probe.py [CF HB M2]
"""
import collections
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
from absbuf_probe import MACHINES, DOS, OMSX  # noqa: E402

TCL = r"""
set ::log [open {%(log)s} w]
proc say {s} { puts $::log $s; flush $::log }
set ::win 0; set ::prevrom 0; set ::prevsp 0; set ::rets 0; set ::n 0
proc ramp0 {} { expr {[get_selected_slot 0] eq [get_selected_slot 3]} }
proc at0100 {} {
  if {![ramp0]} { return }
  if {$::win == 0} {
    set ::win 1; set ::ram [get_selected_slot 3]
    say "OPEN [machine_info time] ram=$::ram"
    set ::cond [debug set_condition {[trk]} {}]
  } elseif {$::win == 1} {
    set ::win 2
    debug remove_condition $::cond
    say "CLOSE [machine_info time] transitions=$::n returns=$::rets"
    after time 1 exit
  } }
proc trk {} {
  set pc [reg pc]; set sp [reg sp]
  set p [expr {$pc >> 14}]
  if {$p == 3} { set ::prevrom 0; set ::prevsp $sp; return 0 }
  set s [get_selected_slot $p]
  set rom [expr {$s ne $::ram}]
  if {$rom && !$::prevrom} {
    if {$sp == $::prevsp + 2} { incr ::rets } else {
      incr ::n
      say [format "CALL %%04X slot=%%s AF=%%04X BC=%%04X DE=%%04X HL=%%04X IX=%%04X IY=%%04X SP=%%04X" $pc [string map {" " "-"} $s] \
        [reg af] [reg bc] [reg de] [reg hl] [reg ix] [reg iy] $sp] } }
  set ::prevrom $rom; set ::prevsp $sp
  return 0 }
debug set_bp 0x0100 {} at0100
after time 120 { say "TIMEOUT win=$::win"; exit }
"""


def main():
    keys = sys.argv[1:] or ["CF", "HB", "M2"]
    for key in keys:
        log = probe_tmp.tmp(f"msxstart_{key}.log")
        dsk = probe_tmp.tmp(f"msxstart_{key}.dsk")
        open(dsk, "wb").write(open(DOS, "rb").read())        # a copy: the original is never attached
        script = probe_tmp.tmp(f"msxstart_{key}.tcl")
        open(script, "w").write("set throttle off\n" + DC.tcl_prelude() + TCL % {"log": log})
        t0 = time.time()
        proc = subprocess.Popen(omsx_preflight.guarded(
            [OMSX] + MACHINES[key] + ["-diska", dsk, "-command", "set renderer none; set sound_driver null",
                                      "-script", script]),
            stdout=subprocess.DEVNULL, stderr=subprocess.PIPE, start_new_session=True)
        deadline = time.time() + 900
        while proc.poll() is None and time.time() < deadline:
            time.sleep(0.5)
        if proc.poll() is None:
            os.killpg(os.getpgid(proc.pid), signal.SIGTERM)
        lines = open(log).read().splitlines() if os.path.exists(log) else []
        calls = [l for l in lines if l.startswith("CALL ")]
        print(f"\n{key}: {len(calls)} call(s) into a ROM, wall {time.time() - t0:.0f} s")
        for l in lines:
            if not l.startswith("CALL "):
                print(f"   {l}")
        byt = collections.OrderedDict()
        for c in calls:
            f = c.split()
            k = (f[1], f[2])
            byt.setdefault(k, []).append(" ".join(f[3:]))
        for (tgt, slot), regs in byt.items():
            print(f"   ${tgt} {slot:10s} x{len(regs):<4d} first: {regs[0]}")
        print("   order of first calls: " + " ".join(f"${t}" for t, _ in byt))
    return 0


if __name__ == "__main__":
    sys.exit(main())
