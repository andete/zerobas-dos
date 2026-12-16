#!/usr/bin/env bash
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
#
# M2 (2026-12-15): does Microsoft's bare DIR's first SFIRST return the disk's volume label? On the test disk (slot 0 a
# volume label) its SFIRST returns an entry DIR does not show, then SNEXT returns the first file; ours gets the first
# file from SFIRST (shell.md). Here on disks of ours, built host-side (our own BPB, no oracle byte): V0 with the
# label in slot 0, then A.TXT, B.TXT; V1 with A.TXT, the label, B.TXT; NV with no label. On each: DIR, DIR /W,
# DIR *.*, DIR ????????.???, and SFALL (probes/dos/sfall.asm: an all-'?' search's first entries). Microsoft's pair,
# then our COMMAND.COM; the calls and the stream per step.
# Prediction: Microsoft's SFIRST returns the label wherever it is and DIR skips it; on NV the first SFIRST is shown.
# Result: as predicted: on V0 and V1 Microsoft's DIR has one SNEXT more, where the label is; none on NV. Ours none.
# Output: scratchpad/m2_volume_20261215.out
#   bash probes/dos/runs/m2_volume.sh [machine]          default CF
set -u
cd "$(dirname "$0")/../../.."
make -s dos > /dev/null || exit 1
T=${ZEROBAS_DOS_TMP:-/tmp/zerobas-dos}/m2_volume; rm -rf $T; mkdir -p $T/sub; cp build/COMMAND.COM $T/sub/
(cd probes/dos && pasmo sfall.asm $T/SFALL.COM) || exit 1
python3 - $T <<'P'
import struct, sys
sys.path.insert(0, "probes/dos")
from disk_probe_bdos import fat12_add
T = sys.argv[1]
sfall = open(T + "/SFALL.COM", "rb").read()
def blank():
    img = bytearray(737280)
    img[0:3] = b"\xEB\xFE\x90"; img[3:11] = b"ZEROBAS "
    struct.pack_into("<HBHBHHBHHH", img, 11, 512, 2, 1, 2, 112, 1440, 0xF9, 3, 9, 2)
    for f in (512, 512 + 3 * 512):
        img[f:f + 3] = b"\xF9\xFF\xFF"
    return img
def label(img):
    root = 512 * 7
    k = next(i for i in range(112) if img[root + 32 * i] in (0, 0xE5))
    img[root + 32 * k:root + 32 * k + 32] = b"OURLABEL   " + bytes([0x28]) + bytes(20)
for name, order in (("V0", "LAB"), ("V1", "ALB"), ("NV", "AB")):
    img = blank()
    for c in order:
        if c == "L": label(img)
        else: fat12_add(img, c, "TXT", (c * 5 + "\r\n\x1a").encode())
    fat12_add(img, "SFALL", "COM", sfall)
    open(f"{T}/{name}.dsk", "wb").write(img)
P
{ echo "D:file=$T/V0.dsk"
  for d in V0 V1 NV; do
    echo "D:file=$T/$d.dsk"; echo "T:DIR"; echo "T:DIR /W"; echo "T:DIR *.*"; echo "T:DIR ????????.???"; echo "T:SFALL"
  done; } > $T/script.txt
for who in microsoft ours; do
  echo "######## $who"
  sub=(); [ $who = ours ] && sub=(--subject $T/sub)
  python3 -u probes/dos/session_probe.py ${1:-CF} --rows 12 ${sub[@]+"${sub[@]}"} --script $T/script.txt \
      --record $T/$who.json > $T/$who.log 2>&1
  python3 - $T/$who.json <<'P'
import json, sys
a = list(json.load(open(sys.argv[1]))["machines"].values())[0]
for i, s in enumerate(a["steps"]):
    if s["step"].startswith("T:"):
        print(f"{s['step']:22s} calls: {' '.join(a['calls'][i])[:110]}")
        print(f"{'':22s} stream: {a['stream'][i][:150]}")
    else:
        print(s["step"])
P
done
