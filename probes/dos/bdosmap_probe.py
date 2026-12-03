#!/usr/bin/env python3
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
"""bdosmap_probe -- completeness map S7: which ROM entries MSXDOS.SYS's $0005 uses for each BDOS function.

Ruling 2026-12-03: calls of Microsoft's code into the ROMs are calls on an external interface (targets, registers).
A copy of the oracle disk with our BDOSMAP.COM (probes/dos/bdosmap.asm, started from AUTOEXEC.BAT) and SECOND.DAT.
From BDOSMAP's start until it writes FFh to its ROW cell, every move of control from RAM code outside the TPA (page 0,
MSXDOS.SYS's resident part from ($0006) up, the RAM routines and hooks) into a ROM is recorded with the row it belongs
to, its source class, target, slot and registers. Returns into a ROM (SP two higher) are not addressed.

    python3 -u probes/dos/bdosmap_probe.py [CF HB M2]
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
set ::on 0; set ::prevk tpa; set ::prevsp 0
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
    if {$row == 255 && $k eq "tpa"} { say "DONE"; exit }
    if {$k eq "rom" && $::prevk ne "tpa" && $sp != $::prevsp + 2} {
      say [format "CALL %%s %%s %%04X %%s AF=%%04X BC=%%04X DE=%%04X HL=%%04X IX=%%04X IY=%%04X" $row $::prevk $pc \
        [string map {" " "-"} [get_selected_slot [expr {$pc >> 14}]]] [reg af] [reg bc] [reg de] [reg hl] [reg ix] [reg iy]] } }
  set ::prevk $k; set ::prevsp $sp
  return 0 }
debug set_bp 0x0100 {} at0100
after time 120 { say "TIMEOUT"; exit }
"""


def table_functions():
    """the function of each row, read from bdosmap.asm's own `rows` table"""
    src = open(os.path.join(HERE, "bdosmap.asm")).read()
    body = src[src.index("rows:"):]
    return [int(m, 16) for m in re.findall(r"db (?:rows:\s*)?([0-9A-F]{2})h,\d", body)]


def main():
    keys = sys.argv[1:] or ["CF"]
    com_path = probe_tmp.tmp("BDOSMAP.COM")
    p = subprocess.run([PASMO, "bdosmap.asm", com_path], cwd=HERE, capture_output=True, text=True, timeout=60)
    if p.returncode:
        raise SystemExit(p.stderr)
    com = open(com_path, "rb").read()
    funcs = table_functions()
    for key in keys:
        log = probe_tmp.tmp(f"bdosmap_{key}.log")
        dsk = probe_tmp.tmp(f"bdosmap_{key}.dsk")
        img = bytearray(open(DOS, "rb").read())          # a copy: the original is never attached
        fat12_add(img, "BDOSMAP", "COM", com)
        fat12_add(img, "SECOND", "DAT", SECOND)
        fat12_add(img, "AUTOEXEC", "BAT", b"BDOSMAP\r\n\x1a")
        open(dsk, "wb").write(img)
        script = probe_tmp.tmp(f"bdosmap_{key}.tcl")
        open(script, "w").write("set throttle off\n" + DC.tcl_prelude(own=[(0x0100, 0x0103, "BDOSMAP's first bytes"),
                                                                           (0xB000, 0xB001, "BDOSMAP's row cell")])
                                + TCL % {"log": log, "first": com[:3].hex()})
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
        per = collections.OrderedDict()
        for l in lines:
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
    return 0


if __name__ == "__main__":
    sys.exit(main())
