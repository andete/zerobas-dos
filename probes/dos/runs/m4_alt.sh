#!/usr/bin/env bash
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
#
# M4: a corpus program (a81ca47f78 / f4013fdb11) parts from Microsoft's with the main entry registers the same and
# memory to $BFFF filled alike: ALT.COM (m4_alt.asm), run bare twice, then with
# arguments X.Y, B: and Z:Q (an invalid drive), prints the main registers, the alternate registers, I and IFF2 at a program's
# entry, under Microsoft's pair and both ours, run twice in a row.
#   bash probes/dos/runs/m4_alt.sh            machines: M4_MACHINES (default CF HB M2)
# Output as committed: scratchpad/m4_alt_20261217.out
set -u
cd "$(dirname "$0")/../../.."
T="${ZEROBAS_DOS_TMP:-/tmp/zerobas-dos}/m4_alt"; rm -rf $T; mkdir -p $T/both
make -s dos > /dev/null || exit 1
cp build/MSXDOS.SYS build/COMMAND.COM $T/both/
pasmo probes/dos/runs/m4_alt.asm $T/alt.com || exit 1
HEX=$(xxd -p $T/alt.com | tr -d '\n')
printf 'F:ALT.COM=%s\nQ:ALT\nS:\nQ:ALT\nS:\nQ:ALT X.Y\nS:\nQ:ALT B:\nS:\nQ:ALT Z:Q\nS:\n' "$HEX" > $T/alt.txt
for m in ${M4_MACHINES:-CF HB M2}; do
  for who in microsoft ours; do
    sub=""; [ $who = ours ] && sub="--subject $T/both"
    echo "######## $m, $who"
    python3 -u probes/dos/session_probe.py $m $sub --rows 8 --script $T/alt.txt > $T/${m}_$who.log 2>&1
    grep -E '^   \|  [MX] ' $T/${m}_$who.log | sed 's/^   |  //' | awk '!seen[$0]++' || echo "no line"
  done
done
