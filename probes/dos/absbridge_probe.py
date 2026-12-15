#!/usr/bin/env python3
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
"""absbridge_probe -- D-ABSBRIDGE: where Microsoft's MSX-DOS bridges a page-0 sector buffer.

From our published-services DOS environment the NMS 8250's (and NMS 1200's) $F37D fails on absolute sectors with
the buffer in page 0; under Microsoft's MSX-DOS the same works (docs/phase0-f37d.md rules 6, 7). This boots a copy of
the oracle disk under Microsoft's MSXDOS.SYS / COMMAND.COM once per variant of probes/dos/absbridge.asm:
  V1 $0005 + Microsoft's page 0 (control)   V2 $F37D + Microsoft's page 0
  V3 $F37D + our page-0 services            V4 $0005 + our page-0 services
and reads back the records ($C700-$C72F, the probe's own) through capture.tcl.

    python3 -u probes/dos/absbridge_probe.py [CF M2 HB] [--variants 1,2,3,4]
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

VARIANTS = {1: (0x0005, 0, "$0005, Microsoft's page 0"), 2: (0xF37D, 0, "$F37D, Microsoft's page 0"),
            3: (0xF37D, 1, "$F37D, our page-0 services"), 4: (0x0005, 1, "$0005, our page-0 services"),
            5: (0xF37D, 1, "our stand-in MSXDOS.SYS: no Microsoft code after the boot sector; $F37D, our services"),
            6: (0xF37D, 1, "as V3, paused before the first sector call (transplant source)"),
            7: (0xF37D, 1, "as V5, paused before the first sector call (transplant target)"),
            8: (0xF37D, 1, "as V5, after calling $4030 and $50A9 as Microsoft's MSXDOS.SYS does"),
            9: (0xF37D, 1, "as V5, with our own routine at $003B (the page-0 slot helper the disk ROM's RAM code calls)"),
            10: (0xF37D, 1, "as V5, with traps also at $003B and $004B (does the ROM reach them under our page 0?)"),
            11: (0xF37D, 1, "as V5, our slot routines keeping SLTTBL in step (rule 18's lead, 2026-12-15)"),
            12: (0x0005, 1, "as V4, our slot routines keeping SLTTBL in step")}
STAT = {0: "read+write returned", 1: "write skipped (read not a FAT)", 2: "READ HUNG", 3: "WRITE HUNG", 4: "TRAP"}


MARK = b"ZBDSBLOB"


def standin(blob):
    """Our stand-in MSXDOS.SYS: a 512-byte NOP sled (the load and entry address are not measured yet: D-P0SURFACE),
    then a stub with relative jumps only that searches memory from $0100 for MARK, copies what follows it to $C800 and
    jumps there. Its compare bytes sit inside CP instructions, so it cannot find itself."""
    d = probe_tmp.tmp("absbridge_standin")
    os.makedirs(d, exist_ok=True)
    checks = "".join(f"        ld a,(hl)\n        cp {c}\n        jr nz,no\n        inc hl\n" for c in MARK)
    open(os.path.join(d, "stub.asm"), "w").write(
        "        org 0\n        di\n        ld sp,0C700h\n        ld hl,0100h\n"
        f"scan:   push hl\n{checks}        pop de\n        ld de,0C800h\n        ld bc,{len(blob)}\n        ldir\n"
        "        jp 0C800h\nno:     pop hl\n        inc hl\n        jr scan\n        end\n")
    p = subprocess.run([PASMO, "stub.asm", "stub.bin"], cwd=d, capture_output=True, text=True, timeout=60)
    if p.returncode:
        raise SystemExit(f"pasmo failed:\n{p.stderr}")
    return bytes(512) + open(os.path.join(d, "stub.bin"), "rb").read() + MARK + blob


def replace_file(img, name, data):
    """Overwrite a file's bytes in place on an image COPY, in its own clusters (data must fit), and set its size."""
    p = DC.bpb(img)
    clus = p["sectors_per_cluster"] * p["bytes_per_sector"]
    for i in range(p["root_entries"]):
        off = p["root_off"] + 32 * i
        e = img[off:off + 32]
        if e[0] in (0, 0xE5):
            continue
        n = e[0:8].decode("latin-1").rstrip() + "." + e[8:11].decode("latin-1").rstrip()
        if n == name:
            chain = DC._chain(bytes(img), p, struct.unpack_from("<H", e, 26)[0])
            if len(data) > len(chain) * clus:
                raise SystemExit(f"{name}: {len(data)} bytes do not fit its {len(chain)} cluster(s)")
            pad = data + bytes(len(chain) * clus - len(data))
            for k, c in enumerate(chain):
                o = p["data_off"] + (c - 2) * clus
                img[o:o + clus] = pad[k * clus:(k + 1) * clus]
            struct.pack_into("<I", img, off + 28, len(data))
            return
    raise SystemExit(f"{name} not on the image")


def build(variant):
    d = probe_tmp.tmp(f"absbridge_v{variant}")
    os.makedirs(d, exist_ok=True)
    for f in ("absbridge.asm", "p0svc.inc"):
        shutil.copy(os.path.join(HERE, f), d)
    entry, install, _ = VARIANTS[variant]
    open(os.path.join(d, "absbridge_v.inc"), "w").write(
        f"VARIANT equ {variant}\nENTRY equ 0{entry:04X}h\nINSTALL equ {install}\nTRAPS equ {int(variant in (5, 7, 8, 9, 10, 11))}\n"
        f"PAUSE equ {int(variant in (6, 7))}\nPRECALL equ {int(variant == 8)}\nP3B equ {int(variant == 9)}\nP0X equ {int(variant == 10)}\nSLTSYNC equ {int(variant in (11, 12))}\n")
    blob, sym = os.path.join(d, "blob.bin"), os.path.join(d, "blob.sym")
    p = subprocess.run([PASMO, "absbridge.asm", blob, sym], cwd=d, capture_output=True, text=True, timeout=60)
    if p.returncode:
        raise SystemExit(f"pasmo failed:\n{p.stderr}")
    syms = {l.split()[0]: int(l.split()[2].rstrip("H"), 16) for l in open(sym) if " EQU " in l.replace("\t", " ")}
    b = open(blob, "rb").read()
    open(os.path.join(d, "loader.asm"), "w").write(
        f"        org 0100h\n        ld hl,blob\n        ld de,0C800h\n        ld bc,{len(b)}\n        ldir\n"
        "        jp 0C800h\nblob:\n        end\n")
    p = subprocess.run([PASMO, "loader.asm", "loader.bin"], cwd=d, capture_output=True, text=True, timeout=60)
    if p.returncode:
        raise SystemExit(f"pasmo failed:\n{p.stderr}")
    if variant in (5, 7, 8, 9, 10, 11):
        return standin(b), syms
    return open(os.path.join(d, "loader.bin"), "rb").read() + b, syms


def run(key, variant):
    com, syms = build(variant)
    out = probe_tmp.tmp(f"absbridge_{key}_{variant}.txt")
    dsk = probe_tmp.tmp(f"absbridge_{key}_{variant}.dsk")
    img = bytearray(open(DOS, "rb").read())          # a copy: the original is never attached
    if variant in (5, 7, 8, 9, 10, 11):
        replace_file(img, "MSXDOS.SYS", com)        # on the copy: Microsoft's MSXDOS.SYS never runs
    else:
        fat12_add(img, "ABSBRIDG", "COM", com)
        fat12_add(img, "AUTOEXEC", "BAT", b"ABSBRIDG\r\n\x1a")
    open(dsk, "wb").write(img)
    script = probe_tmp.tmp(f"absbridge_{key}_{variant}.tcl")
    open(script, "w").write("\n".join([
        "set throttle off",
        DC.tcl_prelude(own=[(0xC700, 0xC730, "absbridge's records")]),
        "set ::last -1; set ::same 0; set ::polls 0",
        "proc dump {why} {",
        f"  set f [open {{{out}}} a]",
        "  puts $f \"WHY $why\"",
        "  puts $f \"REC [cap::read 0xC700 0x30]\"",
        "  puts $f \"SCREEN [cap::screen]\"",
        "  close $f; exit }",
        "proc poll {} {",
        "  incr ::polls",
        "  set prog [cap::byte 0xC704]; set done [cap::byte 0xC705]",
        "  if {$done == 1} { dump done; return }",
        "  if {$prog eq $::last} { incr ::same } else { set ::same 0; set ::last $prog }",
        "  set armed [expr {[cap::word 0xC700] eq 16961}]",
        "  if {$armed && $prog > 0 && $::same >= 20} {",
        f"    set f [open {{{out}}} a]; puts $f \"HANGSCREEN $prog [cap::screen]\"; close $f",
        f"    reg pc {syms['hang_res']}; set ::same 0 }}",
        "  if {$::polls > 600} { dump timeout; return }",
        "  after time 0.5 poll }",
        "after time 3 poll", ""]))
    if os.path.exists(out):
        os.unlink(out)
    proc = subprocess.Popen(omsx_preflight.guarded(
        [OMSX] + MACHINES[key] + ["-diska", dsk, "-command", "set renderer none; set sound_driver null",
                                  "-script", script]),
        stdout=subprocess.DEVNULL, stderr=subprocess.PIPE, start_new_session=True)
    deadline = time.time() + 300
    while proc.poll() is None and time.time() < deadline:
        time.sleep(0.5)
    if proc.poll() is None:
        os.killpg(os.getpgid(proc.pid), signal.SIGTERM)
    if not os.path.exists(out):
        return None, proc.stderr.read().decode(errors="replace")[-400:], []
    lines = open(out).read().splitlines()
    kv = {l.split(" ", 1)[0]: l.split(" ", 1)[1] for l in lines if not l.startswith("HANGSCREEN")}
    hangs = [(l.split(" ", 2)[1], screen_text(l.split(" ", 2)[2])) for l in lines if l.startswith("HANGSCREEN")]
    seg = [s for s in DC.segments(kv["REC"]) if s["kind"] == "D"]
    rec = seg[0]["data"] if seg and len(seg[0]["data"]) == 0x30 else None
    return rec, kv.get("WHY"), hangs + [("end", screen_text(kv["SCREEN"]))]


def main():
    args = sys.argv[1:]
    variants = [1, 2, 3, 4]
    if "--variants" in args:
        i = args.index("--variants")
        variants = [int(v) for v in args[i + 1].split(",")]
        del args[i:i + 2]
    keys = args or ["CF", "M2", "HB"]
    for k in keys:
        for v in variants:
            rec, why, screens = run(k, v)
            print(f"\n{k} V{v} ({VARIANTS[v][2]}): end={why}")
            if rec is None or rec[:4] != b"ABBR":
                print("   NO READING")
            else:
                print(f"   TPA top ($0006) = ${struct.unpack_from('<H', rec, 10)[0]:04X}")
                for i in range(2):
                    r = rec[16 + 16 * i:16 + 16 * i + 16]
                    buf = struct.unpack_from("<H", r, 0)[0]
                    at = struct.unpack_from('<H', r, 14)[0]
                    extra = (f" at ${at:04X}" + (f" (C={r[7]:02X})" if at == 5 else "")) if r[6] == 4 else ""
                    print(f"   buffer ${buf:04X} (page {buf >> 14}): {STAT.get(r[6], r[6])}{extra}; RDABS A={r[2]:02X}"
                          f" first={r[8:12].hex()} sum={struct.unpack_from('<H', r, 12)[0]:04X}; WRABS A={r[4]:02X}")
            for tag, scr in screens:
                if tag != "end" or not rec:
                    print(f"   screen ({'at a hang, row counter ' + tag if tag != 'end' else 'at the end'}):")
                    for line in scr[-6:]:
                        print(f"   |{line}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
