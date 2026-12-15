#!/usr/bin/env bash
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
#
# cmd_progenv on the CF-3300: the extra prompt Microsoft's shows after test A's Abort ("A>P", then "A>PROGENV 9") and
# ours does not. Every call into $0005 / $F37D (ZB_CALLS: the caller's C and DE only) from the Abort to the next E,
# under Microsoft's, then under ours (--subject build/). Output: scratchpad/m1_progenv_20261215.out
#   bash probes/dos/runs/m1_progenv.sh [machine]          default CF
set -u
cd "$(dirname "$0")/../../.."
make -s dos > /dev/null || exit 1
m=${1:-CF}
T=${ZEROBAS_DOS_TMP:-/tmp/zerobas-dos}/m1_progenv; mkdir -p $T/sub; cp build/MSXDOS.SYS $T/sub/
# the script up to test 9's E (step 52)
grep -v "^#" probes/dos/runs/cmd_progenv.txt | awk '!/^F:/{n++} n<=53' > $T/script.txt
for who in microsoft ours; do
  echo "######## $who ($m)"
  sub=(); [ $who = ours ] && sub=(--subject $T/sub)
  ZB_CALLS=1 python3 -u probes/dos/session_probe.py $m --rows 6 ${sub[@]+"${sub[@]}"} --script $T/script.txt > $T/$who.log 2>&1
  awk '/^-- step (4[4-9]|5[0-9]):/{f=1} f' $T/$who.log | grep -E "^-- step|^CL|^   \|" | uniq -c | sed 's/^ *1 /   /'
done
