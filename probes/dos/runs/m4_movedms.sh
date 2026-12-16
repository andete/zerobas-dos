#!/usr/bin/env bash
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
#
# D-M4RELOC: Microsoft's pair MOVED (the claiming cartridge, m4_claim.asm, N = M4_CLAIM, default 200: one page),
# judged against its own recorded answers unmoved -- what a move changes in Microsoft's behaviour, to tell from what
# it changes in ours (m4_movedset.sh). Same judge, same wording (Microsoft's own: no --wording).
#   bash probes/dos/runs/m4_movedms.sh SCRIPT ...      machines: M4_MACHINES (default "CF M2")
# Output as committed: scratchpad/m4_movedset_20261216.out (with m4_movedset.sh's)
set -u
cd "$(dirname "$0")/../../.."
T="${ZEROBAS_DOS_TMP:-/tmp/zerobas-dos}/m4_movedms"; rm -rf $T; mkdir -p $T
n=${M4_CLAIM:-200}
pasmo probes/dos/runs/m4_claim.asm $T/claim.bin > /dev/null || exit 1
python3 -c "
b = bytearray(open('$T/claim.bin', 'rb').read()); b[0x10:0x12] = ($n).to_bytes(2, 'little')
open('$T/c.rom', 'wb').write(bytes(b) + bytes(16384 - len(b)))"
for s in "$@"; do
  echo "######## $s (Microsoft's pair, claim $n)"
  ZB_CART=$T/c.rom python3 -u probes/dos/session_probe.py ${M4_MACHINES:-CF M2} --script probes/dos/runs/$s.txt \
    --record $T/$s.json > $T/$s.log 2>&1
  python3 tools/compare_recorded.py tests/recorded/$s.json $T/$s.json ${M4_MACHINES:-CF M2} 2>&1 | cut -c1-300
done
