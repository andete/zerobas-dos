#!/usr/bin/env bash
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
#
# 2026-12-18: under both ours, SLT.COM's group 2 (m4_slt.asm: RDSLT on pages 0 and 2) left the session probe seeing
# page 3 off its usual slot for more than 250 ms in a still-screen wait -- the wait's delay went negative and openMSX
# ended the session. A slot switch lasts microseconds, so either a slot routine of ours leaves page 3 switched, or the
# probe's reading is off. Per machine, pair and group (SLT g run after the first prompt, then a still screen and DIR):
# P3OFF lines (session_probe: page 3 off for 100 ms on end, the slot it shows and the one wanted), timeouts, the SLT
# lines, whether DIR answered. Registers at the crossing only; no PC.
#   bash probes/dos/runs/m4_p3off.sh       machines: M4_MACHINES (default "M2 CF HB"); groups: M4_GROUPS (1 2 3 4)
# Output as committed: scratchpad/m4_p3off_20261218.out
set -u
cd "$(dirname "$0")/../../.."
T="${ZEROBAS_DOS_TMP:-/tmp/zerobas-dos}/m4_p3off"; rm -rf $T; mkdir -p $T/both
make -s dos > /dev/null || exit 1
cp build/MSXDOS.SYS build/COMMAND.COM $T/both/
pasmo probes/dos/runs/m4_slt.asm $T/slt.com > /dev/null || exit 1
HEX=$(xxd -p $T/slt.com | tr -d '\n')
for m in ${M4_MACHINES:-M2 CF HB}; do
  for g in ${M4_GROUPS:-1 2 3 4}; do
    printf 'F:SLT.COM=%s\nP:\nQ:SLT %d\nS:\nT:DIR SLT.COM\n' "$HEX" $g > $T/s$g.txt
    for who in microsoft ours; do
      sub=""; [ $who = ours ] && sub="--subject $T/both"
      log=$T/${m}_${who}_$g.log
      python3 -u probes/dos/session_probe.py $m $sub --rows 24 --script $T/s$g.txt > $log 2>&1
      echo "######## $m, $who, group $g: steps $(grep -c '^-- step' $log), timeouts $(grep -c TIMEOUT $log)"
      grep -E "P3OFF|openMSX said" $log | cut -c1-160
      grep -E '^   \|  S[0-9A-F]{2} ' $log | sed 's/^   |  //' | awk '!seen[$0]++' | tr '\n' ';'; echo
      grep -E '^   \|  .*(bytes free|File not found)' $log | tail -1 || echo "   (no DIR answer)"
    done
  done
done
