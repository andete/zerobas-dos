#!/usr/bin/env python3
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
"""dos2_lib -- the MSX-DOS 2 probes' shared parts: the reference kernels, a disk of our own files, a guarded run.

The disk: $DOS2DISK, an MSX-DOS 2 system disk image, passed inline and never written in the repository. A probe gets a
COPY of it with every file taken off and its FAT emptied; ours are added, and the original system files only when asked
for, image to image (dos_capture.copy_file: hashed, never read).
"""
import os
import signal
import subprocess
import sys
import time
from concurrent.futures import ThreadPoolExecutor

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(os.path.dirname(HERE), "lib"))
sys.path.insert(0, HERE)
import dos_capture as DC  # noqa: E402
import omsx_preflight  # noqa: E402
import probe_tmp  # noqa: E402
from absbuf_probe import OMSX, PASMO, screen_text  # noqa: E402,F401
from disk_probe_bdos import fat12_add  # noqa: E402

# machine arguments and the primary mapper's segments (the machine's own; checked by dos2in_probe against the kernel's
# published table). The program's own segments are 3, 2, 1, 0 in pages 0-3 on all three (dos2in_probe).
KERNELS = {
    "C20": (["-machine", "Philips_NMS_8250", "-ext", "msxdos2"], 8),      # kernel 2.20
    "ST": (["-machine", "Panasonic_FS-A1ST"], 16),                          # 2.30
    "GT": (["-machine", "Panasonic_FS-A1GT"], 32),                          # 2.31
    "D20": (["-machine", "Philips_NMS_8255", "-ext", "msxdos2"], 8),      # kernel 2.20, two drives
}
REFERENCES = ("C20", "ST", "GT")               # the three kernels every answer is recorded on
TWO_DRIVES = ("D20",)
TPA = (3, 2, 1)


def disk():
    p = os.environ.get("DOS2DISK")
    if not p:
        raise SystemExit("DOS2DISK is unset: the path of an MSX-DOS 2 system disk image (only copies are used)")
    return open(p, "rb").read()


def emptied(img):
    b = bytearray(img)
    p = DC.bpb(bytes(b))
    size = p["sectors_per_fat"] * p["bytes_per_sector"]
    for f in range(p["fats"]):
        o = p["fat_off"] + f * size
        b[o + 3:o + size] = bytes(size - 3)
    b[p["root_off"]:p["root_off"] + 32 * p["root_entries"]] = bytes(32 * p["root_entries"])
    return b


def system_files():
    """An image carrying the pair under test: $DOS2SYS, an image or a folder with the two loose files (put on an emptied
    disk as they are: not read, not shown); unset, $DOS2DISK itself."""
    p = os.environ.get("DOS2SYS")
    if not p:
        return disk()
    if os.path.isdir(p):
        b = emptied(disk())
        for name in ("MSXDOS2.SYS", "COMMAND2.COM"):
            fat12_add(b, *name.split("."), open(os.path.join(p, name), "rb").read())
        return bytes(b)
    return open(p, "rb").read()


def make_disk(files=(), original=(), src=None):
    """An emptied copy of $DOS2DISK with `original` system files copied on (from `src`, an image, or system_files())
    and our `files` ((name, ext, bytes) ...)."""
    base = disk()
    b = emptied(base)
    src = src or (system_files() if original else None)
    for name in original:
        DC.copy_file(src, b, name)
    for name, ext, data in files:
        fat12_add(b, name, ext, data)
    return bytes(b)


def assemble(src, *equ):
    out = probe_tmp.tmp(src.replace(".asm", ".bin"))
    sym = probe_tmp.tmp(src.replace(".asm", ".sym"))
    p = subprocess.run([PASMO, *equ, src, out, sym], cwd=HERE, capture_output=True, text=True, timeout=60)
    if p.returncode:
        raise SystemExit(f"pasmo failed:\n{p.stdout}{p.stderr}")
    syms = {l.split()[0]: int(l.split()[2].rstrip("H"), 16) for l in open(sym) if " EQU " in l.replace("\t", " ")}
    return open(out, "rb").read(), syms


def boot(args, dsk, script, wall):
    """openMSX with a disk and a Tcl script, until it exits or `wall` seconds; what it said on stderr"""
    err = script + ".err"                        # a file, not a pipe: a full pipe that nobody reads blocks openMSX
    with open(err, "w+b") as errf:
        proc = subprocess.Popen(omsx_preflight.guarded(
            [OMSX] + args + ["-diska", dsk, "-command", "set renderer none; set sound_driver null", "-script", script]),
            stdout=subprocess.DEVNULL, stderr=errf, start_new_session=True)
        end = time.time() + wall
        while proc.poll() is None and time.time() < end:
            time.sleep(0.1)
        if proc.poll() is None:
            os.killpg(os.getpgid(proc.pid), signal.SIGTERM)
            proc.wait()
    return open(err, "rb").read().decode(errors="replace")[-400:]


def run(kernel, img, tcl, tag, own=(), wall=180):
    """Boot `img` on a kernel with `tcl` ({OUT} is the output file, in append mode by the script); its lines, stderr."""
    args, segs = KERNELS[kernel]
    out, dsk, script = (probe_tmp.tmp(f"{tag}_{kernel}.{x}") for x in ("out", "dsk", "tcl"))
    if os.path.exists(out):
        os.unlink(out)
    open(dsk, "wb").write(img)
    open(script, "w").write("set throttle off\n" + DC.tcl_prelude(own=own, mapper=(TPA, segs)) + tcl.replace("{OUT}", out))
    said = boot(args, dsk, script, wall)
    return (open(out).read().splitlines() if os.path.exists(out) else []), said


def on_all(kernels, fn):
    """fn(kernel) on each, side by side: every wait is in the machines' own time, so the load changes no answer."""
    with ThreadPoolExecutor(len(kernels)) as ex:
        return list(zip(kernels, ex.map(fn, kernels)))
