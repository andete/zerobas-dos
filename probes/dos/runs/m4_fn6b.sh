#!/usr/bin/env bash
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
#
# M4: corpus program 3 (id 0396e87a00) hangs under ours on the NMS 8250 after calling 6Bh / 6Ch. FN.COM
# (m4_fn6b.asm) under Microsoft's pair and both ours: what those calls return, with SP in the TPA and at $DB95.
#   bash probes/dos/runs/m4_fn6b.sh            machines: M4_MACHINES (default CF M2)
# Output as committed: scratchpad/m4_fn6b_20261216.out
set -u
cd "$(dirname "$0")/../../.."
T="${ZEROBAS_DOS_TMP:-/tmp/zerobas-dos}/m4_fn6b"; rm -rf $T; mkdir -p $T/both
make -s dos > /dev/null || exit 1
cp build/MSXDOS.SYS build/COMMAND.COM $T/both/
pasmo probes/dos/runs/m4_fn6b.asm $T/fn.com || exit 1
[ "$(xxd -p $T/fn.com | tr -d '\n')" = "$(sed -n 's/^F:FN.COM=//p' probes/dos/runs/m4_fn6b.txt)" ] || { echo "m4_fn6b.asm and .txt differ"; exit 1; }
for m in ${M4_MACHINES:-CF M2}; do
  for who in microsoft ours; do
    sub=""; [ $who = ours ] && sub="--subject $T/both"
    python3 -u probes/dos/session_probe.py $m $sub --rows 8 --script probes/dos/runs/m4_fn6b.txt > $T/${m}_$who.log 2>&1
    echo "######## $m, $who"
    awk '/^-- step/{s=$0; n=0; delete l} /^   \|/{l[n++]=$0} END{print s; for(i=0;i<n;i++) print l[i]}' $T/${m}_$who.log \
      | grep -E "^--|^   \|  [TS] |A>FN"
  done
done
