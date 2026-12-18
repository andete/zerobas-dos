#!/usr/bin/env bash
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
#
# M4 / D-P0CORPUS: every register $0005 gives back for a function past MSX-DOS 1's table (m4_fn6f.asm), under
# Microsoft's pair and both ours.
#   bash probes/dos/runs/m4_fn6f.sh            machines: M4_MACHINES (default CF M2)
# Output as committed: scratchpad/m4_fn6f_20261218.out
set -u
cd "$(dirname "$0")/../../.."
T="${ZEROBAS_DOS_TMP:-/tmp/zerobas-dos}/m4_fn6f"; rm -rf $T; mkdir -p $T/both
make -s dos > /dev/null || exit 1
cp build/MSXDOS.SYS build/COMMAND.COM $T/both/
pasmo probes/dos/runs/m4_fn6f.asm $T/fn.com || exit 1
printf 'F:FN6F.COM=%s\nQ:FN6F\nS:\n' "$(xxd -p $T/fn.com | tr -d '\n')" > $T/s.txt
for m in ${M4_MACHINES:-CF M2}; do
  for who in microsoft ours; do
    sub=""; [ $who = ours ] && sub="--subject $T/both"
    python3 -u probes/dos/session_probe.py $m $sub --rows 8 --script $T/s.txt > $T/${m}_$who.log 2>&1
    echo "######## $m, $who"
    awk '/^-- step/{s=$0; n=0; delete l} /^   \|/{l[n++]=$0} END{print s; for(i=0;i<n;i++) print l[i]}' $T/${m}_$who.log \
      | grep -E "^--|^   \|  (6F|31|FF|0C) "
  done
done
