#!/usr/bin/env python3
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
"""cbios_machine -- an openMSX machine of our own from a C-BIOS release tag: C-BIOS's own disk machine, as openMSX
users get it, that no C-BIOS or zerobas build rewrites.

From C-BIOS 0.34 on, cbios_disk.rom is zerobas's disk ROM (pinned to a zerobas tag; 0.34: cbios-disk-rom-4, 0.35: cbios-disk-rom-7). This
clones C-BIOS at TAG into the temp root (read from the local repository; its working tree is never touched), runs
`make` there (pasmo only), and writes the tag's configs/openMSX/<CONFIG>.xml as machine CBDOS_<tag> with copies of
every ROM it names beside it (the config's relative names point at the copies).

    python3 -u probes/dos/cbios_machine.py v0.35 [C-BIOS_MSX1_EU_DISK]    # prints the machine name
"""
import hashlib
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

CBIOS = os.environ.get("CBIOS_REPO") or os.path.join(os.path.dirname(REPO), "cbios")   # CI: a clone of github.com/cbios/cbios


def run(cmd, cwd, timeout=900):
    p = subprocess.run(cmd, cwd=cwd, capture_output=True, text=True, timeout=timeout)
    if p.returncode:
        raise SystemExit(f"{' '.join(cmd)} failed:\n{p.stdout[-800:]}\n{p.stderr[-800:]}")
    return p.stdout


def main():
    tag = sys.argv[1] if len(sys.argv) > 1 else "v0.35"
    config = sys.argv[2] if len(sys.argv) > 2 else "C-BIOS_MSX1_EU_DISK"
    full = run(["git", "rev-parse", tag + "^{commit}"], CBIOS).strip()
    if not run(["git", "tag", "--points-at", full], CBIOS).split():
        raise SystemExit(f"{tag} is not a tag")
    clone = probe_tmp.tmp(f"cbios-{tag}")
    run(["git", "clone", "-q", "--no-checkout", CBIOS, clone], probe_tmp.tmp(""))
    run(["git", "checkout", "-q", full], clone)
    run(["make"], clone)
    if run(["git", "status", "--short"], clone).strip():
        raise SystemExit("the build changed tracked files in the clone")
    cfg = open(os.path.join(clone, "configs", "openMSX", config + ".xml")).read()
    name = f"CBDOS_{tag.replace('.', '_')}"
    mdir = os.path.join(openmsx_paths.find_user_share(), "machines")
    romdir = os.path.join(mdir, name)
    os.makedirs(romdir, exist_ok=True)
    for f in sorted(set(re.findall(r"<filename>([^<]+)</filename>", cfg))):
        src = os.path.join(clone, "derived", "bin", os.path.basename(f))
        if not os.path.isfile(src):
            raise SystemExit(f"the config names {f}, which the build did not make")
        dst = os.path.join(romdir, os.path.basename(f))
        shutil.copy(src, dst)
        cfg = cfg.replace(f"<filename>{f}</filename>", f"<filename>{dst}</filename>")
    if os.path.realpath(clone) in cfg or clone in cfg:
        raise SystemExit("the config still names the clone")
    open(os.path.join(mdir, name + ".xml"), "w").write(cfg)
    disk = os.path.join(romdir, "cbios_disk.rom")
    sha = hashlib.sha256(open(disk, "rb").read()).hexdigest()[:16] if os.path.exists(disk) else "-"
    print(f"machine {name}: C-BIOS {tag} ({full[:9]}), {config}; cbios_disk.rom sha256 {sha}; ROMs in {romdir}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
