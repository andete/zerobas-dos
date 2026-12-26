#!/usr/bin/env python3
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
"""dos_capture -- masked captures of a running machine and of disk images (D-P0MASK).

Under MSX-DOS, Microsoft's code lives in RAM and on every disk image (docs/spec-plan.md, "Clean-room hazards"). This
module is the only road from either to a probe's output:

- RAM: `tcl_prelude()` loads probes/lib/capture.tcl into openMSX with the tables below. Probes read memory with
  `cap::read` / `cap::word` / `cap::byte` and the screen with `cap::screen`, and decode the result with `segments()`.
  A byte is returned only when it is in READABLE or in a range the probe declares as its own; CODE is masked always.
- Disk images: `disk_contents()` returns the BPB, the directory and, per file, a SHA-256 -- and a file's bytes only
  when the probe names the file as its own. `image_diff()` says WHERE two images differ (per region, a count), never
  what the bytes are. Sector 0's boot code, deleted entries and free clusters are never returned.

tools/check_captures.py fails a probe that reads memory, VRAM or an image by any other road.

Sources: the MSX2 Technical Handbook (ASCII 1987; the public English text by Nestor Soriano, 1997), chapter 3
"MSX-DOS" section 1.3 and section 3 "Passing arguments to an external command", and appendix 4 "Work area listing".
Only addresses, sizes and what the document says a cell is for are taken from it.
"""
from __future__ import annotations

import hashlib
import os
import secrets
import struct

HERE = os.path.dirname(os.path.abspath(__file__))
CAPTURE_TCL = os.path.join(HERE, "capture.tcl")

TH3 = "MSX2 Technical Handbook ch.3"
THA4 = "MSX2 Technical Handbook appendix 4 (Figure A.5)"

# (start, end exclusive, what it is, source). Readable: the document names it as data.
READABLE = [
    (0x0006, 0x0008, "TPA top: the end of the TPA (the BDOS entry address)", f"{TH3} 1.3, Figure 3.1 and text"),
    (0x005C, 0x006C, "default FCB 1 (first file name parameter)", f"{TH3} 3 'Passing arguments'; 4, list 3.3"),
    (0x006C, 0x0080, "default FCB 2 area (second file name parameter)", f"{TH3} 3 'Passing arguments'"),
    (0x0080, 0x0100, "default DMA: command tail (length byte + text) and transfer area", f"{TH3} 3 'Passing arguments'"),
    (0xF3AE, 0xFD9A, "system work area (BIOS / BASIC data cells)", THA4),
    (0xFFE7, 0x10000, "VDP register save area, main-ROM slot, reserved, slot select register", THA4),
]

# (start, end exclusive, what it is, source). Masked always: code, or pointers into a ROM (a hook target).
CODE = [
    (0xF380, 0xF39A, "RDPRIM / WRPRIM / CLPRIM: inter-slot read/write/call routines in RAM", THA4),
    (0xF39A, 0xF3AE, "USRTAB: USR entry addresses (initially into the BASIC ROM)", THA4),
    (0xFD9A, 0xFFCA, "hook area (each hook is code: a call into a ROM)", THA4),
    (0xFFCA, 0xFFE7, "program for expansion BIOS calls", THA4),
]

# Microsoft's DOS files: on a disk image they are hashed, never read
DOS_FILES = ("MSXDOS.SYS", "COMMAND.COM", "MSXDOS2.SYS", "COMMAND2.COM", "NEXTOR.SYS",
             "XCOPY.COM", "XDIR.COM", "CHKDSK.COM", "DISKCOPY.COM", "FIXDISK.COM", "UNDEL.COM", "KMODE.COM")


def _tcl_list(rows):
    return "{" + " ".join("{%d %d {%s}}" % (s, e, n.replace("{", "(").replace("}", ")")) for s, e, n, *_ in rows) + "}"


def tcl_prelude(own=(), salt=None, mapper=None):
    """Tcl that loads capture.tcl and sets its tables. `own`: (start, end exclusive, reason) ranges the probe owns
    (its program image, its buffers); CODE stays masked inside them. `salt`: per run by default, so hashes compare
    within one run only. `mapper`: ((seg0, seg1, seg2), segments) under MSX-DOS 2 -- the program's own segments in pages
    0-2 and the mapper's size (a power of two); a page showing any other segment is not read."""
    if mapper is not None:
        segs, total = mapper
        if len(segs) != 3 or total < 8 or total & (total - 1) or any(not 0 <= s < total for s in segs):
            raise ValueError(f"mapper {mapper}: three segments and a power-of-two size, 8 or more")
    for s, e, r in own:
        if not (0 <= s < e <= 0x10000) or not r:
            raise ValueError(f"own range {s:#x}-{e:#x} needs bounds inside memory and a reason")
    salt = salt if salt is not None else secrets.token_hex(8)
    return "\n".join([
        f"source {{{CAPTURE_TCL}}}",
        f"set cap::salt {{{salt}}}",
        f"set cap::readable {_tcl_list(READABLE)}",
        f"set cap::code {_tcl_list(CODE)}",
        *([f"set cap::tpa {{{' '.join(str(s) for s in mapper[0])}}}", f"set cap::segmask {mapper[1] - 1}"] if mapper else []),
        f"set cap::own {_tcl_list([(s, e, r) for s, e, r in own])}",
        "",
    ])


def segments(tcl_result):
    """Decode a cap::read result (a Tcl list of lists, as text) into dicts:
    {"kind": "D", "addr", "data": bytes} | {"kind": "M", "addr", "len", "blocks": {blk: hash or None}} |
    {"kind": "N", "addr", "len"}."""
    out = []
    for seg in _tcl_split(tcl_result):
        f = _tcl_split(seg)
        if f[0] == "D":
            out.append({"kind": "D", "addr": int(f[1]), "data": bytes.fromhex(f[2])})
        elif f[0] == "M":
            blocks = {}
            for bh in _tcl_split(f[3]):
                b, h = bh.split(":")
                blocks[int(b, 16)] = None if h == "-" else h
            out.append({"kind": "M", "addr": int(f[1]), "len": int(f[2]), "blocks": blocks})
        elif f[0] == "N":
            out.append({"kind": "N", "addr": int(f[1]), "len": int(f[2])})
        else:
            raise ValueError(f"unknown capture segment {seg!r}")
    return out


def _tcl_split(s):
    """Split one level of a Tcl list made of words and {braced} words (all capture.tcl emits)."""
    out, i, n = [], 0, len(s)
    while i < n:
        while i < n and s[i].isspace():
            i += 1
        if i >= n:
            break
        if s[i] == "{":
            depth, j = 1, i + 1
            while depth:
                depth += {"{": 1, "}": -1}.get(s[j], 0)
                j += 1
            out.append(s[i + 1:j - 1])
            i = j
        else:
            j = i
            while j < n and not s[j].isspace():
                j += 1
            out.append(s[i:j])
            i = j
    return out


# ---- disk images -------------------------------------------------------------------------------------------------

def bpb(img):
    """The BIOS parameter block fields of sector 0 (ECMA-107's boot-sector layout; MSX2 TH ch.3 'DPB and boot
    sector'). Only these fields: the rest of sector 0 is boot code."""
    f = {
        "bytes_per_sector": struct.unpack_from("<H", img, 11)[0],
        "sectors_per_cluster": img[13],
        "reserved_sectors": struct.unpack_from("<H", img, 14)[0],
        "fats": img[16],
        "root_entries": struct.unpack_from("<H", img, 17)[0],
        "total_sectors": struct.unpack_from("<H", img, 19)[0],
        "media": img[21],
        "sectors_per_fat": struct.unpack_from("<H", img, 22)[0],
        "sectors_per_track": struct.unpack_from("<H", img, 24)[0],
        "heads": struct.unpack_from("<H", img, 26)[0],
    }
    bps = f["bytes_per_sector"]
    f["fat_off"] = f["reserved_sectors"] * bps
    f["root_off"] = (f["reserved_sectors"] + f["fats"] * f["sectors_per_fat"]) * bps
    f["data_off"] = f["root_off"] + f["root_entries"] * 32
    return f


def _chain(img, p, first):
    fat = img[p["fat_off"]:p["fat_off"] + p["sectors_per_fat"] * p["bytes_per_sector"]]
    c, out = first, []
    while 2 <= c < 0xFF0 and len(out) < 4096:
        out.append(c)
        if c * 3 // 2 + 2 > len(fat):           # a cell the FAT does not have: a damaged disk
            break
        v = struct.unpack_from("<H", fat, c * 3 // 2)[0]
        c = (v >> 4) if c & 1 else (v & 0xFFF)
    return out


def disk_contents(img, own_files=()):
    """The root directory of a FAT12 image: per live entry name, attribute, size, date, time, first cluster, cluster
    chain and the SHA-256 (and SHA1) of its bytes; the bytes themselves only for names in `own_files` (files the probe wrote or
    put there). Microsoft's DOS files are never returned as bytes, whatever `own_files` says."""
    img = bytes(img)
    p = bpb(img)
    clus = p["sectors_per_cluster"] * p["bytes_per_sector"]
    entries = []
    for i in range(p["root_entries"]):
        e = img[p["root_off"] + 32 * i:p["root_off"] + 32 * i + 32]
        if e[0] == 0:
            break
        if e[0] == 0xE5 or e[11] & 0x08:
            continue
        name = e[0:8].decode("latin-1").rstrip() + "." + e[8:11].decode("latin-1").rstrip()
        size = struct.unpack_from("<I", e, 28)[0]
        first = struct.unpack_from("<H", e, 26)[0]
        chain = _chain(img, p, first)
        body = b"".join(img[p["data_off"] + (c - 2) * clus:p["data_off"] + (c - 1) * clus] for c in chain)[:size]
        tm, dt = struct.unpack_from("<HH", e, 22)
        row = {"slot": i, "name": name, "attr": e[11], "size": size, "date": dt, "time": tm,
               "first": first, "chain": chain, "sha256": hashlib.sha256(body).hexdigest(),
               "sha1": hashlib.sha1(body).hexdigest()}  # (SHA1 too: the MSX Wiki names COMMAND.COM builds by it)
        if name in own_files and name.upper() not in DOS_FILES:
            row["bytes"] = body
        entries.append(row)
    return {"bpb": {k: v for k, v in p.items() if not k.endswith("_off")}, "entries": entries}


def disk_tree(img):
    """Every live entry of a FAT12 image, subdirectories too (MSX-DOS 2), as rows: path (\\-joined), attribute, size,
    date, time and, for a file, the SHA-256 of its bytes -- never a byte. "." and ".." are left out; a volume name is
    a row with attribute bit 3. Also the count of free clusters, and of clusters in use that no entry reaches (lost)."""
    img = bytes(img)
    p = bpb(img)
    clus = p["sectors_per_cluster"] * p["bytes_per_sector"]
    rows, used = [], set()

    def data(chain):
        return b"".join(img[p["data_off"] + (c - 2) * clus:p["data_off"] + (c - 1) * clus] for c in chain)

    def walk(d, path, depth):
        for i in range(0, len(d) - 31, 32):
            e = d[i:i + 32]
            if e[0] == 0:
                break
            if e[0] == 0xE5:
                continue
            base, ext = e[0:8].decode("latin-1").rstrip(), e[8:11].decode("latin-1").rstrip()
            if base in (".", ".."):
                continue
            tm, dt = struct.unpack_from("<HH", e, 22)
            row = {"attr": e[11], "date": dt, "time": tm}
            if e[11] & 0x08:
                rows.append(dict(row, path=path + e[0:11].decode("latin-1").rstrip()))
                continue
            row["path"] = path + base + ("." + ext if ext else "")
            row["size"] = struct.unpack_from("<I", e, 28)[0]
            chain = _chain(img, p, struct.unpack_from("<H", e, 26)[0])
            used.update(chain)
            if not e[11] & 0x10:
                row["sha256"] = hashlib.sha256(data(chain)[:row["size"]]).hexdigest()
            rows.append(row)
            if e[11] & 0x10 and depth < 8:
                walk(data(chain), row["path"] + "\\", depth + 1)

    walk(img[p["root_off"]:p["data_off"]], "", 0)
    fat = img[p["fat_off"]:p["fat_off"] + p["sectors_per_fat"] * p["bytes_per_sector"]]
    total = (p["total_sectors"] * p["bytes_per_sector"] - p["data_off"]) // clus
    vals = []
    for c in range(2, 2 + total):
        v = struct.unpack_from("<H", fat, c * 3 // 2)[0]
        vals.append((c, (v >> 4) if c & 1 else (v & 0xFFF)))
    return {"entries": rows, "free": sum(v == 0 for _, v in vals), "lost": sum(v != 0 and c not in used for c, v in vals)}


def copy_file(src, dst, name):
    """Copy a file from one image COPY to another (dst, a bytearray, in place: a new directory entry and clusters), so
    a disk can carry Microsoft's two files for a run in an emulator. The bytes go from image to image only: nothing
    of them is returned -- the caller gets the file's size and SHA-256, as disk_contents gives them -- so a DOS file
    stays "hashed, never read". The destination is a temp-root image like every disk a probe attaches."""
    import importlib
    p = bpb(src)
    clus = p["sectors_per_cluster"] * p["bytes_per_sector"]
    for i in range(p["root_entries"]):
        off = p["root_off"] + 32 * i
        e = src[off:off + 32]
        if e[0] in (0, 0xE5):
            continue
        n = e[0:8].decode("latin-1").rstrip() + "." + e[8:11].decode("latin-1").rstrip()
        if n != name:
            continue
        size = struct.unpack_from("<I", e, 28)[0]
        body = b"".join(src[p["data_off"] + (c - 2) * clus:p["data_off"] + (c - 1) * clus]
                        for c in _chain(bytes(src), p, struct.unpack_from("<H", e, 26)[0]))[:size]
        add = importlib.import_module("disk_probe_bdos").fat12_add       # probes/dos, on the caller's path
        base, ext = name.split(".")
        add(dst, base, ext, body)
        return {"name": name, "size": size, "sha256": hashlib.sha256(body).hexdigest()}
    raise ValueError(f"{name} not on the source image")


def image_diff(a, b):
    """Where two images of the same geometry differ: a count of differing bytes per region (boot sector, FAT, root
    directory, data), and the clusters that differ. Never the bytes (ruling 2026-12-02: image differences are
    measured and reported)."""
    a, b = bytes(a), bytes(b)
    if len(a) != len(b):
        return {"length": (len(a), len(b))}
    p = bpb(a)
    regions = {"boot": (0, p["fat_off"]), "fat": (p["fat_off"], p["root_off"]),
               "root": (p["root_off"], p["data_off"]), "data": (p["data_off"], len(a))}
    out = {k: sum(x != y for x, y in zip(a[s:e], b[s:e])) for k, (s, e) in regions.items()}
    clus = p["sectors_per_cluster"] * p["bytes_per_sector"]
    out["clusters"] = [2 + i for i in range((len(a) - p["data_off"]) // clus)
                       if a[p["data_off"] + i * clus:p["data_off"] + (i + 1) * clus]
                       != b[p["data_off"] + i * clus:p["data_off"] + (i + 1) * clus]]
    return out
