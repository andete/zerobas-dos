#!/usr/bin/env bash
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
#
# M2 (2026-12-15): not the registers, not the FCB a program gets, not an extended FCB (m2_volume2-4). Microsoft's
# DIR's DMA is $D403 and the prompt's SELDSK FFh comes before it: probes/dos/sfvol5.asm searches with the DMA at
# $8003, $D403, $C003 and, last, at $8003 after a SELDSK FFh, on m2_volume's V0 disk, Microsoft's pair.
# Prediction: none returns the label (the DMA is only where the entry goes).
# Result: as predicted, every row starts with A.TXT.
# Output: scratchpad/m2_volume5_20261215.out
#   bash probes/dos/runs/m2_volume5.sh [machine]          default CF
set -u
cd "$(dirname "$0")/../../.."
make -s dos > /dev/null || exit 1
T=${ZEROBAS_DOS_TMP:-/tmp/zerobas-dos}/m2_volume5; rm -rf $T; mkdir -p $T/sub; cp build/COMMAND.COM $T/sub/
(cd probes/dos && pasmo sfvol5.asm $T/SFVOL5.COM) || exit 1
python3 - $T <<'P'
import struct, sys
sys.path.insert(0, "probes/dos")
from disk_probe_bdos import fat12_add
T = sys.argv[1]
img = bytearray(737280)
img[0:3] = b"\xEB\xFE\x90"; img[3:11] = b"ZEROBAS "
struct.pack_into("<HBHBHHBHHH", img, 11, 512, 2, 1, 2, 112, 1440, 0xF9, 3, 9, 2)
for f in (512, 512 + 3 * 512):
    img[f:f + 3] = b"\xF9\xFF\xFF"
img[512 * 7:512 * 7 + 32] = b"OURLABEL   " + bytes([0x28]) + bytes(20)
for c in "AB":
    fat12_add(img, c, "TXT", (c * 5 + "\r\n\x1a").encode())
fat12_add(img, "SFVOL5", "COM", open(T + "/SFVOL5.COM", "rb").read())
open(T + "/V0.dsk", "wb").write(img)
P
printf 'D:file=%s\nT:SFVOL5\n' $T/V0.dsk > $T/script.txt
for who in microsoft; do
  echo "######## $who"
  sub=(); [ $who = ours ] && sub=(--subject $T/sub)
  python3 -u probes/dos/session_probe.py ${1:-CF} --rows 14 ${sub[@]+"${sub[@]}"} --script $T/script.txt \
      --record $T/$who.json > $T/$who.log 2>&1
  python3 -c "
import json,sys; a=list(json.load(open(sys.argv[1]))['machines'].values())[0]
for s,t in zip(a['steps'],a['stream']):
    if s['step'].startswith('T:') and '{0D}' in t: print(s['step']); print('  '+t.split('{0D}',1)[1].replace('{0D}{0A}','\n  '))" $T/$who.json
done
