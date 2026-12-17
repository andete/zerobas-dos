#!/usr/bin/env bash
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
#
# M4 (D-P0CORPUS): which registers page 0's RDSLT / WRSLT / ENASLT give back, by what rule, under Microsoft's pair
# and both ours. SLT.COM (m4_slt.asm) runs one case group a session (1 RDSLT, 2 RDSLT on pages 0 / 2, 3 WRSLT,
# 4 ENASLT); its lines "Snn AF BC DE HL i A8" are printed per machine, side and group. Registers at the crossing only.
#   bash probes/dos/runs/m4_slt.sh            machines: M4_MACHINES (default CF HB M2); groups: M4_GROUPS (1 2 3 4)
# Output as committed: scratchpad/m4_slt_20261217.out
set -u
cd "$(dirname "$0")/../../.."
T="${ZEROBAS_DOS_TMP:-/tmp/zerobas-dos}/m4_slt"; rm -rf $T; mkdir -p $T/both
make -s dos > /dev/null || exit 1
cp build/MSXDOS.SYS build/COMMAND.COM $T/both/
pasmo probes/dos/runs/m4_slt.asm $T/slt.com || exit 1
HEX=$(xxd -p $T/slt.com | tr -d '\n')
for m in ${M4_MACHINES:-CF HB M2}; do
  for who in microsoft ours; do
    sub=""; [ $who = ours ] && sub="--subject $T/both"
    for g in ${M4_GROUPS:-1 2 3 4}; do
      echo "######## $m, $who, group $g"
      printf 'F:SLT.COM=%s\nQ:SLT %d\nS:\n' "$HEX" $g > $T/slt$g.txt
      python3 -u probes/dos/session_probe.py $m $sub --rows 24 --script $T/slt$g.txt > $T/${m}_${who}_$g.log 2>&1
      grep -E '^   \|  S[0-9A-F]{2} ' $T/${m}_${who}_$g.log | sed 's/^   |  //' | awk '!seen[$0]++' || echo "no line"
    done
  done
done
