#!/usr/bin/env python3
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
"""test_capture -- the masking of probes/lib/capture.tcl and dos_capture.py, proven without an emulator (D-P0MASK).

capture.tcl runs under a plain tclsh against a fake 64 KB memory: `debug read memory` / `read_block` and
`get_selected_slot` are stubbed. Every check has a CONTROL: the same check run against a capture.tcl whose masking is
switched off (or whose block rule is replaced by a request-window rule) must FAIL, so a green check is not a check
that cannot fail.

    python3 -u tools/test_capture.py      # exit 0 all checks and controls as expected
"""
import os
import random
import shutil
import struct
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, "probes", "lib"))
import probe_tmp  # noqa: E402
import dos_capture as DC  # noqa: E402

TCLSH = shutil.which("tclsh") or "tclsh"
MARK = bytes.fromhex("D1E2C3B4A5968778")      # a marker no plausible table holds, planted in masked RAM


def stubs(mem_hex, slots):
    """Tcl stubs: a 64 KB RAM image and the slot each page shows."""
    return "\n".join([
        f"set ::mem [binary format H* {mem_hex}]",
        f"set ::slots {{{' '.join('{' + s + '}' for s in slots)}}}",
        "proc get_selected_slot {p} { return [lindex $::slots $p] }",
        "proc debug {op what a {n 1}} {",
        "  if {$what eq {VRAM}} { return [string repeat \\x20 $n] }",
        "  if {$op eq {read}} { binary scan [string index $::mem $a] cu v; return $v }",
        "  return [string range $::mem $a [expr {$a + $n - 1}]] }",
        "",
    ])


def run_tcl(script):
    path = probe_tmp.tmp("test_capture.tcl")
    open(path, "w").write(script)
    p = subprocess.run([TCLSH, path], capture_output=True, text=True, timeout=120)
    if p.returncode:
        raise SystemExit(f"tclsh failed:\n{p.stderr}")
    return p.stdout


def capture(mem, reads, own=(), slots=("0 0", "0 0", "0 0", "0 0"), variant=None):
    """Run cap::read for each (addr, len) over `mem`; returns the decoded segments per read. `variant` patches the
    library for a control."""
    pre = DC.tcl_prelude(own=own, salt="testsalt")
    if variant == "nomask":
        pre += "proc cap::class {a} { return 0 }\n"
    elif variant == "allmask":
        pre += "proc cap::class {a} { return 1 }\n"
    elif variant == "window":    # hash only the requested masked bytes, not the whole block
        pre += ("proc cap::read {addr len} { cap::_slots; set b {}\n"
                "  for {set a $addr} {$a < $addr + $len} {incr a} { lappend b $a [debug read memory $a] }\n"
                "  return [list [list M $addr $len [list [format %02x:%s [expr {$addr >> 8}] [cap::_fnv $b]]]]] }\n")
    body = "".join(f"puts [cap::read {a} {n}]\n" for a, n in reads)
    out = run_tcl(stubs(bytes(mem).hex(), slots) + pre + body)
    return [DC.segments(line) for line in out.splitlines()]


def data_bytes(segs):
    return b"".join(s["data"] for s in segs if s["kind"] == "D")


def base_mem(seed=1):
    r = random.Random(seed)
    return bytearray(r.randrange(256) for _ in range(0x10000))


CHECKS = []


def check(fn):
    CHECKS.append(fn)
    return fn


@check
def marker_in_kernel_never_returned(variant=None):
    """A marker planted at $D800 (where MSXDOS.SYS sits) and at $0200 (the TPA, where COMMAND.COM sits) is absent
    from a capture of all 64 KB."""
    m = base_mem()
    m[0xD800:0xD808] = MARK
    m[0x0200:0x0208] = MARK
    segs = capture(m, [(0, 0x10000)], variant=variant)[0]
    return MARK not in data_bytes(segs)


@check
def published_cells_returned_exactly(variant=None):
    """$0006-$0007, the FCBs and the DMA, and the work area from $F3AE, come back byte for byte -- and nothing
    else does (a masked byte returned would show up as extra data)."""
    m = base_mem()
    segs = capture(m, [(0, 0x10000)], variant=variant)[0]
    want = b"".join(bytes(m[s:e]) for s, e, *_ in DC.READABLE)
    return data_bytes(segs) == want


@check
def code_masked_inside_own_range(variant=None):
    """A probe that declares the hook area its own still gets no hook byte."""
    m = base_mem()
    m[0xFDA0:0xFDA8] = MARK
    segs = capture(m, [(0xFD9A, 0x100)], own=[(0xFD00, 0xFF00, "test: a careless declaration")], variant=variant)[0]
    return MARK not in data_bytes(segs)


@check
def own_range_returned(variant=None):
    """A range the probe declares its own (its .COM at $0100) comes back byte for byte."""
    m = base_mem()
    segs = capture(m, [(0x0100, 0x40)], own=[(0x0100, 0x0140, "test: the probe's program")], variant=variant)[0]
    return data_bytes(segs) == bytes(m[0x0100:0x0140])


@check
def masked_change_changes_hash(variant=None):
    """Changing one masked byte changes its block's hash; the readable bytes stay the same."""
    m1 = base_mem()
    m2 = bytearray(m1)
    m2[0xD812] ^= 0xFF
    a = capture(m1, [(0xD800, 0x100)], variant=variant)[0]
    b = capture(m2, [(0xD800, 0x100)], variant=variant)[0]
    ha = [s["blocks"] for s in a if s["kind"] == "M"]
    hb = [s["blocks"] for s in b if s["kind"] == "M"]
    return bool(ha) and ha != hb


@check
def block_rule_no_window(variant=None):
    """A 1-byte request inside a masked block gets the same hash as the whole block: the window cannot single a byte
    out."""
    m = base_mem()
    one, whole = capture(m, [(0xD812, 1), (0xD800, 0x100)], variant=variant)
    h1 = [s["blocks"] for s in one if s["kind"] == "M"]
    hw = [s["blocks"] for s in whole if s["kind"] == "M"]
    return bool(h1) and h1 == hw


@check
def small_block_gets_no_hash(variant=None):
    """With probe-owned ranges around them, block $00 keeps only 4 masked bytes ($0002-$0005): fewer than 16
    masked bytes give no hash."""
    m = base_mem()
    own = [(0x0008, 0x005C, "test"), (0x0000, 0x0002, "test")]   # masked left: $0002-$0005 = 4 bytes
    segs = capture(m, [(0x0002, 4)], own=own, variant=variant)[0]
    return [s["blocks"] for s in segs if s["kind"] == "M"] == [{0: None}]


@check
def rom_page_not_read(variant=None):
    """With a ROM in page 0 (slot 0 there, RAM in slot 3), page-0 cells -- published or own -- are not returned,
    and the marker there is neither returned nor hashed."""
    m = base_mem()
    m[0x0080:0x0088] = MARK
    segs = capture(m, [(0x0000, 0x4000)], own=[(0x0100, 0x0200, "test")], slots=("0 0", "3 0", "3 0", "3 0"),
                   variant=variant)[0]
    return MARK not in data_bytes(segs) and all(s["kind"] == "N" for s in segs)


def disk_checks():
    """dos_capture.disk_contents on a synthetic FAT12 image: MSXDOS.SYS's bytes are never returned even when
    named own; an own file's bytes are; image_diff counts without bytes."""
    sys.path.insert(0, os.path.join(ROOT, "probes", "dos"))
    from disk_probe_bdos import fat12_add
    img = bytearray(737280)
    img[0:3] = b"\xEB\xFE\x90"
    struct.pack_into("<HBHBHHBHHH", img, 11, 512, 2, 1, 2, 112, 1440, 0xF9, 3, 9, 2)
    for f in range(2):
        img[512 + f * 3 * 512:512 + f * 3 * 512 + 3] = b"\xF9\xFF\xFF"
    fat12_add(img, "MSXDOS", "SYS", MARK * 40)
    fat12_add(img, "HELLO", "TXT", b"HELLO\r\n\x1a")
    dc = DC.disk_contents(img, own_files=("HELLO.TXT", "MSXDOS.SYS"))
    rows = {e["name"]: e for e in dc["entries"]}
    ok = []
    ok.append(("MSXDOS.SYS bytes withheld", "bytes" not in rows["MSXDOS.SYS"] and MARK not in repr(dc).encode()))
    ok.append(("own file bytes returned", rows["HELLO.TXT"].get("bytes") == b"HELLO\r\n\x1a"))
    img2 = bytearray(img)
    img2[0x10] ^= 1
    d = DC.image_diff(img, img2)
    ok.append(("image_diff counts, no bytes", d["boot"] == 1 and all(isinstance(v, (int, list)) for v in d.values())))
    return ok


# the rival each check must reject: "nomask" (every byte readable) unless named here
CONTROL = {"block_rule_no_window": "window", "own_range_returned": "allmask"}


def main():
    bad = 0
    for fn in CHECKS:
        got = fn()
        ctl = fn(variant=CONTROL.get(fn.__name__, "nomask"))
        ok = got and not ctl
        bad += not ok
        print(f"{'PASS' if ok else 'FAIL'}  {fn.__name__:34s} check={'ok' if got else 'FALSE'}  "
              f"control={'FALSE (as it must)' if not ctl else 'ok -- the check cannot fail'}")
    for name, ok in disk_checks():
        bad += not ok
        print(f"{'PASS' if ok else 'FAIL'}  disk: {name}")
    print(f"\n{'ALL PASS' if not bad else f'{bad} FAILED'}")
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
