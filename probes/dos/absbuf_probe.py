#!/usr/bin/env python3
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
"""absbuf_probe -- D-P0ABSBUF: RDABS / WRABS through $0005 under Microsoft's MSX-DOS, the buffer in each page.

phase0-f37d.md found that the ROM's $F37D, called from a DOS environment we built from published page-0 services,
hangs on absolute sector I/O with the buffer in page 0 on the VG-8020 + NMS 1200 and the NMS 8250. This asks what
Microsoft's MSXDOS.SYS does there: a COPY of the oracle disk gets our ABSBUF.COM (probes/dos/absbuf.asm) and an
AUTOEXEC.BAT that runs it; each machine boots it under Microsoft's MSXDOS.SYS / COMMAND.COM.

Read through capture.tcl only: the program's own records ($0400-$047F, page 0) and the text screen. A call that has
not returned for 10 s is resumed (PC := hang_res) after the screen is kept, so a prompt shows.

    python3 -u probes/dos/absbuf_probe.py [CF VG M2]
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

OMSX = os.environ.get("OPENMSX") or shutil.which("openmsx") or "/opt/homebrew/bin/openmsx"
PASMO = os.environ.get("PASMO") or shutil.which("pasmo") or "pasmo"
# the reference disk (MSX-DOS 1.03 / COMMAND 1.08), from $DOSDISK only; never attached itself, only copies of it. Unset:
# opening it fails naming the variable. Runs with both files ours on a --base disk never open it (CI has none).
DOS = os.environ.get("DOSDISK") or "$DOSDISK (unset: the path of an MSX-DOS 1.03 disk image; COMMAND 1.11 from DOSCMD)"
MACHINES = {
    "CF": ["-machine", "National_CF-3300"],
    "VG": ["-machine", "Philips_VG_8020", "-ext", "Philips_NMS_1200"],
    "HB": ["-machine", "Philips_VG_8020_HBDF1"],      # zerobas's machine file: the VG-8020 with a Sony HBD-F1
    "M2": ["-machine", "Philips_NMS_8250"],
    "M5": ["-machine", "Philips_NMS_8255"],          # the NMS 8250's two-drive sibling
    # zerobas's disk ROM, pinned (probes/dos/zb_machine.py, cbios_machine.py): its own machine at a pushed tag, and
    # C-BIOS's release disk machine with the same disk ROM; ZB_MACHINE / CB_MACHINE name another build
    "ZB": ["-machine", os.environ.get("ZB_MACHINE", "ZBDOS_8e3c68c95")],
    "CB": ["-machine", os.environ.get("CB_MACHINE", "CBDOS_v0_35")],
    # D-MSWEEP: any openMSX machine, named by SWEEP_MACHINE (its clock and second drive: session_probe.py)
    "SW": ["-machine", os.environ.get("SWEEP_MACHINE", "National_CF-3300")],
}
STAT = {0: "read+write returned", 1: "write skipped (read not a FAT)", 2: "READ HUNG", 3: "WRITE HUNG"}


def assemble():
    out, sym = probe_tmp.tmp("ABSBUF.COM"), probe_tmp.tmp("absbuf.sym")
    p = subprocess.run([PASMO, os.path.join(HERE, "absbuf.asm"), out, sym], capture_output=True, text=True,
                       timeout=60)
    if p.returncode:
        raise SystemExit(f"pasmo failed:\n{p.stderr}")
    syms = {l.split()[0]: int(l.split()[2].rstrip("H"), 16) for l in open(sym) if " EQU " in l.replace("\t", " ")}
    return open(out, "rb").read(), syms


def screen_text(tcl_screen):
    w, hx = DC._tcl_split(tcl_screen)
    w, b = int(w), bytes.fromhex(hx)
    rows = ["".join(chr(c) if 32 <= c < 127 else "." for c in b[i * w:(i + 1) * w]).rstrip() for i in range(24)]
    return [r for r in rows if r]


def run(key, com, syms):
    out = probe_tmp.tmp(f"absbuf_{key}.txt")
    dsk = probe_tmp.tmp(f"absbuf_{key}.dsk")
    img = bytearray(open(DOS, "rb").read())          # a copy: the original is never attached
    fat12_add(img, "ABSBUF", "COM", com)
    fat12_add(img, "AUTOEXEC", "BAT", b"ABSBUF\r\n\x1a")
    open(dsk, "wb").write(img)
    script = probe_tmp.tmp(f"absbuf_{key}.tcl")
    open(script, "w").write("\n".join([
        "set throttle off",
        DC.tcl_prelude(own=[(0x0400, 0x0480, "absbuf's records")]),
        "set ::last -1; set ::same 0; set ::polls 0",
        "proc dump {why} {",
        f"  set f [open {{{out}}} a]",
        "  puts $f \"WHY $why\"",
        "  puts $f \"REC [cap::read 0x0400 0x48]\"",
        "  puts $f \"SCREEN [cap::screen]\"",
        "  close $f; exit }",
        "proc poll {} {",
        "  incr ::polls",
        "  set prog [cap::byte 0x0404]; set done [cap::byte 0x0405]",
        "  if {$done == 1} { dump done; return }",
        "  if {$prog eq $::last} { incr ::same } else { set ::same 0; set ::last $prog }",
        "  set armed [expr {[cap::word 0x0400] eq 16961}]",   # "AB": the program has started (not boot-time RAM)
        "  if {$armed && $prog > 0 && $::same >= 20} {",
        f"    set f [open {{{out}}} a]; puts $f \"HANGSCREEN $prog [cap::screen]\"; close $f",
        f"    reg pc {syms['hang_res']}; set ::same 0 }}",
        "  if {$::polls > 1200} { dump timeout; return }",
        "  after time 0.5 poll }",
        "after time 3 poll", ""]))
    if os.path.exists(out):
        os.unlink(out)
    proc = subprocess.Popen(omsx_preflight.guarded(
        [OMSX] + MACHINES[key] + ["-diska", dsk, "-command", "set renderer none; set sound_driver null",
                                  "-script", script]),
        stdout=subprocess.DEVNULL, stderr=subprocess.PIPE, start_new_session=True)
    deadline = time.time() + 420
    while proc.poll() is None and time.time() < deadline:
        time.sleep(0.5)
    if proc.poll() is None:
        os.killpg(os.getpgid(proc.pid), signal.SIGTERM)
    if not os.path.exists(out):
        return None, proc.stderr.read().decode(errors="replace")[-500:], []
    lines = open(out).read().splitlines()
    kv = {l.split(" ", 1)[0]: l.split(" ", 1)[1] for l in lines if not l.startswith("HANGSCREEN")}
    hangs = [(l.split(" ", 2)[1], screen_text(l.split(" ", 2)[2])) for l in lines if l.startswith("HANGSCREEN")]
    seg = [s for s in DC.segments(kv["REC"]) if s["kind"] == "D"]
    rec = seg[0]["data"] if seg and len(seg[0]["data"]) == 0x48 else None
    return rec, kv.get("WHY"), hangs + [("end", screen_text(kv["SCREEN"]))]


def main():
    keys = sys.argv[1:] or list(MACHINES)
    com, syms = assemble()
    for k in keys:
        rec, why, screens = run(k, com, syms)
        print(f"\n{k}: end={why}")
        if rec is None or rec[:4] != b"ABSB":
            print("   NO READING")
        else:
            for i in range(4):
                r = rec[8 + 16 * i:8 + 16 * i + 16]
                buf = struct.unpack_from("<H", r, 0)[0]
                print(f"   buffer ${buf:04X} (page {buf >> 14}): {STAT.get(r[6], r[6])}; RDABS A={r[2]:02X} F={r[3]:02X}"
                      f" first={r[8:12].hex()} sum={struct.unpack_from('<H', r, 12)[0]:04X}; WRABS A={r[4]:02X}")
        for tag, scr in screens:
            print(f"   screen ({'at the hang of row ' + tag if tag != 'end' else 'at the end'}):")
            for line in scr[-8:]:
                print(f"   |{line}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
