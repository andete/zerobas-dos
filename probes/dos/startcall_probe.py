#!/usr/bin/env python3
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
"""startcall_probe -- completeness map S4: what the unpublished disk-ROM entries Microsoft's MSXDOS.SYS calls at its
start do, called one at a time by our stand-in MSXDOS.SYS (probes/dos/startcall.asm) with Microsoft's registers.

Per call: whether it returns, the registers and slots after, and the RAM ADDRESSES it changed (capture.tcl
cap::snap / cap::changed, ruling 2026-12-03: addresses only); for changed addresses that are published cells or our
own (the record, our FCB), cap::read gives the values, masked RAM only block hashes as always.

    python3 -u probes/dos/startcall_probe.py CF [HB M2]
"""
import os
import shutil
import hashlib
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
from absbuf_probe import MACHINES, DOS, OMSX, PASMO, screen_text  # noqa: E402
from absbridge_probe import standin, replace_file  # noqa: E402
from session_probe import TWO_DRIVES, empty_disk  # noqa: E402

STEPS = ["$4030 BC=$0980 HL=$F1C9 (Microsoft's)", "$50A9 HL=$D606 DE=$DC80 (Microsoft's)",
         "$4462 FOPEN HL=$CE3C DE=$DC5B (our FCB, COMMAND.COM) IX=$F1AA", "$5604 HL=$DC5C DE=$F2B9 (Microsoft's)",
         "$F36B", "$F368", "$F36B", "$F368",
         "$4030 BC=$0100 HL=$F1C9", "$4030 BC=$0980 HL=$E000", "$4030 BC=$1234 HL=$E000",
         "$50A9 HL=$E000 DE=$E800",
         "$5604 HL=ABCDEFGHTXT DE=ABCDEFGHTXT", "$5604 HL=ABCDEFGHTXT DE=ABCDEFGHTXU",
         "$5604 HL=ABCDEFGHTXU DE=ABCDEFGHTXT", "$5604 HL=A???????TXT DE=ABCDEFGHTXT",
         "$5604 HL=ABCDEFGHTXT DE=A???????TXT", "$5604 HL=abcdefghtxt DE=fresh buffer + sentinel",
         "$402D HL=$0100 (JP to our code there)", "$402D HL = our code",
         "$F37D ALLOC (1Bh)", "$F37D SETDTA (1Ah)", "$F37D SFIRST (11h) ???????????", "$F37D SNEXT (12h)",
         "$F37D FOPEN (0Fh) SIMPLE.BAS", "$F37D RDSEQ (14h)", "$F37D FMAKE (16h) ZZNEW.TMP", "$F37D WRSEQ (15h)",
         "$F37D FCLOSE (10h)", "$F37D ALLOC (1Bh) drive B", "$F37D ALLOC (1Bh) drive A"]
FOOT = [3] + list(range(21, 32))
KEYSTEPS = (30, 31)                        # a one-drive machine asks for B's / A's disk: the harness types a key           # the steps whose RAM writes make the disk ROM's footprint
OURS = [(0x0000, 0x0040, "our page-0 services"), (0x0100, 0x0103, "our JP at $0100"), (0x0300, 0x0340, "our SSW"),
        (0xC200, 0xC480, "our record"), (0xC480, 0xC700, "our stacks"), (0xC800, 0xCE3C, "our code and data"),
        (0xDC5B, 0xDC80, "our FCB"), (0xD000, 0xD085, "our FCBs"), (0xD400, 0xD480, "our DTA")]
STAT = {0: "returned", 2: "DID NOT RETURN in 10 s", 3: "jumped to our HL", 4: "trap (a page-0 service refused)",
        0xFF: "not run"}
RLEN = 20


def build():
    d = probe_tmp.tmp("startcall")
    os.makedirs(d, exist_ok=True)
    for f in ("startcall.asm", "p0svc.inc"):
        shutil.copy(os.path.join(HERE, f), d)
    blob, sym = os.path.join(d, "blob.bin"), os.path.join(d, "blob.sym")
    p = subprocess.run([PASMO, "startcall.asm", blob, sym], cwd=d, capture_output=True, text=True, timeout=60)
    if p.returncode:
        raise SystemExit(f"pasmo failed:\n{p.stderr}")
    syms = {l.split()[0]: int(l.split()[2].rstrip("H"), 16) for l in open(sym) if " EQU " in l.replace("\t", " ")}
    b = open(blob, "rb").read()
    if 0xC800 + len(b) > 0xCE3C:
        raise SystemExit(f"blob ends at {0xC800 + len(b):#x}: past $CE3C, FOPEN's HL")
    return standin(b), syms, len(b)


def run(key, sysfile, syms):
    out = probe_tmp.tmp(f"startcall_{key}.txt")
    dsk = probe_tmp.tmp(f"startcall_{key}.dsk")
    img = bytearray(open(DOS, "rb").read())          # a copy: the original is never attached
    replace_file(img, "MSXDOS.SYS", sysfile)        # on the copy: Microsoft's MSXDOS.SYS never runs
    open(dsk, "wb").write(img)
    diskb = []
    if key in TWO_DRIVES:                           # a second drive gets a disk of its own: ALLOC on B reads it
        dskb = probe_tmp.tmp(f"startcall_{key}_b.dsk")
        open(dskb, "wb").write(empty_disk())
        diskb = ["-diskb", dskb]
    script = probe_tmp.tmp(f"startcall_{key}.tcl")
    ours = "[cap::word 0xC200] == 21587"           # "ST": our record is there
    open(script, "w").write("\n".join([
        "set throttle off",
        DC.tcl_prelude(own=[(0xC200, 0xC480, "startcall's record"), (0xC800, 0xCE3C, "startcall's code and names"),
                            (0xDC5B, 0xDC80, "startcall's FCB"), (0xD000, 0xD085, "startcall's FCBs"),
                            (0xD400, 0xD480, "startcall's DTA"),
                            # ruling 2026-12-03 ("yes"): read at the end, summarised below unless sparse
                            (0xDD00, 0xDF98, "ruling 2026-12-03: below drive B's FAT buffer"),
                            (0xF356, 0xF35E, "ruling 2026-12-03: $50A9's HL")]),
        f"proc say {{s}} {{ set f [open {{{out}}} a]; puts $f $s; close $f }}",
        "proc pre {} { cap::snap s 0 0x10000 }",
        "proc post {} {",
        "  set st [cap::byte 0xC204]",
        "  set ch [cap::changed s]",
        "  say \"CHANGED $st $ch\"",
        "  foreach r $ch { lassign $r a e; if {$e - $a <= 64} { say \"READ $st [cap::read $a [expr {$e - $a}]]\" } } }",
        # the ROM's calls into OUR page-0 services (call targets on an external interface; our own code's addresses)
        "set ::kind {}",
        f"debug set_bp {syms['callf']} {{{ours}}} {{set ::kind CALLF}}",
        f"debug set_bp {syms['cslt']} {{{ours}}} {{set ::kind CALSLT}}",
        f"debug set_bp {syms['intfw']} {{{ours}}} {{say \"SVC [cap::byte 0xC204] INT\"}}",
        f"debug set_bp {syms['cf_core']} {{{ours}}} {{say \"SVC [cap::byte 0xC204] $::kind "
        f"[format %02X [cap::byte {syms['cf_slot']}]] [format %04X [cap::word {syms['cf_jp'] + 1}]]\"}}",
        f"debug set_bp {syms['enslt']} {{{ours}}} {{say \"SVC [cap::byte 0xC204] ENASLT [format %02X [reg a]] "
        f"page[expr {{[reg h] >> 6}}]\"}}",
        f"debug set_bp {syms['pre']} {{{ours}}} pre",
        f"debug set_bp {syms['post']} {{{ours}}} post",
        "set ::last -1; set ::same 0; set ::polls 0",
        "proc dump {why} { say \"WHY $why\"; say \"REC [cap::read 0xC200 0x280]\"; "
        "say \"RULED [cap::read 0xDD00 0x298]\"; say \"RULED2 [cap::read 0xF356 8]\"; say \"SCREEN [cap::screen]\"; exit }",
        "proc poll {} {",
        "  incr ::polls",
        "  if {[cap::word 0xC200] eq 21587 && [cap::byte 0xC205] == 1} { dump done; return }",
        "  set st [cap::byte 0xC204]",
        "  if {$st eq $::last} { incr ::same } else { set ::same 0; set ::last $st }",
        f"  if {{$st in {{{' '.join(map(str, KEYSTEPS))}}} && $::same > 0 && $::same % 4 == 0}} {{ say \"KEY $st\"; type x }}",
        f"  if {{[cap::word 0xC200] eq 21587 && $st > 0 && $::same >= 40}} {{ say \"HANG $st\"; "
        f"reg pc {syms['hang_res']}; set ::same 0 }}",
        "  if {$::polls > 900} { dump timeout; return }",
        "  after time 0.5 poll }",
        "after time 2 poll", ""]))
    if os.path.exists(out):
        os.unlink(out)
    proc = subprocess.Popen(omsx_preflight.guarded(
        [OMSX] + MACHINES[key] + ["-diska", dsk] + diskb + ["-command", "set renderer none; set sound_driver null",
                                  "-script", script]),
        stdout=subprocess.DEVNULL, stderr=subprocess.PIPE, start_new_session=True)
    deadline = time.time() + 480
    while proc.poll() is None and time.time() < deadline:
        time.sleep(0.5)
    if proc.poll() is None:
        os.killpg(os.getpgid(proc.pid), signal.SIGTERM)
    if not os.path.exists(out):
        return None, ["NO OUTPUT; openMSX said: " + proc.stderr.read().decode(errors="replace")[-400:]]
    return open(out).read().splitlines(), bytes(img)


def split_ours(txt):
    """the changed ranges cut into ours (OURS) and the rest"""
    nums = [int(t) for t in txt.replace("{", " ").replace("}", " ").split()]
    mine, rest = 0, []
    for k in range(0, len(nums), 2):
        for a in range(nums[k], nums[k + 1]):
            if any(s <= a < e for s, e, _ in OURS):
                mine += 1
            elif rest and rest[-1][1] == a:
                rest[-1] = (rest[-1][0], a + 1)
            else:
                rest.append((a, a + 1))
    return mine, rest


def fmt_ranges(rs):
    # merge ranges closer than 16 bytes, to keep the line short; the count stays exact
    merged = []
    for s, e in rs:
        if merged and s - merged[-1][1] < 16:
            merged[-1] = (merged[-1][0], e, merged[-1][2] + (e - s))
        else:
            merged.append((s, e, e - s))
    return ", ".join(f"${s:04X}-${e - 1:04X}" + (f" ({n} of {e - s})" if n != e - s else "") for s, e, n in merged) \
        or "nothing", sum(e - s for s, e in rs)


def main():
    args = sys.argv[1:]
    if "--zb" in args:                        # ZB: a zerobas machine of our own (probes/dos/zb_machine.py)
        i = args.index("--zb")
        MACHINES["ZB"] = ["-machine", args[i + 1]]
        del args[i:i + 2]
    keys = args or ["CF"]
    sysfile, syms, n = build()
    print(f"stand-in MSXDOS.SYS {len(sysfile)} bytes; our code at $C800-${0xC800 + n - 1:04X}")
    for key in keys:
        lines, img = run(key, sysfile, syms)
        err = img if lines is None else []
        print(f"\n===== {key}")
        if lines is None:
            print("   " + err[0])
            continue
        kv = {}
        for l in lines:
            k = l.split(" ", 1)[0]
            if k in ("WHY", "REC", "SCREEN", "RULED", "RULED2"):
                kv[k] = l.split(" ", 1)[1] if " " in l else ""
        print(f"   end: {kv.get('WHY')}")
        seg = [s for s in DC.segments(kv.get("REC", "")) if s["kind"] == "D"]
        rec = seg[0]["data"] if seg and len(seg[0]["data"]) >= 16 + RLEN * len(STEPS) else None
        if rec is None or rec[:4] != b"STRT":
            print("   no record")
            for r in screen_text(kv.get("SCREEN", ""))[-6:]:
                print(f"   |{r}")
            continue
        w = lambda o: struct.unpack_from("<H", rec, o)[0]  # noqa: E731
        print(f"   entry IX={w(6):04X} IY={w(8):04X}; A8h={rec[10]:02X}; page 3 secondary="
              f"{'n/a' if rec[11] == 0xFF else f'{rec[11]:02X}'}")
        changed = {}
        reads = {}
        for l in lines:
            if l.startswith("CHANGED "):
                _, st, rest = (l.split(" ", 2) + [""])[:3]
                changed[int(st)] = rest
            elif l.startswith("READ "):
                _, st, rest = l.split(" ", 2)
                reads.setdefault(int(st), []).append(rest)
        for i, name in enumerate(STEPS):
            r = rec[16 + RLEN * i:16 + RLEN * (i + 1)]
            o = 16 + RLEN * i
            print(f"   {i + 1} {name}: {STAT.get(r[0], r[0])}")
            if r[0] in (0, 3):
                print(f"      A={r[1]:02X} F={r[2]:02X} BC={w(o + 4):04X} DE={w(o + 6):04X} HL={w(o + 8):04X} "
                      f"IX={w(o + 10):04X} IY={w(o + 12):04X} SP={w(o + 14):04X} interrupts={'on' if r[3] else 'off'}"
                      f" A8h={r[16]:02X} (pages 0-3: " + " ".join(str((r[16] >> (2 * p)) & 3) for p in range(4))
                      + f") sec3={'n/a' if r[17] == 0xFF else f'{r[17]:02X}'}")
            if r[0] == 4:
                print(f"      trap at ${w(o + 18):04X}")
            if i + 1 in changed:
                mine, rest = split_ours(changed[i + 1])
                txt, total = fmt_ranges(rest)
                print(f"      changed outside our areas ({total} bytes): {txt}; in ours: {mine} bytes")
            for rd in reads.get(i + 1, []):
                for s in DC.segments(rd):
                    if s["kind"] == "D" and not any(a <= s["addr"] < e for a, e, _ in OURS[3:5]):
                        print(f"      value ${s['addr']:04X}: {s['data'].hex()}")
        # ruling 2026-12-03: the area below drive B's FAT buffer as a zero map (bytes only when sparse), $F359 as data
        ar = [s0 for s0 in DC.segments(kv.get("RULED", "")) if s0["kind"] == "D"]
        if ar:
            data, base = ar[0]["data"], ar[0]["addr"]
            hl = struct.unpack_from("<H", rec, 16 + 8)[0]
            fatb = struct.unpack_from("<H", rec, 16 + RLEN * 29 + 12)[0] - 1   # step 30's IY, minus its flag byte
            lo, hi = hl - base, fatb - base
            seg = data[lo:hi]
            nz = [i for i, b in enumerate(seg) if b]
            print(f"   ruled area ${hl:04X}-${fatb - 1:04X} ({len(seg)} bytes): {len(nz)} non-zero")
            print("      zero map, 16 bytes per mark (. all zero, # some non-zero): " +
                  "".join("#" if any(seg[i:i + 16]) else "." for i in range(0, len(seg), 16)))
            vals = {}
            for b0 in seg:
                vals[b0] = vals.get(b0, 0) + 1
            top = sorted(vals.items(), key=lambda kv0: -kv0[1])[:2]
            print(f"      {len(vals)} distinct byte values; the most common: " +
                  ", ".join(f"{v:02X} x {n}" for v, n in top))
            # is it a copy of a disk sector? hashes compared here, only the answer printed
            secs = {hashlib.sha256(img[o:o + 512]).digest(): o // 512 for o in range(0, len(img), 512) if any(img[o:o + 512])}
            hits = sorted({(i, secs[h]) for i in range(0, len(seg) - 511)
                           for h in [hashlib.sha256(seg[i:i + 512]).digest()] if h in secs})
            print("      a 512-byte window equal to a sector of the boot disk: " +
                  (", ".join(f"${hl + i:04X} = sector {n}" for i, n in hits[:4]) if hits else "none"))
            if 0 < len(nz) <= 32:
                print("      non-zero bytes: " + ", ".join(f"${hl + i:04X}={seg[i]:02X}" for i in nz))
        r2 = [s0 for s0 in DC.segments(kv.get("RULED2", "")) if s0["kind"] == "D"]
        if r2:
            print(f"   $F356-$F35D: {r2[0]['data'].hex(' ')} ($F359 = {r2[0]['data'][3]:02X}, word {struct.unpack_from('<H', r2[0]['data'], 3)[0]:04X})")
        svc = {}
        for l in lines:
            if l.startswith("SVC "):
                f = l.split(" ", 2)
                svc.setdefault(int(f[1]), {}).setdefault(f[2], 0)
                svc[int(f[1])][f[2]] += 1
        print("   the ROM's calls into our page-0 services, per step (count x kind slot target):")
        for st in sorted(svc):
            print(f"      {st}: " + ", ".join(f"{n} x {k}" for k, n in sorted(svc[st].items())))
        # the disk ROM's RAM footprint: every address the FOOT steps changed, outside ours, below $F380 (the BIOS's)
        foot = set()
        for st in FOOT:
            if st in changed:
                _, rest = split_ours(changed[st])
                foot |= {a for s0, e0 in rest for a in range(s0, e0) if 0xC000 <= a < 0xF380}
        if foot:
            rs = []
            for a in sorted(foot):
                if rs and rs[-1][1] == a:
                    rs[-1] = (rs[-1][0], a + 1)
                else:
                    rs.append((a, a + 1))
            txt, total = fmt_ranges(rs)
            print(f"   the disk ROM's writes in $C000-$F37F over steps {FOOT}: lowest ${min(foot):04X}, {total} bytes: {txt}")
        for l in lines:
            if l.startswith("HANG") or l.startswith("KEY"):
                print(f"   harness: {l}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
