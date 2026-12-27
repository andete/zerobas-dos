#!/usr/bin/env python3
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
r"""kmodeboot_probe -- what KMODE /S does to a disk, and what the machine does when it starts from that disk.

    . env; python3 -u probes/dos/kmodeboot_probe.py [--on ST,GT,C20] [CASE ...]

Two starts per case: the first runs KMODE on a copy of the disk; the second starts the machine from what that left, and asks
the kanji driver for its mode through the extended BIOS (kanjibio.asm). The original KMODE is a black box: its boot sector is
compared by hash only, plus the disk parameters (BPB) and the numbers of the sectors that changed. No byte of it is shown.
$DOS2SUBJECT: files of ours in the originals' place.

--marks: case 0 with a test copy of OUR KMODE whose boot code prints R when the driver's CALL KANJI routine comes back to it and N
when H.NEWS is reached instead ($DOS2SUBJECT must be set; its KMODE.COM is replaced in a copy of the folder). Marks of ours only: no address
in a ROM is looked at."""
import hashlib
import os
import shutil
import subprocess
import sys

import dos2_lib as L
import session2_probe as S2
from dos2_lib import DC

OTHER = {"noid": ["noid"]}                        # disk_damage.py: as MSX-DOS 1 leaves the disk; KMODE runs from the RAM disk there
CASES = {                                          # the command lines before the second start
    "none": [], "0": ["KMODE 0 /S"], "1": ["KMODE 1 /S"], "2": ["KMODE 2 /S"], "3": ["KMODE 3 /S A:"], "s": ["KMODE /S"],
    "off": ["KMODE OFF /S"], "0off": ["KMODE 0 /S", "KMODE OFF /S"], "2s": ["KMODE 2 /S", "KMODE /S"], "noid": ["KMODE 0 /S"],
}


def script(name, steps, files=(), tools=(), image=None, other=()):
    return {"name": name, "lines": [], "files": list(files), "filesb": [], "damage": [], "other": list(other), "tools": list(tools),
            "steps": steps, "on": None, "image": image}


def one(case, kernel, kbio):
    steps = ["T:MODE 80"]
    if case in OTHER:
        steps += ["T:RAMDISK 32", "T:COPY KMODE.COM H:", "T:H:", "D:blank"]
    for line in CASES[case]:
        line += " A:" if case in OTHER else ""
        steps += ["Q:" + line, "W:3", "K: ", "W:4", "P:"]
    first, said = S2.session(script(f"kb1{case}", steps, [f"KBIO.COM={kbio}"], ["KMODE.COM"], other=OTHER.get(case, ())), kernel)
    tmp = lambda n, x: L.probe_tmp.tmp(f"s2_{n}_{kernel}.{x}")  # noqa: E731
    before, after = (open(tmp(f"kb1{case}", x), "rb").read() for x in ("dsk.fresh", "dsk"))
    if case in OTHER:                              # the second disk: as made here, and as KMODE left it
        after = open(tmp(f"kb1{case}", "dsk.blank"), "rb").read()
        before = bytearray(before)
        S2.DD.apply(before, OTHER[case])
    changed = [n for n in range(len(before) // 512) if before[n * 512:n * 512 + 512] != after[n * 512:n * 512 + 512]]
    bpb = lambda d: {k: v for k, v in DC.bpb(d).items() if not k.endswith("_off")}  # noqa: E731
    has = lambda d: d[0x20:0x26] == b"VOL_ID"  # noqa: E731
    vid = ("none before, " if not has(before) else "") + (
        "none" if not has(after) else "the same" if before[0x27:0x2B] == after[0x27:0x2B] else "a new one")
    second, said2 = S2.session(script(f"kb2{case}", ["W:12", "Q:KBIO", "Q:KBIO 0000 00FF", "Q:VER"], image=after), kernel)
    return (f"== {case} on {kernel}: sectors changed {changed}; boot sector {hashlib.sha256(after[:512]).hexdigest()[:10]}, "
            f"disk parameters {'the same' if bpb(before) == bpb(after) else 'CHANGED'}, volume id {vid}",
            first, second)


def marked():
    """a copy of $DOS2SUBJECT with the marking KMODE.COM; its path"""
    src = os.path.join(S2.REPO, "src", "tools2")
    s = open(os.path.join(src, "kmode.asm")).read()
    chput = "        ld a,'%s'\n        call 0A2h\n"
    for a, b in (("        call CALSLT\n", "        call CALSLT\n        push af\n" + chput % "R" + "        pop af\n"),
                 ("b_hook: ld sp,(B_SP)\n", "b_hook: ld sp,(B_SP)\n" + chput % "N"),
                 ("        ld de,KANJI*256+1       ; OFF: the driver is there, the mode off\n        jp EXTBIO\n", "        ret\n"),
                 ("        cp 'B'\n        scf\n        ret nz\n", "")):
        assert s.count(a) == 1, a                    # (without OFF and the header's second letter, for room)
        s = s.replace(a, b)
    folder = L.probe_tmp.tmp("kmarks")
    shutil.copytree(os.environ["DOS2SUBJECT"], folder, dirs_exist_ok=True)
    asm = os.path.join(folder, "kmarks.asm")
    open(asm, "w").write(s)
    subprocess.run(["pasmo", "-I", src, asm, os.path.join(folder, "KMODE.COM"), os.path.join(folder, "k.sym")], check=True, cwd=src)
    sym = {l.split()[0]: int(l.split()[2].rstrip("H"), 16) for l in open(os.path.join(folder, "k.sym")) if "EQU" in l}
    assert sym["bootend"] - sym["boot"] <= 0x100 - 0x30, "the marked boot code is too long"
    return folder


def main():
    argv = sys.argv[1:]
    if argv[:1] == ["--marks"]:
        os.environ["DOS2SUBJECT"] = marked()
        argv = argv[1:] + ["0"]
    kernels = ["ST", "GT", "C20"]
    if argv[:1] == ["--on"]:
        kernels, argv = argv[1].split(","), argv[2:]
    com = L.probe_tmp.tmp("kbio.com")
    subprocess.run(["pasmo", "probes/dos/kanjibio.asm", com], check=True, cwd=S2.REPO)
    kbio = open(com, "rb").read().hex()
    from concurrent.futures import ThreadPoolExecutor
    with ThreadPoolExecutor(6) as ex:
        for head, first, second in ex.map(lambda ck: one(*ck, kbio), [(c, k) for c in argv or CASES for k in kernels]):
            print(head)
            for ans, what in ((first, "KMODE"), (second, "the start after it")):
                late = [s["step"] for s in ans["steps"] if s["timeout"]]
                print(f"  {what}{': TIMEOUT at ' + str(late) if late else ''}")
                for s, t in zip(ans["steps"], ans["stream"]):
                    if t.strip():
                        print(f"   {s['step']}: {S2.SP.show(t) if hasattr(S2.SP, 'show') else t.encode('latin-1')!r}")


if __name__ == "__main__":
    main()
