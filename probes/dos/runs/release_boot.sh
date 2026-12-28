#!/usr/bin/env bash
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
#
# The release disks boot (make release, tools/make_release.py): the 720 KB one and, since 2026-12-19, the 360 KB
# single-sided one. First: each release .dsk is, byte for byte apart from the two entries' date and time, the disk
# the session probe builds from the same blank base (zerobas's cb_formatted disk; for 360 KB make_release's
# single_sided() of it) with both files ours, by the same two fat12_add calls in the same order -- so the runs below
# boot the release's layout. Then that disk on the CF-3300, the VG-8020 + HBD-F1, the NMS 8250, the NMS 8255 and
# C-BIOS (0.35 since 2026-12-20) + zerobas's disk ROM: the date prompt answered (no-op where the clock skips it), DIR, MODE 40, DIR.
# Our own files only; no DOSDISK.
#   make release && bash probes/dos/runs/release_boot.sh
# Output as committed: evidence/release_boot_20261216.out (720 KB only), evidence/release_boot_20261219.out,
#                      evidence/release_boot_20261220.out (1.0), evidence/release_boot101_20261220.out (1.0.1),
#                      evidence/release_boot11_20261227.out (1.1), evidence/release_boot111_20261228.out (1.1.1)
set -u
cd "$(dirname "$0")/../../.."
T="${ZEROBAS_DOS_TMP:-/tmp/zerobas-dos}/release_boot"
mkdir -p "$T"
printf 'S:\nK:\\r\nP:\nT:DIR\nT:MODE 40\nT:DIR\n' > $T/st.txt
for size in 720k 360k; do
  python3 - "$size" "$T" <<'PYEOF'
import glob, gzip, os, struct, sys
sys.path.insert(0, "probes/dos"); sys.path.insert(0, "tools")
from disk_probe_bdos import fat12_add
from make_release import single_sided, NAME
size, t = sys.argv[1], sys.argv[2]
rel = open(f"build/release/{NAME}-{size}.dsk", "rb").read()   # this version's, not an older one left in build/
base = bytearray(gzip.open("tests/base/cb_formatted.dsk.gz").read())
base = base if size == "720k" else single_sided(base)
open(os.path.join(t, f"base_{size}.dsk"), "wb").write(base)     # the blank disk the runs below boot from
img = bytearray(base)
for n in ("MSXDOS.SYS", "COMMAND.COM"):
    fat12_add(img, *n.split("."), open(os.path.join("build", n), "rb").read())
diff = [i for i in range(len(img)) if img[i] != rel[i]]
root = (struct.unpack_from("<H", img, 14)[0] + img[16] * struct.unpack_from("<H", img, 22)[0]) * 512
stamps = {root + e * 32 + o for e in range(2) for o in range(22, 26)}
print(f"#### {size}: release disk vs the probe's disk on that blank base:", len(diff), "bytes differ,",
      "all in the two entries' date / time" if set(diff) <= stamps else "OUTSIDE the stamps: " + str(diff[:8]))
PYEOF
  for m in CF HB M2 M5 CB; do
    mkdir -p "$T/$size$m"
    ZEROBAS_DOS_TMP="$T/$size$m" python3 -u probes/dos/session_probe.py $m --subject build --base $T/base_$size.dsk --script $T/st.txt > $T/$size$m.log 2>&1 &        # the five side by side
  done
  wait
  for m in CF HB M2 M5 CB; do
    echo "######## $size $m"
    awk '/^-- step 5/{f=1} /^-- disk/{f=0} f' $T/$size$m.log | grep "^   |" | grep -v "^   |\s*$"
    grep -c "TIMEOUT" $T/$size$m.log | sed 's/^/timeouts: /'
  done
done
