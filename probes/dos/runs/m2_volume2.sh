#!/usr/bin/env bash
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
#
# M2 (2026-12-15): which FCB makes an all-'?' SFIRST return the volume label (probes/dos/sfvol2.asm), on the disks
# of m2_volume.sh (V0: the label in slot 0). Prediction: bytes 16-27 as $005C's (the second FCB's blanks) do it.
# Then DIR with the registers at each SFIRST / SNEXT logged (ZB_REGS: the interface crossing, rulings 2026-12-03/14).
# Result: no variant returns the label (all start with A.TXT); DIR's SFIRST: DE = $005C, B = 08h, HL = 5800h, IX = F45Ch.
# Output: scratchpad/m2_volume2_20261215.out
#   bash probes/dos/runs/m2_volume2.sh [machine]          default CF
set -u
cd "$(dirname "$0")/../../.."
make -s dos > /dev/null || exit 1
T=${ZEROBAS_DOS_TMP:-/tmp/zerobas-dos}/m2_volume2; rm -rf $T; mkdir -p $T/sub; cp build/COMMAND.COM $T/sub/
(cd probes/dos && pasmo sfvol2.asm $T/SFVOL2.COM) || exit 1
python3 - $T <<'P'
import struct, sys
sys.path.insert(0, "probes/dos")
from disk_probe_bdos import fat12_add
T = sys.argv[1]
sfvol2 = open(T + "/SFVOL2.COM", "rb").read()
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
    fat12_add(img, "SFVOL2", "COM", sfvol2)
    open(f"{T}/{name}.dsk", "wb").write(img)
P
{ echo "D:file=$T/V0.dsk"
  echo "T:SFVOL2"; echo "T:DIR"; echo "D:file=$T/NV.dsk"; echo "T:SFVOL2"; echo "T:DIR"; } > $T/script.txt
for who in microsoft; do
  echo "######## $who"
  sub=(); [ $who = ours ] && sub=(--subject $T/sub)
  ZB_REGS=1 python3 -u probes/dos/session_probe.py ${1:-CF} --rows 12 ${sub[@]+"${sub[@]}"} --script $T/script.txt \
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
  # the registers at each SFIRST / SNEXT (the crossing): the DIRs' and SFVOL2's
  grep -E "C=1[12] " $T/$who.log | sed 's/^CL t=[0-9.]* //' | cut -c1-200 | uniq -c
done
