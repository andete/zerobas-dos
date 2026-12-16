#!/usr/bin/env bash
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
#
# M2 (2026-12-16): Microsoft's DIR searches with the FCB's drive byte 80h (m2_volfcb). What does bit 7 return?
# probes/dos/sfattr.asm searches with the drive byte 00h, 80h, 81h; then Microsoft's DIR and DIR /W, and our
# COMMAND.COM's, on the same disk of ours (host-side, our own BPB): the label OURLABEL, then P.TXT (plain), H.TXT
# (hidden, 02h), S.TXT (system, 04h), R.TXT (read-only, 01h), SFATTR.COM.
# Prediction: 00h returns P, S?, R and SFATTR; 80h adds the label and the hidden file; Microsoft's DIR shows neither.
# Result: 00h returns P, R, SFATTR; 80h and 81h add the label, H and S, in directory order; Microsoft's DIR shows
# P, R, SFATTR, passing over the others with an SNEXT each. The attribute is at DMA +13 (+12 is 00h).
# Output: scratchpad/m2_sfattr_20261216.out
#   bash probes/dos/runs/m2_sfattr.sh [machines]          default CF M2
set -u
cd "$(dirname "$0")/../../.."
T=${ZEROBAS_DOS_TMP:-/tmp/zerobas-dos}/m2_sfattr; rm -rf $T; mkdir -p $T/sub; make -s dos > /dev/null || exit 1; cp build/COMMAND.COM $T/sub/
(cd probes/dos && pasmo sfattr.asm $T/SFATTR.COM) || exit 1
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
root = 512 * 7
img[root:root + 32] = b"OURLABEL   " + bytes([0x28]) + bytes(20)
for n, attr in (("P", 0), ("H", 2), ("S", 4), ("R", 1)):
    fat12_add(img, n, "TXT", (n * 5 + "\r\n\x1a").encode())
    k = next(i for i in range(112) if img[root + 32 * i:root + 32 * i + 1] == n.encode() and img[root + 32 * i + 8:root + 32 * i + 11] == b"TXT")
    img[root + 32 * k + 11] = attr
fat12_add(img, "SFATTR", "COM", open(T + "/SFATTR.COM", "rb").read())
open(T + "/A.dsk", "wb").write(img)
P
printf 'D:file=%s\nT:SFATTR\nT:DIR\nT:DIR /W\n' $T/A.dsk > $T/script.txt
for m in ${@:-CF M2}; do
 for who in microsoft ours; do
  echo "######## $m $who"
  sub=(); [ $who = ours ] && sub=(--subject $T/sub)
  python3 -u probes/dos/session_probe.py $m --rows 14 ${sub[@]+"${sub[@]}"} --script $T/script.txt \
      --record $T/$m$who.json > $T/$m$who.log 2>&1
  python3 -c "
import json,sys; a=list(json.load(open(sys.argv[1]))['machines'].values())[0]
for s,c,t in zip(a['steps'],a['calls'],a['stream']):
    if s['step'].startswith('T:') and '{0D}' in t:
        print(s['step'], ' calls:', ' '.join(c)); print('  '+t.replace('{0D}{0A}','\n  '))" $T/$m$who.json
 done
done
