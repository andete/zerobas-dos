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


def stubs(mem_hex, slots, ports=(3, 2, 1, 0)):
    """Tcl stubs: a 64 KB RAM image and the slot each page shows."""
    return "\n".join([
        f"set ::mem [binary format H* {mem_hex}]",
        f"set ::slots {{{' '.join('{' + s + '}' for s in slots)}}}",
        "proc get_selected_slot {p} { return [lindex $::slots $p] }",
        "proc debug {op what a {n 1}} {",
        f"  if {{$what eq {{ioports}}}} {{ return [lindex {{{' '.join(str(p) for p in ports)}}} [expr {{$a - 0xFC}}]] }}",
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


def capture(mem, reads, own=(), slots=("0 0", "0 0", "0 0", "0 0"), variant=None,
            mapper=None, ports=(3, 2, 1, 0)):
    """Run cap::read for each (addr, len) over `mem`; returns the decoded segments per read. `variant` patches the
    library for a control."""
    pre = DC.tcl_prelude(own=own, salt="testsalt", mapper=mapper)
    if variant == "nomapper":    # the DOS 1 rule: the slot alone decides
        pre += "set cap::tpa {}\n"
    if variant == "nomask":
        pre += "proc cap::class {a} { return 0 }\n"
    elif variant == "allmask":
        pre += "proc cap::class {a} { return 1 }\n"
    elif variant == "window":    # hash only the requested masked bytes, not the whole block
        pre += ("proc cap::read {addr len} { cap::_slots; set b {}\n"
                "  for {set a $addr} {$a < $addr + $len} {incr a} { lappend b $a [debug read memory $a] }\n"
                "  return [list [list M $addr $len [list [format %02x:%s [expr {$addr >> 8}] [cap::_fnv $b]]]]] }\n")
    body = "".join(f"puts [cap::read {a} {n}]\n" for a, n in reads)
    out = run_tcl(stubs(bytes(mem).hex(), slots, ports) + pre + body)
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


@check
def kernel_segment_not_read(variant=None):
    """MSX-DOS 2: RAM in every page, but the kernel's segments (14, 13 of 16) are in pages 0 and 2. The published
    page-0 cells and an own range there are not returned nor hashed; page 1, the program's segment, still is. The
    register's unused bits read as ones (F0h | segment)."""
    m = base_mem()
    m[0x0080:0x0088] = MARK
    m[0x8000:0x8008] = MARK
    p0, p1, p2 = capture(m, [(0x0000, 0x4000), (0x4000, 0x10), (0x8000, 0x4000)],
                         own=[(0x0100, 0x0200, "test"), (0x4000, 0x4010, "test"), (0x8000, 0x8010, "test")],
                         mapper=((3, 2, 1), 16), ports=(0xFE, 0xF2, 0xFD, 0xF0), variant=variant)
    return all(s["kind"] == "N" for s in p0 + p2) and data_bytes(p1) == bytes(m[0x4000:0x4010])


@check
def own_segments_read(variant=None):
    """MSX-DOS 2 with the program's own segments in place: its ranges and the published cells are returned."""
    m = base_mem()
    segs = capture(m, [(0x0080, 8), (0x8000, 0x10)], own=[(0x8000, 0x8010, "test")], mapper=((3, 2, 1), 16),
                   ports=(0xF3, 0xF2, 0xF1, 0xF0), variant=variant)
    return [data_bytes(s) for s in segs] == [bytes(m[0x80:0x88]), bytes(m[0x8000:0x8010])]


def pair_run(variant=None):
    """Two stub machines m1 / m2 with different bytes; returns (diff output, m2 after transplant, transplant error)."""
    r = random.Random(7)
    m1 = bytearray(r.randrange(256) for _ in range(0x10000))
    m2 = bytearray(m1)
    for a in (0xF200, 0xF201, 0xF2F0, 0xFDA0, 0xC123):      # $FDA0 is in the hook area: CODE
        m2[a] ^= 0x5A
    m1[0xF2F0:0xF2F8] = MARK
    pre = DC.tcl_prelude(salt="t")
    if variant == "leaky":     # a diff that returns values: the check below must catch it
        pre += "proc cap::diff {ma mb ranges} { return [${ma}::debug read_block memory 0xF2F0 8] }\n"
    if variant == "nocode":    # a transplant that does not refuse code ranges
        pre += "proc cap::_pair_ok {a} { return 1 }\n"
    if variant == "code_on":   # the ruled option: code areas allowed
        pre += "set cap::pair_code 1\n"
    body = "\n".join([
        f"namespace eval m1 {{}}; namespace eval m2 {{}}",
        f"set ::mem1 [binary format H* {m1.hex()}]; set ::mem2 [binary format H* {m2.hex()}]",
        "proc mread {v a} { binary scan [string index [set $v] $a] cu x; return $x }",
        "proc m1::debug {op what a {n 1}} { if {$op eq {read}} { return [mread ::mem1 $a] }; "
        "  if {$op eq {read_block}} { return [string range $::mem1 $a [expr {$a+$n-1}]] } }",
        "proc m2::debug {op what a {n 1}} { if {$op eq {read}} { return [mread ::mem2 $a] }; "
        "  if {$op eq {read_block}} { return [string range $::mem2 $a [expr {$a+$n-1}]] }; "
        "  if {$op eq {write}} { set ::mem2 [string replace $::mem2 $a $a [binary format c $n]] } }",
        "puts [cap::diff m1 m2 {{0xC000 0xFFFF}}]",
        "puts [catch {cap::transplant m1 m2 {0xF200 0xF201 0xF2F0 0xF2F1 0xFDA0}} e]",
        "binary scan [string range $::mem2 0xF2F0 0xF2F7] H* h; puts $h",
        "binary scan [string index $::mem2 0xFDA0] cu h2; puts $h2", ""])
    out = run_tcl(stubs(bytes(0x10000).hex(), ("0 0",) * 4) + pre + body).splitlines()
    return out, m1, m2


def pair_checks():
    """cap::diff returns addresses only and skips code; cap::transplant copies and refuses code; each with a control."""
    res = []
    out, m1, m2 = pair_run()
    addrs = [int(x) for x in out[0].split()]
    ok_diff = set(addrs) == {0xF200, 0xF201, 0xF2F0, 0xF2F1, 0xF2F2, 0xF2F3, 0xF2F4, 0xF2F5, 0xF2F6, 0xF2F7, 0xC123} \
        - {a for a in range(0xF2F0, 0xF2F8) if m1[a] == m2[a]} and MARK.hex() not in out[0]
    ctl_out, _, _ = pair_run("leaky")
    ctl_diff = MARK.hex() not in ctl_out[0].encode().hex() and MARK not in ctl_out[0].encode("latin-1")
    res.append(("pair: diff gives addresses only, no code range", ok_diff and not ctl_diff))
    refused = out[1] == "1"
    ctl_out, _, _ = pair_run("nocode")
    res.append(("pair: transplant refuses a code range", refused and ctl_out[1] == "0"))
    on_out, on_m1, _ = pair_run("code_on")
    res.append(("pair: with cap::pair_code a code byte is diffed and copied",
                str(0xFDA0) in on_out[0].split() and on_out[1] == "0" and int(on_out[3]) == on_m1[0xFDA0]))
    return res


def changed_run(variant=None, slots=("3 0",) * 4):
    """One stub machine: snapshot $0000-$FFFF, then bytes change at $0040 (page 0), $5000 (page 1), $D800-$D807 (a MARK
    in masked RAM), $F3B0 (readable), $FDA0 (CODE) and $FFFF; returns cap::changed's output."""
    m = base_mem(3)
    pre = DC.tcl_prelude(salt="t")
    if variant == "leaky":      # a cap::changed that also hands out the new bytes: the check must catch it
        pre += ("rename cap::changed cap::_changed0\n"
                "proc cap::changed {n} { set r [cap::_changed0 $n]; binary scan [debug read_block memory 0xD800 8] H* h;"
                " return [list $r $h] }\n")
    if variant == "noslot":     # a cap::changed that ignores which pages show RAM
        pre += "proc cap::_slots {} { variable ramp {1 1 1 1} }\nproc cap::_ram {p} { return 1 }\n"
    body = "\n".join([
        "proc poke {a v} { set ::mem [string replace $::mem $a $a [binary format c $v]] }",
        "cap::snap all 0 0x10000",
        "poke 0x0040 [expr {([debug read memory 0x0040] + 1) & 255}]",
        "poke 0x5000 [expr {([debug read memory 0x5000] + 1) & 255}]",
        *[f"poke {0xD800 + i} {MARK[i]}" for i in range(8)],
        "poke 0xF3B0 [expr {([debug read memory 0xF3B0] + 1) & 255}]",
        "poke 0xFDA0 [expr {([debug read memory 0xFDA0] + 1) & 255}]",
        "poke 0xFFFF [expr {([debug read memory 0xFFFF] + 1) & 255}]",
        "puts [cap::changed all]", ""])
    return run_tcl(stubs(bytes(m).hex(), slots) + pre + body).strip(), m


def changed_checks():
    """cap::changed: address ranges only, RAM pages only, never $FFFF; each with a control."""
    res = []
    out, m = changed_run()
    want = [(0x0040, 0x0041), (0x5000, 0x5001)] + \
        [(a, a + 1) for a in range(0xD800, 0xD808)] + [(0xF3B0, 0xF3B1), (0xFDA0, 0xFDA1)]

    def ranges(txt):
        got = []
        for tok in txt.replace("{", " ").replace("}", " ").split():
            got.append(int(tok))
        return [(got[i], got[i + 1]) for i in range(0, len(got), 2)]

    def covered(rs):
        return {a for s, e in rs for a in range(s, e)}
    want_set = {a for s, e in want for a in range(s, e) if not (0xD800 <= a < 0xD808 and m[a] == MARK[a - 0xD800])}
    ok = covered(ranges(out)) == want_set and MARK.hex() not in out
    ctl, _ = changed_run("leaky")
    res.append(("changed: addresses only, every RAM change, never $FFFF", ok and MARK.hex() in ctl))
    out_rom, _ = changed_run(slots=("3 0", "0 0", "3 0", "3 0"))      # page 1 shows a ROM
    ok_rom = 0x5000 not in covered(ranges(out_rom)) and 0x0040 in covered(ranges(out_rom))
    ctl_rom, _ = changed_run("noslot", slots=("3 0", "0 0", "3 0", "3 0"))
    res.append(("changed: a page showing a ROM is never reported", ok_rom and 0x5000 in covered(ranges(ctl_rom))))
    return res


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
    dst = bytearray(img)
    dst2 = bytearray(737280)
    dst2[0:3] = b"\xEB\xFE\x90"
    struct.pack_into("<HBHBHHBHHH", dst2, 11, 512, 2, 1, 2, 112, 1440, 0xF9, 3, 9, 2)
    for f in range(2):
        dst2[512 + f * 3 * 512:512 + f * 3 * 512 + 3] = b"\xF9\xFF\xFF"
    got = DC.copy_file(img, dst2, "MSXDOS.SYS")
    copied = DC.disk_contents(bytes(dst2))
    rows2 = {e["name"]: e for e in copied["entries"]}
    def hides(result):
        return set(result) == {"name", "size", "sha256"} and MARK not in repr(result).encode()
    leaky = dict(got, bytes=MARK * 40)               # control: a copy that also handed the bytes back
    ok.append(("copy_file: copied, only size and hash returned (a leaky copy fails the check)", "MSXDOS.SYS" in rows2
               and rows2["MSXDOS.SYS"]["sha256"] == rows["MSXDOS.SYS"]["sha256"] and hides(got) and not hides(leaky)
               and MARK not in repr(copied).encode()))
    img2 = bytearray(img)
    img2[0x10] ^= 1
    d = DC.image_diff(img, img2)
    ok.append(("image_diff counts, no bytes", d["boot"] == 1 and all(isinstance(v, (int, list)) for v in d.values())))
    return ok


# the rival each check must reject: "nomask" (every byte readable) unless named here
CONTROL = {"block_rule_no_window": "window", "own_range_returned": "allmask", "kernel_segment_not_read": "nomapper",
           "own_segments_read": "allmask"}


def main():
    bad = 0
    for fn in CHECKS:
        got = fn()
        ctl = fn(variant=CONTROL.get(fn.__name__, "nomask"))
        ok = got and not ctl
        bad += not ok
        print(f"{'PASS' if ok else 'FAIL'}  {fn.__name__:34s} check={'ok' if got else 'FALSE'}  "
              f"control={'FALSE (as it must)' if not ctl else 'ok -- the check cannot fail'}")
    for name, ok in pair_checks() + changed_checks() + disk_checks():
        bad += not ok
        print(f"{'PASS' if ok else 'FAIL'}  disk: {name}")
    print(f"\n{'ALL PASS' if not bad else f'{bad} FAILED'}")
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
