#!/usr/bin/env bash
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
#
# M2 (2026-12-15): Microsoft's DIR gets the volume label from SFIRST (m2_volume), our programs' FCBs never do
# (m2_volume2, m2_sfattr: not the registers). Here SFIRST on the FCB COMMAND.COM parses for a program, untouched
# (probes/dos/sfvol3.asm), with its 36 bytes as handed over (the program's input): SFVOL3, SFVOL3 *.*, SFVOL3 A*.*,
# on m2_volume's V0 disk (the label in slot 0). Microsoft's pair, then our COMMAND.COM on Microsoft's MSXDOS.SYS.
# Prediction: the parsed FCB of *.* returns the label, and differs from ours in +12..+35.
# Result: the parsed FCBs are the same under both COMMAND.COMs, and SFIRST on them returns A.TXT: not the label.
# Output: scratchpad/m2_volume3_20261215.out
#   bash probes/dos/runs/m2_volume3.sh [machine]          default CF
set -u
cd "$(dirname "$0")/../../.."
make -s dos > /dev/null || exit 1
T=${ZEROBAS_DOS_TMP:-/tmp/zerobas-dos}/m2_volume3; rm -rf $T; mkdir -p $T/sub; cp build/COMMAND.COM $T/sub/
(cd probes/dos && pasmo sfvol3.asm $T/SFVOL3.COM) || exit 1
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
fat12_add(img, "SFVOL3", "COM", open(T + "/SFVOL3.COM", "rb").read())
open(T + "/V0.dsk", "wb").write(img)
P
printf 'D:file=%s\nT:SFVOL3\nT:SFVOL3 *.*\nT:SFVOL3 A*.*\nT:SFVOL3 ????????.???\n' $T/V0.dsk > $T/script.txt
for who in microsoft ours; do
  echo "######## $who"
  sub=(); [ $who = ours ] && sub=(--subject $T/sub)
  python3 -u probes/dos/session_probe.py ${1:-CF} --rows 14 ${sub[@]+"${sub[@]}"} --script $T/script.txt \
      --record $T/$who.json > $T/$who.log 2>&1
  python3 -c "
import json,sys; a=list(json.load(open(sys.argv[1]))['machines'].values())[0]
for s,t in zip(a['steps'],a['stream']):
    if s['step'].startswith('T:'): print(s['step']); print('  '+t.split('{0D}',1)[1].replace('{0D}{0A}','\n  '))" $T/$who.json
done
