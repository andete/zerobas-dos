#!/usr/bin/env python3
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
"""zb_machine -- an openMSX machine of our own, built from a PUSHED zerobas commit, that no zerobas session rewrites.

zerobas's `make repack-machine` reinstalls C-BIOS_MSX1_EU_REPACK_DISK many times a day, sometimes from a half-built
slice, so a run against it can meet any build. This clones zerobas at COMMIT into the temp root (the clone is read
from the local zerobas repository; its working tree is never touched), builds the three ROMs there, takes the
installer's own config (--dry-run), and writes it as machine ZBDOS_<commit> with copies of the ROMs beside it.

    python3 -u probes/dos/zb_machine.py 91afb407d          # prints the machine name
    python3 -u probes/dos/zb_machine.py cbios-disk-rom-4   # a tag: the machine is named after its commit
"""
import os
import re
import shutil
import subprocess
import sys

REPO = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path.insert(0, os.path.join(REPO, "probes", "lib"))
sys.path.insert(0, os.path.join(REPO, "tools"))
import probe_tmp  # noqa: E402
import openmsx_paths  # noqa: E402

ZEROBAS = os.environ.get("ZEROBAS_REPO") or os.path.join(os.path.dirname(REPO), "zerobas")   # a zerobas checkout beside this one
ROMS = ["build/zerobas-main-eu.rom", "build/disk.rom", "build/sub.rom"]


def run(cmd, cwd, timeout=600):
    p = subprocess.run(cmd, cwd=cwd, capture_output=True, text=True, timeout=timeout)
    if p.returncode:
        raise SystemExit(f"{' '.join(cmd)} failed:\n{p.stdout[-800:]}\n{p.stderr[-800:]}")
    return p.stdout


def main():
    commit = sys.argv[1] if len(sys.argv) > 1 else "origin/main"
    full = run(["git", "rev-parse", commit + "^{commit}"], ZEROBAS).strip()   # a tag names its commit, not itself
    pushed = run(["git", "branch", "-r", "--contains", full], ZEROBAS).strip()
    if not pushed:
        raise SystemExit(f"{full} is not on any remote branch: not a pushed commit")
    short = full[:9]
    clone = probe_tmp.tmp(f"zb-{short}")
    if not os.path.isdir(clone):
        run(["git", "clone", "-q", "--no-checkout", ZEROBAS, clone], probe_tmp.tmp(""))
        run(["git", "checkout", "-q", full], clone)
    run(["make"] + ROMS, clone)
    dirty = run(["git", "status", "--short"], clone).strip()
    if dirty:
        raise SystemExit(f"the build changed tracked files in the clone:\n{dirty}")
    name = f"ZBDOS_{short}"
    mdir = os.path.join(openmsx_paths.find_user_share(), "machines")
    romdir = os.path.join(mdir, name)
    os.makedirs(romdir, exist_ok=True)
    copies = []
    for r in ROMS:
        dst = os.path.join(romdir, os.path.basename(r))
        shutil.copy(os.path.join(clone, r), dst)
        copies.append(dst)
    cfg = run(["python3", "tools/install-repack-machine.py", "--merged", copies[0], "--disk-rom", copies[1],
               "--sub-rom", copies[2], "--dry-run"], clone)
    for c in copies:
        if c not in cfg:
            raise SystemExit(f"the config does not name {c}")
    # any other file the config names inside the clone (from cbios-disk-rom-4 on: the repacked logo ROM) is copied
    # beside the ROMs and the config pointed at the copy, so the machine never depends on the clone
    real = os.path.realpath(clone)                 # macOS: /tmp is /private/tmp, and the config may say either
    for m in sorted(set(re.findall(r"<filename>([^<]+)</filename>", cfg))):
        if os.path.realpath(m).startswith(real + os.sep):
            dst = os.path.join(romdir, os.path.basename(m))
            shutil.copy(m, dst)
            cfg = cfg.replace(m, dst)
    if clone in cfg or real in cfg:
        where = [l.strip()[:160] for l in cfg.splitlines() if clone in l or real in l]
        raise SystemExit("the config still names the clone:\n  " + "\n  ".join(where))
    open(os.path.join(mdir, name + ".xml"), "w").write(cfg)
    print(f"machine {name}: zerobas {full} (on {pushed.split()[0]}), ROMs in {romdir}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
