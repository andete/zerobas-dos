#!/usr/bin/env bash
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
#
# M1 slice 4 (cmd_more): Microsoft's routes for the character functions bdosmap leaves out because they wait --
# 07h, 08h, 0Ah, 04h, 03h, 05h (probes/dos/conmap.asm types its input ahead; 05h last, it waits for a printer) --
# and its Ctrl-C handler's calls and own writes in order (ctlc.asm, KW: addresses from the disk ROM's RAM up, never
# a value). bdosmap_probe --com, ruling 2026-12-03: targets and registers on an external interface.
#   bash probes/dos/runs/m1_conmap.sh [machines]        default CF HB M2
# Output as committed: scratchpad/conmap_20261215.out
set -u
cd "$(dirname "$0")/../../.."
NOISE="IX=0038|7900|DDA9|DE92|DF07|DE4F|53A8|00B7|00A2|009C|009F|DE96|hooks|page0 FFFF"
for m in ${@:-CF HB M2}; do
  echo "######## conmap.asm ($m)"
  python3 -u probes/dos/bdosmap_probe.py --com conmap.asm $m 2>&1 | grep -E "^   row|^          kernel" | cut -c1-200
  echo "######## ctlc.asm, in order ($m)"
  ZB_CALLS_IN_ORDER=1 python3 -u probes/dos/bdosmap_probe.py --com ctlc.asm $m 2>&1 \
    | sed -n '/calls in order/,/in order (row 1/p' | grep -vE "$NOISE" | head -${LINES_OUT:-30} | cut -c1-160
done
