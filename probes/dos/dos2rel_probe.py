#!/usr/bin/env python3
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
"""dos2rel_probe -- the MSX-DOS 2 release disk itself (make release), a copy of it, started and used.

    make release && python3 -u probes/dos/dos2rel_probe.py [--screens]

On the machines with an MSX-DOS 2 kernel (dos2_lib.KERNELS): it boots, every one of our tools runs, a deleted file comes back
(which needs the volume id in our boot sector), and the files are still the released ones afterwards. On machines without that
kernel: our boot sector says what is missing and a key leads to BASIC; after our KMODE /S it goes to BASIC at once. Only files of ours are on the disk.
"""
import glob
import hashlib
import os
import sys
from concurrent.futures import ThreadPoolExecutor

import dos2_lib as L
import session_probe as SP
from dos2_lib import DC

sys.path.insert(0, os.path.join(SP.REPO, "tools"))
from make_release import NAME2  # noqa: E402

REL = os.path.join(SP.REPO, "build", "release")
STEPS = ["P:", "T:MODE 80", "T:VER", "T:DIR", "T:CHKDSK", "T:MD SUB", "T:XCOPY FIXDISK.COM SUB", "T:XDIR", "T:COPY XDIR.COM Z.COM",
         "T:DEL Z.COM", "T:UNDEL Z.COM", "T:DIR Z.COM", "Q:HELP", "K: ", "K: ", "P:", "T:XDIR SUB", "T:KMODE",
         "Q:FIXDISK", "K: ", "T:VER", "Q:DISKCOPY A: B:", "W:1", "K: ", "W:60"]
SAYS = {"T:VER": "zerobas-dos", "T:DIR": "UNDEL", "T:CHKDSK": "free", "T:XCOPY FIXDISK.COM SUB": "FIXDISK", "T:XDIR": "SUB",
        "Q:HELP": "XCOPY *", "T:XDIR SUB": "FIXDISK", "T:KMODE": "Missing parameter",
        "Q:FIXDISK": "will only be able to boot", "Q:DISKCOPY A: B:": "disk"}
PLAIN = {"NMS 8250": ["-machine", "Philips_NMS_8250"], "CF-3300": ["-machine", "National_CF-3300"],
         "VG-8020": ["-machine", "Philips_VG_8020_HBDF1"]}


def go(tag, args, img, steps, **kw):
    out, dsk, tcl = (L.probe_tmp.tmp(f"rel2_{tag.replace(' ', '')}.{x}") for x in ("txt", "dsk", "tcl"))
    for p in (dsk, dsk + ".fresh", dsk + ".blank", dsk + ".ro"):
        if os.path.exists(p):
            os.chmod(p, 0o644)
        open(p, "wb").write(img)
    if os.path.exists(out):
        os.unlink(out)
    open(tcl, "w").write(SP.build(steps, out, dsk, **kw))
    L.boot(args, dsk, tcl, 240)
    got = []
    for l in open(out, encoding="latin-1").read().splitlines() if os.path.exists(out) else []:
        if l.startswith("STEP"):
            head, scr = l.split(" SCREEN ", 1)
            got.append((steps[int(head.split()[1])], "TIMEOUT" in head, L.screen_text(scr)))
    return got[:len(steps)], open(dsk, "rb").read()          # one more shot is taken at the very end


def files(img):
    return {e["path"]: e["sha256"] for e in DC.disk_tree(img)["entries"] if e.get("sha256")}


def kernel(k, img):
    args, segs = L.KERNELS[k]
    if k in L.TWO_DRIVES:
        b = L.probe_tmp.tmp("rel2_b.dsk")
        open(b, "wb").write(SP.empty_disk())
        args = args + ["-diskb", b]
    got, after = go(k, args, img, STEPS, clock=True, boot_wait=True, mapper=(L.TPA, segs))
    bad = [f"{s}: {'no prompt' if t else 'without ' + SAYS[s]}" for s, t, scr in got
           if t or SAYS.get(s, "") not in "\n".join(scr)]
    if len(got) < len(STEPS):
        bad.append(f"{len(got)} of {len(STEPS)} steps")
    was, now = files(img), files(after)
    bad += [f"{n} changed" for n in was if now.get(n) != was[n]]
    return k, bad, got


def plain(m, img):
    got, _ = go(m, PLAIN[m], img, ["W:20", "K: ", "W:6", "K:\\r", "W:15"], boot_wait=True)     # types nothing before the script
    said = ["\n".join(scr) for _, _, scr in got]
    bad = [] if len(said) == 5 else [f"{len(said)} of 5 steps"]
    bad += [w for w, i, t in (("no word of MSX-DOS 2", 0, "needs MSX-DOS 2"), ("does not wait for a key", 0, "for BASIC"), ("no BASIC", 4, "Ok")) if len(said) == 5 and t not in said[i]]
    return f"{m} without the kernel", bad, got


def kanji(img):
    """the disk after our KMODE 1 /S: the FS-A1ST starts from it, and a machine without an MSX-DOS 2 kernel goes to BASIC"""
    args, segs = L.KERNELS["ST"]
    _, after = go("km", args, img, ["P:", "Q:KMODE 1 /S", "W:2", "K: ", "W:4", "P:"], clock=True, boot_wait=True, mapper=(L.TPA, segs))
    bad = [] if after[:512] != img[:512] and after[512:] == img[512:] else ["not just the boot sector changed"]
    shots = []
    for m in PLAIN:
        got, _ = go("km" + m, PLAIN[m], after, ["W:20", "K:\\r", "W:15"], boot_wait=True)
        bad += [] if len(got) == 3 and "Ok" in "\n".join(got[2][2]) else [f"{m}: no BASIC"]
        shots += got
    return "the disk after KMODE 1 /S, without the kernel", bad, shots


def main():
    p = glob.glob(os.path.join(REL, f"{NAME2}-720k.dsk"))          # this version's, not an older one left there
    if len(p) != 1:
        raise SystemExit("one MSX-DOS 2 release disk in build/release, please: make release")
    img = open(p[0], "rb").read()
    SAYS["T:DIR Z.COM"] = next(str(e["size"]) for e in DC.disk_tree(img)["entries"] if e["path"] == "XDIR.COM")     # back whole
    print(f"the disk: sha256 {hashlib.sha256(img).hexdigest()[:16]}, {len(files(img))} files")
    with ThreadPoolExecutor(4) as ex:
        jobs = [ex.submit(kernel, k, img) for k in L.KERNELS] + [ex.submit(plain, m, img) for m in PLAIN] + [ex.submit(kanji, img)]
        res = [j.result() for j in jobs]
    for k, bad, got in res:
        print(f"{k}: {'works' if not bad else '; '.join(bad)}")
        if bad or "--screens" in sys.argv:
            for s, _, scr in got:
                print(f"  -- {s}")
                print("\n".join(f"     |{r}" for r in scr if r.strip()))
    return any(b for _, b, _ in res)


if __name__ == "__main__":
    sys.exit(main())
