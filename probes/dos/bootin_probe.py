#!/usr/bin/env python3
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
"""bootin_probe -- D-P0SURFACE, contract A: what a MSXDOS.SYS finds at its entry, on each machine.

On a COPY of the oracle disk, Microsoft's MSXDOS.SYS is deleted and our probes/dos/bootin.asm (6.5 KB, larger than
Microsoft's 2432 bytes) added under that name, so the disk ROM and the disk's boot sector start ours. It records its
entry state and three calls at $C700 (the probe's own), read back through capture.tcl.

    python3 -u probes/dos/bootin_probe.py [CF VG HB ZB M2]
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
from absbridge_probe import replace_file  # noqa: E402

INPLACE = False
BASE = None                                        # --base PATH: a disk image to put the stand-in on (default: the oracle disk)

MACHINES = dict(MACHINES)                         # ZB, CB: pinned machines (absbuf_probe.MACHINES)


def delete_file(img, name):
    """Delete a root-directory file on an image COPY: entry -> E5h, its clusters freed in every FAT."""
    p = DC.bpb(img)
    fat_len = p["sectors_per_fat"] * p["bytes_per_sector"]
    for i in range(p["root_entries"]):
        off = p["root_off"] + 32 * i
        e = img[off:off + 32]
        if e[0] in (0, 0xE5):
            continue
        n = e[0:8].decode("latin-1").rstrip() + "." + e[8:11].decode("latin-1").rstrip()
        if n != name:
            continue
        for c in DC._chain(bytes(img), p, struct.unpack_from("<H", e, 26)[0]):
            for f in range(p["fats"]):
                base = p["fat_off"] + f * fat_len
                o = base + c * 3 // 2
                v = struct.unpack_from("<H", img, o)[0]
                v = (v & 0x000F) if c & 1 else (v & 0xF000)
                struct.pack_into("<H", img, o, v)
        img[off] = 0xE5
        return
    raise SystemExit(f"{name} not on the image")


def assemble(pad=6000, order="231"):
    d = probe_tmp.tmp(f"bootin_pad{pad}_{order}")
    os.makedirs(d, exist_ok=True)
    shutil.copy(os.path.join(HERE, "bootin.asm"), d)
    open(os.path.join(d, "bootin_pad.inc"), "w").write(f"PAD equ {pad}\n" + "".join(
        f"ORDER{i + 1} equ {c}\n" for i, c in enumerate(order)))
    out, sym = os.path.join(d, "bootin.bin"), os.path.join(d, "bootin.sym")
    p = subprocess.run([PASMO, "bootin.asm", out, sym], cwd=d, capture_output=True, text=True, timeout=60)
    if p.returncode:
        raise SystemExit(f"pasmo failed:\n{p.stderr}")
    syms = {l.split()[0]: int(l.split()[2].rstrip("H"), 16) for l in open(sym) if " EQU " in l.replace("\t", " ")}
    return open(out, "rb").read(), syms


def run(key, binary, syms):
    out = probe_tmp.tmp(f"bootin_{key}.txt")
    dsk = probe_tmp.tmp(f"bootin_{key}.dsk")
    img = bytearray(open(BASE or DOS, "rb").read())  # a copy: the original is never attached
    if BASE:                                         # a disk formatted by a ROM: the stand-in is its only file
        names = {e["name"] for e in DC.disk_contents(bytes(img))["entries"]}
        if "MSXDOS.SYS" in names:
            delete_file(img, "MSXDOS.SYS")
        fat12_add(img, "MSXDOS", "SYS", binary)
    elif INPLACE:
        replace_file(img, "MSXDOS.SYS", binary)    # its own directory entry and clusters
    else:
        delete_file(img, "MSXDOS.SYS")
        fat12_add(img, "MSXDOS", "SYS", binary)
    open(dsk, "wb").write(img)
    script = probe_tmp.tmp(f"bootin_{key}.tcl")
    open(script, "w").write("\n".join([
        "set throttle off",
        DC.tcl_prelude(own=[(0xC700, 0xC750, "bootin's records")]),
        "set ::last -1; set ::same 0; set ::polls 0; set ::lastrec {}; set ::resets 0; set ::seen 0",
        "proc dump {why} {",
        f"  set f [open {{{out}}} a]",
        "  puts $f \"WHY $why\"",
        "  set r [cap::read 0xC700 0x50]",
        "  if {[cap::word 0xC700] ne 20290 && $::lastrec ne {}} { set r $::lastrec }",   # a reset wiped it: the last seen
        "  puts $f \"REC $r\"",
        "  puts $f \"RESETS $::resets\"",
        "  puts $f \"SCREEN [cap::screen]\"",
        "  close $f; exit }",
        "proc poll {} {",
        "  incr ::polls",
        "  if {[cap::byte 0xC705] == 1} { dump done; return }",
        "  set armed [expr {[cap::word 0xC700] eq 20290}]",      # "BO": our program is running
        "  if {$armed} { set ::lastrec [cap::read 0xC700 0x50]; set ::seen 1 } elseif {$::seen} { incr ::resets; set ::seen 0 }",
        "  if {$armed} { incr ::same }",
        f"  if {{$armed && $::same >= 20}} {{ reg pc {syms['hang_res']}; set ::same 0 }}",
        "  if {$::polls > 240} { dump timeout; return }",
        "  after time 0.5 poll }",
        # the record as our code reports it, saved at each call of our `report` (our own code's address; the condition
        # keeps a ROM at the same address from triggering it)
        f"proc saverec {{}} {{ set f [open {{{out}.rep}} a]; puts $f [cap::read 0xC700 0x50]; close $f }}",
        f"debug set_bp {syms['report']} {{[cap::byte 0x0100] eq 195 && [cap::word 0xC700] eq 20290}} saverec",
        "after time 2 poll", ""]))
    if os.path.exists(out):
        os.unlink(out)
    proc = subprocess.Popen(omsx_preflight.guarded(
        [OMSX] + MACHINES[key] + ["-diska", dsk, "-command", "set renderer none; set sound_driver null",
                                  "-script", script]),
        stdout=subprocess.DEVNULL, stderr=subprocess.PIPE, start_new_session=True)
    deadline = time.time() + 240
    while proc.poll() is None and time.time() < deadline:
        time.sleep(0.5)
    if proc.poll() is None:
        os.killpg(os.getpgid(proc.pid), signal.SIGTERM)
    if not os.path.exists(out):
        return None, proc.stderr.read().decode(errors="replace")[-400:], []
    kv = {l.split(" ", 1)[0]: l.split(" ", 1)[1] for l in open(out).read().splitlines()}
    if os.path.exists(out + ".rep"):
        reps = open(out + ".rep").read().splitlines()
        if reps:
            kv["REC"] = reps[-1] if "BOOT" not in kv.get("REC", "") or kv.get("WHY") != "done" else kv["REC"]
            kv["WHY"] = f"{kv.get('WHY')}, {len(reps)} report(s)"
    seg = [s for s in DC.segments(kv["REC"]) if s["kind"] == "D"]
    rec = seg[0]["data"] if seg and len(seg[0]["data"]) == 0x50 else None
    return rec, f"{kv.get('WHY')}; our record vanished {kv.get('RESETS')} time(s)", screen_text(kv["SCREEN"])


def main():
    args = sys.argv[1:]
    pad = 6000
    if "--pad" in args:
        i = args.index("--pad")
        pad = int(args[i + 1])
        del args[i:i + 2]
    global INPLACE
    if "--inplace" in args:
        INPLACE = True
        args.remove("--inplace")
    order = "231"
    if "--order" in args:                     # the tests' order: 1 RDSLT, 2 $F37D, 3 $0005 (e.g. 3 = $0005 first)
        i = args.index("--order")
        order = args[i + 1]
        del args[i:i + 2]
        if sorted(order) != ["1", "2", "3"]:
            raise SystemExit("--order is a permutation of 123")
    if "--base" in args:                      # boot from another disk image (e.g. one zerobas's FORMAT wrote)
        global BASE
        i = args.index("--base")
        BASE = args[i + 1]
        del args[i:i + 2]
    if "--zb" in args:                        # ZB: a machine of our own (probes/dos/zb_machine.py), not the shared one
        i = args.index("--zb")
        MACHINES["ZB"] = ["-machine", args[i + 1]]
        del args[i:i + 2]
    keys = args or ["CF", "VG", "HB", "ZB", "M2"]
    binary, syms = assemble(pad, order)
    print(f"order {order} (1 RDSLT, 2 $F37D, 3 $0005); ZB = {MACHINES['ZB'][1]}")
    print(f"stand-in MSXDOS.SYS: {len(binary)} bytes")
    for k in keys:
        rec, why, scr = run(k, binary, syms)
        print(f"\n{k}: end={why}")
        if rec is None or rec[:4] != b"BOOT":
            print("   NOT ENTERED (no record)")
            for line in scr[-6:]:
                print(f"   |{line}")
            continue
        w = lambda o: struct.unpack_from("<H", rec, o)[0]  # noqa: E731
        where = {1: "at $0100", 2: "PAST $0100 (via the NOP slide)"}.get(rec[34], f"? ({rec[34]})")
        print(f"   entered {where}; whole file loaded: {'yes' if rec[35] else 'NO'}")
        print(f"   AF={w(8):04X} BC={w(10):04X} DE={w(12):04X} HL={w(14):04X} IX={w(16):04X} IY={w(18):04X} "
              f"SP={w(20):04X}")
        print(f"   AF'={w(28):04X} BC'={w(22):04X} DE'={w(24):04X} HL'={w(26):04X} I={rec[30]:02X} "
              f"interrupts={'on' if rec[31] else 'off'}")
        print(f"   port A8h={rec[32]:02X} (pages 0-3: " + " ".join(str((rec[32] >> (2 * p)) & 3) for p in range(4))
              + f"); page 3's secondary register={'not expanded' if rec[33] == 0xFF else f'{rec[33]:02X}'}")
        for i, name in enumerate(("T1 RDSLT $000C own byte (expect A=5A)", "T2 $F37D version", "T3 $0005 version")):
            r = rec[40 + 8 * i:48 + 8 * i]
            st = {0: "returned", 2: "did not return (hang or reset)", 0xFF: "not run"}.get(r[0], f"status {r[0]}")
            print(f"   {name}: {st}" + (f"; A={r[1]:02X} F={r[2]:02X} HL={w(44 + 8 * i):04X} BC={w(46 + 8 * i):04X}"
                                         if r[0] == 0 else "") + (f"; then $0005-$0007 = {rec[68 + 4 * i:71 + 4 * i].hex()}"
                                                                  if r[0] == 0 else ""))
        print(f"   page 0 $0005-$0007 at entry: {rec[64:67].hex()}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
