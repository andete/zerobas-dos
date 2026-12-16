#!/usr/bin/env bash
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
#
# M2 (2026-12-16): the FCB Microsoft's DIR passes to SFIRST (ruling 2026-12-16: the 37 bytes at DE, at the crossing,
# session_probe ZB_FCB=1). Its search returns the volume label, our probes' never do (m2_volume2-5). On m2_volume's
# V0-like disk of ours (label OURLABEL in slot 0, A.TXT, B.TXT): DIR, DIR *.*, DIR /W, DIR A*.*,
# with Microsoft's pair and with our COMMAND.COM.
# Prediction: a byte of +12..+36 differs from our all-'?' FCB.
# Result: Microsoft's DIR's FCB has the drive byte 80h (ours 00h); +1..+15 the same; the rest the second FCB's blanks.
# Output: scratchpad/m2_volfcb_20261216.out
#   bash probes/dos/runs/m2_volfcb.sh [machine]          default CF
set -u
cd "$(dirname "$0")/../../.."
make -s dos > /dev/null || exit 1
T=${ZEROBAS_DOS_TMP:-/tmp/zerobas-dos}/m2_volfcb; rm -rf $T; mkdir -p $T/sub; cp build/COMMAND.COM $T/sub/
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
open(T + "/V0.dsk", "wb").write(img)
P
printf 'D:file=%s\nT:DIR\nT:DIR *.*\nT:DIR /W\nT:DIR A*.*\n' $T/V0.dsk > $T/script.txt
for who in microsoft ours; do
  echo "######## $who"
  sub=(); [ $who = ours ] && sub=(--subject $T/sub)
  ZB_CALLS=1 ZB_FCB=1 python3 -u probes/dos/session_probe.py ${1:-CF} --rows 12 ${sub[@]+"${sub[@]}"} --script $T/script.txt \
      > $T/$who.log 2>&1
  grep -E "^-- step|FCB=" $T/$who.log | sed 's/^CL t=[0-9.]* //' | grep -B1 "FCB=[0-9A-F]" | grep -v "^--$"
done
