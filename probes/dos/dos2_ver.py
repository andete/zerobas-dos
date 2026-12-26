#!/usr/bin/env python3
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
"""dos2_ver -- which versions the MSX-DOS 2 system files on hand report, and on which kernels each pair starts.

For the DOS 2 plan (Joost, 2026-12-26). Every distinct MSXDOS2.SYS + COMMAND2.COM pair (by SHA1) on the images of a
folder is booted from a COPY of its image, AUTOEXEC.BAT and REBOOT.BAT taken off the copy, and VER is typed. Kernels:
  C20  Philips NMS 8250 + openMSX's msxdos2 cartridge (kernel 2.20)
  ST   Panasonic FS-A1ST (turbo R, built in)
  GT   Panasonic FS-A1GT (turbo R, built in)
Black box: the text screen only, and of it only the rows that name a version or an error or show the prompt; the
other rows are counted. Images are never named in the output.

    python3 -u probes/dos/dos2_ver.py DIR [DIR ...] [--on C20,ST,GT] [--bare [--rows]]

--bare takes every file but the two system files off the copy (a disk whose own files start something else). The
kernels run side by side: every wait is in the machine's own time, so the load does not change an answer.
--base DIR boots each pair behind the boot sector of DIR's first DOS 2 image instead of its own disk's (that
image's files are taken off the copy, its FAT emptied, the pair copied on, image to image).
--rows shows every screen row: with --bare all of it is the system files' own output.
"""
import glob
import os
import re
import signal
import subprocess
import sys
import time
from concurrent.futures import ThreadPoolExecutor

REPO = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path.insert(0, os.path.join(REPO, "probes", "lib"))
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import dos_capture as DC  # noqa: E402
import omsx_preflight  # noqa: E402
import probe_tmp  # noqa: E402
from absbuf_probe import OMSX, screen_text  # noqa: E402

KERNELS = {
    "C20": ["-machine", "Philips_NMS_8250", "-ext", "msxdos2"],
    "ST": ["-machine", "Panasonic_FS-A1ST"],
    "GT": ["-machine", "Panasonic_FS-A1GT"],
}
SHOW = re.compile(r"version|copyright|wrong|error|insert|not found|^\s*[A-H]:?.*>", re.I)


def pairs(dirs):
    out = {}
    for d in dirs:
        for p in sorted(glob.glob(os.path.join(os.path.expanduser(d), "**", "*"), recursive=True)):
            if not (os.path.isfile(p) and p.lower().endswith((".dsk", ".di2")) and os.path.getsize(p) <= 737280):
                continue
            try:
                img = open(p, "rb").read()
                e = {x["name"]: x["sha1"] for x in DC.disk_contents(img)["entries"]}
            except Exception:
                continue
            if "MSXDOS2.SYS" in e or "COMMAND2.COM" in e:
                out.setdefault((e.get("MSXDOS2.SYS"), e.get("COMMAND2.COM")), img)
    return out


def without_batches(img, bare=False):
    img = bytearray(img)
    p = DC.bpb(bytes(img))
    for i in range(p["root_entries"]):
        o = p["root_off"] + 32 * i
        name = bytes(img[o:o + 11])
        if name[0] == 0:
            break
        if name in (b"AUTOEXECBAT", b"REBOOT  BAT") or (bare and name not in (b"MSXDOS2 SYS", b"COMMAND2COM")):
            img[o] = 0xE5
    return bytes(img)


def rebased(base, img):
    b = bytearray(base)
    p = DC.bpb(bytes(b))
    size = p["sectors_per_fat"] * p["bytes_per_sector"]
    for f in range((p["root_off"] - p["fat_off"]) // size):
        o = p["fat_off"] + f * size
        b[o + 3:o + size] = bytes(size - 3)
    b[p["root_off"]:p["root_off"] + 32 * p["root_entries"]] = bytes(32 * p["root_entries"])
    for name in ("MSXDOS2.SYS", "COMMAND2.COM"):
        DC.copy_file(img, b, name)
    return bytes(b)


def boot(kernel, img, n, bare):
    out, dsk, script = (probe_tmp.tmp(f"dos2ver_{kernel}_{n}.{x}") for x in ("txt", "dsk", "tcl"))
    open(dsk, "wb").write(without_batches(img, bare))
    if os.path.exists(out):
        os.unlink(out)
    open(script, "w").write("\n".join([
        "set throttle off", DC.tcl_prelude(own=[]),
        f"proc shot {{tag}} {{ set f [open {{{out}}} a]; puts $f \"$tag [cap::screen]\"; close $f }}",
        "after time 45 { shot BOOT; type \"VER\\r\" }",
        "after time 55 { shot VER; exit }", ""]))
    proc = subprocess.Popen(omsx_preflight.guarded(
        [OMSX] + KERNELS[kernel] + ["-diska", dsk, "-command", "set renderer none; set sound_driver null",
                                    "-script", script]),
        stdout=subprocess.DEVNULL, stderr=subprocess.PIPE, start_new_session=True)
    end = time.time() + 180
    while proc.poll() is None and time.time() < end:
        time.sleep(0.5)
    if proc.poll() is None:
        os.killpg(os.getpgid(proc.pid), signal.SIGTERM)
    if not os.path.exists(out):
        return None, proc.stderr.read().decode(errors="replace")[-300:]
    return [(l.split(" ", 1)[0], screen_text(l.split(" ", 1)[1])) for l in open(out).read().splitlines()], ""


def main():
    a = sys.argv[1:]
    on = a[a.index("--on") + 1].split(",") if "--on" in a else list(KERNELS)
    base = next(iter(pairs([a[a.index("--base") + 1]]).values())) if "--base" in a else None
    dirs = [x for i, x in enumerate(a) if not x.startswith("--") and (i == 0 or a[i - 1] not in ("--on", "--base"))]
    for n, ((s, c), img) in enumerate(pairs(dirs).items()):
        print(f"\n#### MSXDOS2.SYS {(s or 'none')[:8]} + COMMAND2.COM {(c or 'none')[:8]}")
        img = rebased(base, img) if base else img
        with ThreadPoolExecutor(len(on)) as ex:
            got = list(ex.map(lambda k: boot(k, img, n, "--bare" in a), on))
        for k, (shots, err) in zip(on, got):
            print(f"-- {k}" + ("" if shots else f": NO READING {err}"))
            for tag, rows in shots or []:
                hit = [r for r in rows if "--rows" in a or SHOW.search(r)]
                print(f"   {tag}: {len(rows) - len(hit)} other rows")
                for r in hit:
                    print(f"   |{r}")


if __name__ == "__main__":
    main()
