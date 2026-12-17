#!/usr/bin/env bash
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
#
# M4: corpus programs call page 0's RST 08h (corpus_trace: 9a606d001a); ours installs nothing there. RST.COM
# (m4_rst.asm) calls $0008-$0028 (as RST 08h-28h) and RDSLT / WRSLT / ENASLT ($000C / $0014 / $0024) one per session, under Microsoft's pair and both ours: the registers that come back,
# where control comes back (B), or no line when it does not.
#   bash probes/dos/runs/m4_rst.sh            machines: M4_MACHINES (default CF M2)
# Output as committed: scratchpad/m4_rst_20261217.out
set -u
cd "$(dirname "$0")/../../.."
T="${ZEROBAS_DOS_TMP:-/tmp/zerobas-dos}/m4_rst"; rm -rf $T; mkdir -p $T/both
make -s dos > /dev/null || exit 1
cp build/MSXDOS.SYS build/COMMAND.COM $T/both/
pasmo probes/dos/runs/m4_rst.asm $T/rst.com || exit 1
HEX=$(xxd -p $T/rst.com | tr -d '\n')
for m in ${M4_MACHINES:-CF M2}; do
  for who in microsoft ours; do
    sub=""; [ $who = ours ] && sub="--subject $T/both"
    echo "######## $m, $who"
    for d in 1 2 3 4 5 6 7 8; do
      printf 'F:RST.COM=%s\nQ:RST %d\nS:\n' "$HEX" $d > $T/rst$d.txt
      python3 -u probes/dos/session_probe.py $m $sub --rows 6 --script $T/rst$d.txt > $T/${m}_${who}_$d.log 2>&1
      line=$(grep -E '^   \|  R [0-9A-F]{2} ' $T/${m}_${who}_$d.log | tail -1 | sed 's/^   |  //')
      echo "d=$d: ${line:-no line: control did not come back}"
    done
  done
done
