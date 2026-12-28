#!/usr/bin/env python3
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
r"""harddisk_probe -- our MSX-DOS 2 files on a partition of a memory card or hard disk.

    DOS2SUBJECT=build python3 -u probes/dos/harddisk_probe.py [--ext NAME] [--machine NAME] [--size 15M] [--format nextor|dos2] [--sysname NAME]
        [--original TOOL,TOOL] [--kernel C20|ST|GT] [--pair original] [--letters | --drives]
    ... --kernel C20|ST|GT --compare ...    the original files, all of them, and ours: do the screens say the same?

openMSX makes the card image itself (diskmanipulator: a partition table and two partitions), with our files in the root of the first and nothing
else on it. The interface is an extension of openMSX with its own ROM (default: MegaFlashROM SCC+ SD, whose kernel is Nextor, run
as a black box: only screens are looked at). NAME may be the path of an extension .xml file. --original CHKDSK.COM,UNDEL.COM: these tools are the
originals ($DOS2TOOLS), copied on as they are and only run; else no file of ASCII's or Microsoft's is used.
--kernel: a machine of dos2_lib with ASCII's own kernel (then --ext ide --format dos2: Sunrise's own IDE BIOS). --pair original: MSXDOS2.SYS and
COMMAND2.COM are the originals ($DOS2SYS), copied on as they are and only run, with our tools; for comparing the screens;
--pair all: the tools too."""
import difflib
import os
import re
import shutil
import subprocess
import sys

import dos2_lib as L
import openmsx_paths
import session_probe as SP

FILES = ("MSXDOS2.SYS", "COMMAND2.COM", "XCOPY.COM", "XDIR.COM", "CHKDSK.COM", "DISKCOPY.COM", "FIXDISK.COM", "UNDEL.COM", "KMODE.COM")
STEPS = ["W:25", "S:", "Q:MODE 80", "Q:VER", "Q:DIR", "Q:VOL", "Q:CHKDSK", "Q:MD SUB", "Q:XCOPY X*.COM SUB", "Q:XDIR", "Q:COPY XDIR.COM Z.COM",
         "Q:DEL Z.COM", "Q:UNDEL Z.COM", "Q:DIR Z.COM", "Q:COPY *.COM SUB", "Q:CHKDSK", "Q:DIR | XDIR", "Q:DEL SUB", "K:Y", "Q:RD SUB", "Q:CHKDSK"]

DRIVES = ["W:25", "S:", "Q:MODE 80", "Q:MD B:\\SUB", "Q:XCOPY *.COM B:\\SUB", "Q:DIR B:\\SUB", "Q:CHKDSK B:", "Q:COPY X*.COM D:", "Q:XDIR D:", "Q:CHKDSK D:",
          "Q:XCOPY D:*.* B:", "Q:D:", "Q:DIR", "Q:DEL XDIR.COM", "Q:A:UNDEL", "Q:XDIR", "Q:B:", "Q:DIR", "Q:REN XDIR.COM Y.COM", "Q:DIR A:X*.*", "Q:A:"]
                                       # --drives: the second partition (B:) and the floppy (D: behind Sunrise's interface)
LETTERS = ["W:25", "S:", "Q:MODE 80"] + [s for d in "CDEFGH" for s in (f"Q:VOL {d}:", "K:A", "K:\\r")]           # --letters: which drives answer


def share_with(xml):
    """an openMSX data folder of our own: links to the user's, and one extension file more (a newer one than the installed openMSX has)"""
    user, own = openmsx_paths.find_user_share(), L.probe_tmp.tmp("hd_share")
    os.makedirs(os.path.join(own, "extensions"))
    for n in os.listdir(user):
        if n != "extensions":
            os.symlink(os.path.join(user, n), os.path.join(own, n))
    if os.path.isdir(os.path.join(user, "extensions")):
        for n in os.listdir(os.path.join(user, "extensions")):
            os.symlink(os.path.join(user, "extensions", n), os.path.join(own, "extensions", n))
    os.symlink(os.path.abspath(xml), os.path.join(own, "extensions", "zb_hdtest.xml"))
    os.environ["OPENMSX_USER_DATA"] = own
    return "zb_hdtest"



def same(rows):
    """the lines of a run without what must differ: whose files they are, their sizes and the totals that follow, the number in a pipe's name"""
    out, skip = [], False
    for r in rows:
        if skip and re.match(r"   \|  \w+$", r):             # the second row of a copyright line on a narrow screen
            skip = False
            continue
        skip = "Copyright (1990)" in r
        r = re.sub(r"Copyright .*|zerobas-dos, BSD-2-Clause", "(whose)", r)
        r = re.sub(r"PIPE\d{3}", "PIPE", re.sub(r"\d+:\d\d[ap]", "TIME", r))
        if re.search(r"\b(" + "|".join(f.split(".")[0] for f in FILES) + r"|Z)\s*[. ]COM\b|MSXDOS2\s*[. ]SYS", r):   # Z.COM: a copy of XDIR.COM
            r = re.sub(r"\s+\d{3,5}\b", " #", r)
        out.append(re.sub(r"\s*\b\d+K\b", " #K", r))
    return out


def compare():
    args = [a for a in sys.argv[1:] if a not in ("--compare", "--show")]
    runs = []
    for who in ("original", "ours"):
        env = dict(os.environ, ZEROBAS_DOS_TMP=f"{L.probe_tmp.ROOT}_{who}")
        runs.append(subprocess.Popen([sys.executable, "-u", __file__, *args, *(["--pair", "all"] if who == "original" else [])], env=env,
                                     stdout=subprocess.PIPE, text=True))
    w, g = (p.communicate()[0].splitlines() for p in runs)
    a, b = same(w), same(g)
    n = sum(r.startswith("-- ") for r in g)
    print(f"{' '.join(args)}: {n} steps, " + ("the same" if a == b and n else "DIFFERS") + ("" if not any("TIMEOUT" in r for r in w + g) else ", with TIMEOUT"))
    if a != b:
        print("\n".join(difflib.unified_diff(a, b, "original", "ours", lineterm="", n=3)))
    if "--show" in sys.argv:
        print("\n".join(g))
    return a != b


def main():
    global STEPS
    STEPS = LETTERS if "--letters" in sys.argv else DRIVES if "--drives" in sys.argv else STEPS
    opt = lambda n, d: sys.argv[sys.argv.index(n) + 1] if n in sys.argv else d  # noqa: E731
    ext, machine, size = opt("--ext", "MegaFlashROM_SCC+_SD"), opt("--machine", "Philips_NMS_8250"), opt("--size", "15M")
    ext = share_with(ext) if ext.endswith(".xml") else ext
    t = L.probe_tmp.tmp
    folder, card, out, dsk, tcl = (t("hd_" + x) for x in ("files", "card.dsk", "out.txt", "a.dsk", "run.tcl"))
    os.makedirs(folder, exist_ok=True)
    for n in FILES:
        open(os.path.join(folder, n), "wb").write(open(os.path.join(os.environ["DOS2SUBJECT"], n), "rb").read())
    for n in filter(None, opt("--original", "").split(",")):
        if n not in FILES[2:]:
            raise SystemExit(f"--original {n}: not one of the tools")
        shutil.copyfile(os.path.join(os.environ["DOS2TOOLS"], n), os.path.join(folder, n))
    if "--pair" in sys.argv:
        for n in FILES if opt("--pair", "") == "all" else FILES[:2]:
            shutil.copyfile(os.path.join(os.environ["DOS2SYS" if n in FILES[:2] else "DOS2TOOLS"], n), os.path.join(folder, n))
    if "--sysname" in sys.argv:                      # our MSXDOS2.SYS under another name as well
        open(os.path.join(folder, opt("--sysname", "")), "wb").write(open(os.path.join(folder, "MSXDOS2.SYS"), "rb").read())
    for p in (card, out):
        if os.path.exists(p):
            os.unlink(p)
    for x in ("", ".fresh", ".blank", ".ro"):
        open(dsk + x, "wb").write(SP.empty_disk())
    make = t("hd_make.tcl")
    open(make, "w").write(f"diskmanipulator create {{{card}}} -{opt('--format', 'nextor')} {size} {size}\nset ::hd_card {{{card}}}\nhda {{{card}}}\n"
                          + f"diskmanipulator import hda1 {{*}}[glob {{{folder}/*}}]\n")
    args, segs = L.KERNELS[opt("--kernel", "")] if "--kernel" in sys.argv else (["-machine", machine], 8)
    steps = SP.build(STEPS, out, dsk, clock=True, boot_wait=False, mapper=(L.TPA, segs))
    open(tcl, "w").write(open(make).read() + "reset\n" + steps)
    said = L.boot([*args, "-ext", ext], dsk, tcl, 400)
    n = 0
    for l in open(out, encoding="latin-1").read().splitlines() if os.path.exists(out) else []:
        if l.startswith("STEP"):
            head, scr = l.split(" SCREEN ", 1)
            i = int(head.split()[1])
            print(f"-- {STEPS[i] if i < len(STEPS) else 'end'}{' TIMEOUT' if 'TIMEOUT' in head else ''}")
            rows = [r.rstrip() for r in L.screen_text(scr) if r.strip()]       # only what stands behind this step's command
            cmd = STEPS[i][2:] if i < len(STEPS) and STEPS[i][:2] == "Q:" else None
            at = [k for k, r in enumerate(rows) if cmd and r.strip().endswith(">" + cmd)]
            print("\n".join(f"   |{r}" for r in rows[at[-1] + 1 if at else 0:]))
            n += 1
    if not n:
        print("no step ran; openMSX said:", str(said)[-1500:])


if __name__ == "__main__":
    sys.exit(compare() if "--compare" in sys.argv else main())
