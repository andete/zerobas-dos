#!/usr/bin/env python3
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
"""Boot C-BIOS 0.34's disk machine (CB, zerobas's disk ROM) in an openMSX window from a disk with OUR MSXDOS.SYS and
COMMAND.COM on it -- nothing of Microsoft's: the blank disk zerobas's FORMAT wrote (tests/base/cb_formatted.dsk.gz) plus
build/MSXDOS.SYS and build/COMMAND.COM. To try it by hand; the window stays until closed.

  make dos && python3 -u probes/dos/runs/cb_desk.py [--shot SECONDS]

--shot N: also save a screenshot N emulated seconds after power-on (the path is printed). The disk and openMSX's
private home are in cb_desk under the temp root (probe_tmp.ROOT), written afresh each run: what you do on the
disk is lost at the next run. (Not the probes' per-run temp folder: that goes when this script exits, under openMSX.)
"""
import os
import subprocess
import sys

REPO = os.path.dirname(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))))
sys.path.insert(0, os.path.join(REPO, "probes", "lib"))
sys.path.insert(0, os.path.join(REPO, "probes", "dos"))
sys.path.insert(0, os.path.join(REPO, "tools"))
import omsx_preflight  # noqa: E402
import openmsx_paths  # noqa: E402
import probe_tmp  # noqa: E402
from disk_probe_bdos import fat12_add  # noqa: E402
from absbuf_probe import MACHINES, OMSX  # noqa: E402
from session_probe import base_image  # noqa: E402

img = base_image("cb")
for name in ("MSXDOS.SYS", "COMMAND.COM"):
    fat12_add(img, *name.split("."), open(os.path.join(REPO, "build", name), "rb").read())
D = os.path.join(probe_tmp.ROOT, "cb_desk")
os.makedirs(os.path.join(D, "home"), exist_ok=True)
os.environ["OPENMSX_HOME"] = os.path.join(D, "home")      # private_home keeps a home the caller set: so the
os.environ["OPENMSX_USER_DATA"] = openmsx_paths.find_user_share()   # installed machines and ROMs, as it would
dsk = os.path.join(D, "ours.dsk")
open(dsk, "wb").write(bytes(img))
cmd = [OMSX] + MACHINES["CB"] + ["-diska", dsk]
if "--shot" in sys.argv:
    shot = os.path.join(D, "screen.png")
    t = sys.argv[sys.argv.index("--shot") + 1]
    cmd += ["-command", f"after time {t} {{screenshot -raw {shot}}}"]
    print("screenshot:", shot)
print("disk:", dsk)
cmd = omsx_preflight.private_home(omsx_preflight.isolate(cmd))
subprocess.Popen(cmd, cwd=D, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, start_new_session=True)
