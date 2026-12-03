#!/usr/bin/env python3
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
"""fcbcopy_probe -- completeness map S7: which bytes of the caller's FCB MSXDOS.SYS hands back after each FCB function.

Boots an unmodified COPY of the oracle disk plus FCBCOPY.COM (probes/dos/fcbcopy.asm), types FCBCOPY at the prompt,
waits for its done flag and reads its record ($B000, its own) through capture.tcl. Per step it prints which FCB bytes
the call itself changed (against the FCB after the step's own setup) through $0005 (MSXDOS.SYS) and through $F37D (the disk ROM directly), and every byte where the two
differ; the input pattern is known (fcbcopy.asm), so nothing else is needed.

    python3 -u probes/dos/fcbcopy_probe.py CF [HB M2]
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
from absbuf_probe import MACHINES, DOS, OMSX, PASMO, screen_text  # noqa: E402

FN = {0x0F: "FOPEN", 0x14: "RDSEQ", 0x24: "SETRND", 0x21: "RDRND", 0x23: "FSIZE", 0x27: "RDBLK", 0x10: "FCLOSE",
      0x16: "FMAKE", 0x15: "WRSEQ", 0x26: "WRBLK", 0x17: "FREN", 0x13: "FDEL"}
RLEN = 44
NAMES = {"SIMPLE  BAS": 1, "ZZW     TMP": 2, "ZZR     TMP": 4}


def assemble():
    d = probe_tmp.tmp("fcbcopy")
    os.makedirs(d, exist_ok=True)
    out = os.path.join(d, "FCBCOPY.COM")
    p = subprocess.run([PASMO, "fcbcopy.asm", out], cwd=HERE, capture_output=True, text=True, timeout=60)
    if p.returncode:
        raise SystemExit(p.stderr)
    return open(out, "rb").read()


def fresh(name):
    """the FCB as fcbcopy.asm's `fresh` sets it: drive 0, name, +12 = 0, +13..+36 = C0h + offset, sentinels"""
    b = bytearray(40)
    b[1:12] = name.encode()
    for k in range(13, 37):
        b[k] = 0xC0 + k
    b[37:40] = b"\x5a\x5b\x5c"
    return b


def run(key, com):
    log = probe_tmp.tmp(f"fcbcopy_{key}.log")
    dsk = probe_tmp.tmp(f"fcbcopy_{key}.dsk")
    img = bytearray(open(DOS, "rb").read())          # a copy: the original is never attached
    fat12_add(img, "FCBCOPY", "COM", com)
    open(dsk, "wb").write(img)
    script = probe_tmp.tmp(f"fcbcopy_{key}.tcl")
    open(script, "w").write("set throttle off\n" + DC.tcl_prelude(own=[(0xB000, 0xB500, "FCBCOPY's record")]) + r"""
set ::log [open {%s} w]
proc say {s} { puts $::log $s; flush $::log }
set ::polls 0
proc check {} {
  incr ::polls
  if {[cap::word 0xB000] eq 17222 && [cap::byte 0xB005] == 1} {
    after time 1 { say "REC [cap::read 0xB000 0x500]"; say "SCREEN [cap::screen]"; exit }; return }
  if {$::polls > 240} { say "TIMEOUT"; say "REC [cap::read 0xB000 0x500]"; say "SCREEN [cap::screen]"; exit }
  after time 0.5 check }
after time 14 { type "\r"; after time 3 { type "FCBCOPY\r"; after time 1 check } }
""" % log)
    if os.path.exists(log):
        os.unlink(log)
    proc = subprocess.Popen(omsx_preflight.guarded(
        [OMSX] + MACHINES[key] + ["-diska", dsk, "-command", "set renderer none; set sound_driver null",
                                  "-script", script]),
        stdout=subprocess.DEVNULL, stderr=subprocess.PIPE, start_new_session=True)
    deadline = time.time() + 300
    while proc.poll() is None and time.time() < deadline:
        time.sleep(0.5)
    if proc.poll() is None:
        os.killpg(os.getpgid(proc.pid), signal.SIGTERM)
    if not os.path.exists(log):
        return None, "NO LOG: " + proc.stderr.read().decode(errors="replace")[-300:], []
    kv = {}
    for l in open(log).read().splitlines():
        k, _, v = l.partition(" ")
        kv[k] = v
    seg = [s for s in DC.segments(kv.get("REC", "")) if s["kind"] == "D"]
    rec = seg[0]["data"] if seg else None
    return rec, "TIMEOUT" if "TIMEOUT" in kv else "done", screen_text(kv.get("SCREEN", ""))


def main():
    keys = sys.argv[1:] or ["CF"]
    com = assemble()
    for key in keys:
        rec, why, scr = run(key, com)
        print(f"\n===== {key}: {why}")
        if rec is None or rec[:4] != b"FCBC":
            print(f"   no record; {why}")
            for r in scr[-5:]:
                print(f"   |{r}")
            continue
        n = rec[6]
        rows = [rec[0x10 + RLEN * i:0x10 + RLEN * (i + 1)] for i in range(n)]
        half = n // 2
        print(f"   {n} rows")
        prev = {1: None, 2: None}
        for i in range(half):
            p, q = rows[i], rows[half + i]
            fn = FN.get(p[1], f"{p[1]:02X}")
            print(f"   {fn:7s} A: $0005 {p[2]:02X}  $F37D {q[2]:02X}")
            for path, r in ((1, p), (2, q)):
                fcb = r[4:44]
                base = prev[path]
                nm = fcb[1:12].decode("latin-1")
                if p[1] in (0x0F, 0x16, 0x13):             # this step started from a fresh FCB
                    base = fresh(nm if p[1] != 0x13 else "ZZR     TMP")
                elif p[1] in (0x26, 0x27) and base is not None:   # setup 5: record size 1, random record 0
                    base = bytearray(base)
                    base[14:16] = b"\x01\x00"
                    base[33:37] = bytes(4)
                elif p[1] == 0x17 and base is not None:            # setup 3: FREN's new name at +16..+27
                    base = bytearray(base)
                    base[16] = 0
                    base[17:28] = b"ZZR     TMP"
                if base is not None:
                    ch = [k for k in range(40) if fcb[k] != base[k]]
                    print(f"      {'$0005' if path == 1 else '$F37D'} changed +" +
                          ",".join(f"{k}" for k in ch) if ch else f"      {'$0005' if path == 1 else '$F37D'} changed nothing")
                prev[path] = bytearray(fcb)
            diff = [k for k in range(40) if p[4 + k] != q[4 + k]]
            print("      the two paths differ at: " + (", ".join(f"+{k} ({p[4 + k]:02X} / {q[4 + k]:02X})" for k in diff)
                                                      if diff else "nothing"))
    return 0


if __name__ == "__main__":
    sys.exit(main())
