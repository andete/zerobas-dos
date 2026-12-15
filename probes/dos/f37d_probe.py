#!/usr/bin/env python3
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
"""f37d_probe -- D-P0F37D: what the disk ROM's own $F37D answers with no MSXDOS.SYS loaded.

A data disk (no MSX-DOS on it at all; every byte ours) boots into Disk BASIC; AUTOEXEC.BAS runs
`BLOAD"F37DX.BIN",R`, our exerciser (probes/dos/f37dx.asm). It calls $F37D once per row, for every MSX-DOS 1 function,
in two environments (see the .asm): E1 the published one (BASIC's slots, buffers in page 3) and E2 a DOS program's
(RAM in all four pages, our trap-only page 0, FCB $005C, DMA $0080, block buffer $4000). Per row it records the
status (returned / a page-0 trap and which entry / hang), A F BC DE HL, the FCB and the DMA's first bytes.

The harness watches the row counter through capture.tcl (the record area $A000-$B7FF is the probe's own), types keys
when a console-input row asks, and resumes a row that has not returned for 10 s (PC := hang_res).

    python3 -u probes/dos/f37d_probe.py [machine-key ...] [--sltsync]      # default: all of MACHINES
--sltsync: our page-0 slot routines keep SLTTBL in step with the secondary-slot registers they write (p0svc.inc
SLTSYNC; phase0-f37d rule 18, 2026-12-15); without it they run as first measured.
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
# key -> openMSX arguments. CF is the reference every other column is compared with.
MACHINES = {
    "CF": ["-machine", "National_CF-3300"],
    "VG": ["-machine", "Philips_VG_8020", "-ext", "Philips_NMS_1200"],
    "HB": ["-machine", "Philips_VG_8020_HBDF1"],      # zerobas's machine file: the VG-8020 with a Sony HBD-F1
    "ZB": ["-machine", "C-BIOS_MSX1_EU_REPACK_DISK"],
    "M2": ["-machine", "Philips_NMS_8250"],
}
FUNC = {0x00: "TERM0", 0x01: "CONIN", 0x02: "CONOUT", 0x06: "DIRIO", 0x08: "INNOE", 0x09: "STROUT",
        0x0A: "BUFIN", 0x0B: "CONST", 0x0C: "VERSION", 0x0D: "DSKRST", 0x0E: "SELDSK", 0x0F: "FOPEN",
        0x10: "FCLOSE", 0x11: "SFIRST", 0x12: "SNEXT", 0x13: "FDEL", 0x14: "RDSEQ", 0x15: "WRSEQ",
        0x16: "FMAKE", 0x17: "FREN", 0x18: "LOGIN", 0x19: "CURDRV", 0x1A: "SETDTA", 0x1B: "ALLOC",
        0x21: "RDRND", 0x22: "WRRND", 0x23: "FSIZE", 0x24: "SETRND", 0x26: "WRBLK", 0x27: "RDBLK",
        0x28: "WRZER", 0x2A: "GDATE", 0x2B: "SDATE", 0x2C: "GTIME", 0x2D: "STIME", 0x2E: "VERIFY",
        0x2F: "RDABS", 0x30: "WRABS"}
STAT = {0: "ret", 1: "TRAP", 2: "HANG", 3: "skip"}
SECOND = bytes((r * 16 + i) & 0xFF for r in range(4) for i in range(128))      # 4 records, each its own pattern
THIRD = b"THIRD FILE\r\n\x1a" + bytes(115)


SLTSYNC = False


def assemble():
    out = probe_tmp.tmp("F37DX.BIN")
    sym = probe_tmp.tmp("f37dx.sym")
    p = subprocess.run([PASMO, "--msx"] + (["--equ", "F37D_SLT=1"] if SLTSYNC else []) + ["f37dx.asm", out, sym], cwd=HERE,      # cwd: pasmo finds p0svc.inc there
                       capture_output=True, text=True, timeout=60)
    if p.returncode:
        raise SystemExit(f"pasmo failed:\n{p.stderr}")
    syms = {}
    for line in open(sym):
        parts = line.split()
        if len(parts) >= 3 and parts[1] == "EQU":
            syms[parts[0]] = int(parts[2].rstrip("H"), 16)
    return open(out, "rb").read(), syms


def data_disk(binary):
    """A blank 720 KB FAT12 data disk: sector 0 holds only a BPB (first byte 00h, so no boot code is run)."""
    img = bytearray(737280)
    struct.pack_into("<HBHBHHBHHH", img, 11, 512, 2, 1, 2, 112, 1440, 0xF9, 3, 9, 2)
    for f in range(2):
        img[512 + f * 3 * 512:512 + f * 3 * 512 + 3] = b"\xF9\xFF\xFF"
    fat12_add(img, "AUTOEXEC", "BAS", b'10 BLOAD"F37DX.BIN",R\r\n\x1a')
    fat12_add(img, "F37DX", "BIN", binary)
    fat12_add(img, "SECOND", "DAT", SECOND)
    fat12_add(img, "THIRD", "DAT", THIRD)
    return img


def tcl(out, syms):
    return "\n".join([
        "set throttle off",
        DC.tcl_prelude(own=[(0xA000, 0xC3C0, "f37dx's row records"), (0xC7F0, 0xC800, "f37dx's header")]),
        "set ::last -1; set ::same 0; set ::polls 0",
        "proc dump {why} {",
        f"  set f [open {{{out}}} w]",
        "  puts $f \"WHY $why\"",
        "  puts $f \"REC [cap::read 0xA000 0x23C0]\"",
        "  puts $f \"HDR [cap::read 0xC7F0 16]\"",
        "  puts $f \"SLOTS [get_selected_slot 0] | [get_selected_slot 1] | [get_selected_slot 2] | [get_selected_slot 3]\"",
        "  puts $f \"SCREEN [cap::screen]\"",
        "  close $f; exit }",
        "proc poll {} {",
        "  incr ::polls",
        "  set done [cap::byte 0xC7F5]; set prog [cap::byte 0xC7F4]; set keys [cap::byte 0xC7F6]",
        "  if {$done == 9} { dump done; return }",
        "  if {$keys == 1} { type AB; debug write memory 0xC7F6 0x81 }",
        "  if {$keys == 2} { type \"CD\\r\"; debug write memory 0xC7F6 0x82 }",
        "  if {$prog eq $::last} { incr ::same } else { set ::same 0; set ::last $prog",
        f"    set t [open {{{out}.trace}} a]; puts $t \"[machine_info time] prog=$prog done=$done slots=[get_selected_slot 0]|[get_selected_slot 1]|[get_selected_slot 2]|[get_selected_slot 3]\"; close $t }}",
        "  if {$prog ne {} && $prog > 0 && $::same >= 20} {",
        f"    reg pc {syms['hang_res']}; set ::same 0 }}",
        "  if {$::polls > 2400 || ($::polls > 240 && ($prog eq {} || $prog == 0))} { dump timeout; return }",
        "  after time 0.5 poll }",
        "after time 2 poll", ""])


def run(key, binary, syms):
    out = probe_tmp.tmp(f"f37d_{key}.txt")
    dsk = probe_tmp.tmp(f"f37d_{key}.dsk")
    if os.path.exists(out):
        os.unlink(out)
    open(dsk, "wb").write(data_disk(binary))
    script = probe_tmp.tmp(f"f37d_{key}.tcl")
    open(script, "w").write(tcl(out, syms))
    proc = subprocess.Popen(omsx_preflight.guarded(
        [OMSX] + MACHINES[key] + ["-diska", dsk, "-command", "set renderer none; set sound_driver null",
                                  "-script", script]),
        stdout=subprocess.DEVNULL, stderr=subprocess.PIPE, start_new_session=True)
    deadline = time.time() + 600
    while proc.poll() is None and time.time() < deadline:
        time.sleep(0.5)
    if proc.poll() is None:
        os.killpg(os.getpgid(proc.pid), signal.SIGTERM)
    trace = open(out + ".trace").read().splitlines() if os.path.exists(out + ".trace") else []
    if trace:
        print(f"   {key} progress trace (last 6 of {len(trace)}):")
        for t in trace[-6:]:
            print(f"     {t}")
    if not os.path.exists(out):
        return None, proc.stderr.read().decode(errors="replace")[-600:], None
    lines = {l.split(" ", 1)[0]: l.split(" ", 1)[1] for l in open(out).read().splitlines() if " " in l}
    seg = [s for s in DC.segments(lines["REC"]) if s["kind"] == "D"]
    hseg = [s for s in DC.segments(lines["HDR"]) if s["kind"] == "D"]
    rec = seg[0]["data"] if seg and seg[0]["addr"] == 0xA000 and len(seg[0]["data"]) == 0x23C0 else None
    if rec is not None and hseg:
        rec = hseg[0]["data"] + rec[16:]      # the header lives at $C7F0; the rows from $A010 as before
    after = image_after(dsk)
    if rec is None:
        kinds = [(s["kind"], hex(s["addr"]), s.get("len", len(s.get("data", b"")))) for s in DC.segments(lines["REC"])]
        hdr = hseg[0]["data"].hex() if hseg else None
        return None, f"{lines.get('WHY')}; slots {lines.get('SLOTS')}; header {hdr}; record area read as {kinds}", None
    return rec, lines.get("WHY"), (lines.get("SCREEN"), after)


def image_after(dsk):
    dc = DC.disk_contents(open(dsk, "rb").read(), own_files=("SECOND.DAT", "THIRD.DAT", "NEWFILE.TMP",
                                                             "RENAMED.TMP"))
    return [(e["name"], e["size"], f"{e['date']:04X}", f"{e['time']:04X}", e["sha256"][:12]) for e in dc["entries"]]


def rows(rec):
    """header, then the rows of passes 1, 2 and 3"""
    if rec is None or rec[:4] != b"F37D":
        return None
    hdr = {"prog": rec[4], "done": rec[5], "ramok": rec[7], "ps3": rec[8], "ss3": rec[9], "n": rec[10]}
    out = []
    for base in (0x10, 0xC00, 0x1800):
        lst = []
        for i in range(hdr["n"]):
            r = rec[base + 64 * i:base + 64 * i + 64]
            af, bc, de, hl = struct.unpack_from("<HHHH", r, 4)
            lst.append({"func": r[0], "stat": r[1], "trap": struct.unpack_from("<H", r, 2)[0], "a": af >> 8,
                        "f": af & 0xFF, "bc": bc, "de": de, "hl": hl, "ints": r[12], "iff": r[14], "spx": r[15], "row": r[13],
                        "fcb": r[16:53].hex(), "dma": r[53:64].hex()})
        out.append(lst)
    return (hdr, *out)


def cell(r):
    if r["stat"] == 1:
        return f"TRAP ${r['trap']:04X}" + (f" (slot {r['hl'] & 0xFF:02X} page {r['hl'] >> 14})" if r["trap"] == 0x26 else
                                              f" (C={r['hl'] & 0xFF:02X})" if r["trap"] == 0x05 else "")
    if r["stat"] in (2, 3):
        return STAT[r["stat"]]
    return f"A={r['a']:02X} HL={r['hl']:04X} DE={r['de']:04X} BC={r['bc']:04X} {'EI' if r['iff'] == 1 else 'DI'}{' SP!' if r['spx'] else ''}"


def main():
    global SLTSYNC
    args = sys.argv[1:]
    if "--sltsync" in args:
        SLTSYNC = True
        args.remove("--sltsync")
    keys = args or list(MACHINES)
    binary, syms = assemble()
    got = {}
    for k in keys:
        rec, why, extra = run(k, binary, syms)
        parsed = rows(rec)
        got[k] = parsed
        if parsed is None:
            print(f"{k}: NO READING ({why})")
            continue
        h = parsed[0]
        print(f"{k}: end={why} rows run={h['prog']} done={h['done']} pass2-RAM={'yes' if h['ramok'] else 'NO'} "
              f"page3 slot={h['ps3']}-{'' if h['ss3'] == 255 else h['ss3']}")
        print(f"   disk after: {extra[1]}")
        if extra[0]:
            w, hx = DC._tcl_split(extra[0])
            w, b = int(w), bytes.fromhex(hx)
            scr = ["".join(chr(c) if 32 <= c < 127 else "." for c in b[i * w:(i + 1) * w]).rstrip() for i in range(24)]
            while scr and not scr[-1]:
                scr.pop()
            print("   screen at the end:")
            for line in scr:
                print(f"   |{line}")
    live = [k for k in keys if got.get(k)]
    if not live:
        return 2
    n = got[live[0]][0]["n"]
    for p, name in ((1, "E1  BASIC environment (published)"), (2, "E2  DOS environment: RAM everywhere, our page 0"),
                    (3, "E3  as E2, with our CALLF, CALSLT, ENASLT, and $0038 to the BIOS")):
        print(f"\n== {name}")
        print("row func      " + "".join(f"{k:44s}" for k in live))
        for i in range(n):
            r0 = got[live[0]][p][i]
            print(f"{i:3d} {r0['func']:02X} {FUNC.get(r0['func'], '?'):7s}"
                  + "".join(f"{cell(got[k][p][i]):44s}" for k in live))
    print("\n== E1 / E3 detail (FCB after / DMA or string buffer first bytes / interrupts taken in E3)")
    for k in live:
        for p in (1, 3):
          for r in got[k][p]:
            if r["stat"] == 0:
                print(f"{k} E{p} {r['row']:3d} {FUNC.get(r['func'], '?'):7s} F={r['f']:02X} ints={r['ints']} "
                      f"fcb={r['fcb'][:48]} dma={r['dma']}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
