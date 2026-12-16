#!/usr/bin/env bash
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
#
# D-M4RELOC 5: how far down MSX-DOS can go. Claims that move it 16-28 pages (m4_claim.sh, both pairs: base / end /
# prompt), then our stop past KMAX, its screen (our own message only): the NMS 8250 at N = 6600, the CF-3300 at 6700.
#   bash probes/dos/runs/m4_kmax.sh
# Output as committed: scratchpad/m4_kmax_20261216.out
set -u
cd "$(dirname "$0")/../../.."
M4_MACHINES=M2 M4_CLAIMS="4000 6000 6300 6600 6900 7000" bash probes/dos/runs/m4_claim.sh
M4_MACHINES=CF M4_CLAIMS="6400 6700 6950" bash probes/dos/runs/m4_claim.sh
T="${ZEROBAS_DOS_TMP:-/tmp/zerobas-dos}/m4_claim"
printf 'S:\n' > $T/st.txt
for mn in "M2 6600" "CF 6700"; do
  set -- $mn
  python3 -c "
b = bytearray(open('$T/claim.bin', 'rb').read()); b[0x10:0x12] = ($2).to_bytes(2, 'little')
open('$T/k.rom', 'wb').write(bytes(b) + bytes(16384 - len(b)))"
  ZB_CART=$T/k.rom python3 -u probes/dos/session_probe.py $1 --subject $T/both --script $T/st.txt > $T/kmax_$1.log 2>&1
  echo "######## $1 N=$2, ours: the screen's non-blank rows, then the last call"
  awk '/^-- step 0/{f=1} /^-- disk/{f=0} f' $T/kmax_$1.log | grep "^   |" | grep -v "^   |\s*$" | sort -u
  grep "^CL" $T/kmax_$1.log | tail -1 | cut -c1-60
done
