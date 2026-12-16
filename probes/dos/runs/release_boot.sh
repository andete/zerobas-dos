#!/usr/bin/env bash
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
#
# The release disk boots (make release, tools/make_release.py). First: the release's .dsk is, byte for byte apart
# from the two entries' date and time, the disk the session probe builds with --base cb and both files ours (the
# same base, the same two fat12_add calls in the same order) -- so the runs below boot the release's layout. Then
# that disk on the CF-3300, the VG-8020 + HBD-F1, the NMS 8250, the NMS 8255 and C-BIOS 0.34 + zerobas's disk ROM:
# the date prompt answered (no-op where the clock skips it), DIR, MODE 40, DIR. Our own files only; no DOSDISK.
#   make release && bash probes/dos/runs/release_boot.sh
# Output as committed: scratchpad/release_boot_20261216.out
set -u
cd "$(dirname "$0")/../../.."
T="${ZEROBAS_DOS_TMP:-/tmp/zerobas-dos}/release_boot"
mkdir -p "$T"
python3 - <<'EOF'
import glob, os, struct, sys
sys.path.insert(0, "probes/dos")
from session_probe import base_image
from disk_probe_bdos import fat12_add
rel = open(glob.glob("build/release/zerobas-dos-msxdos1-*.dsk")[0], "rb").read()
img = base_image("cb")
for n in ("MSXDOS.SYS", "COMMAND.COM"):
    fat12_add(img, *n.split("."), open(os.path.join("build", n), "rb").read())
diff = [i for i in range(len(img)) if img[i] != rel[i]]
root = (struct.unpack_from("<H", img, 14)[0] + img[16] * struct.unpack_from("<H", img, 22)[0]) * 512
stamps = {root + e * 32 + o for e in range(2) for o in range(22, 26)}
print("release disk vs the probe's --base cb disk:", len(diff), "bytes differ,",
      "all in the two entries' date / time" if set(diff) <= stamps else "OUTSIDE the stamps: " + str(diff[:8]))
EOF
printf 'S:\nK:\\r\nP:\nT:DIR\nT:MODE 40\nT:DIR\n' > $T/st.txt
for m in CF HB M2 M5 CB; do
  python3 -u probes/dos/session_probe.py $m --subject build --base cb --script $T/st.txt > $T/$m.log 2>&1
  echo "######## $m"
  awk '/^-- step 5/{f=1} /^-- disk/{f=0} f' $T/$m.log | grep "^   |" | grep -v "^   |\s*$"
  grep -c "TIMEOUT" $T/$m.log | sed 's/^/timeouts: /'
done
