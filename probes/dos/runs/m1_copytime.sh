#!/usr/bin/env bash
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
#
# cmd_copy on the NMS 8250 (the clock set at boot, CLOCK_TCL): when each step ran, and the time stamps COPY wrote,
# under Microsoft's and under ours -- are ours 2 s early because ours is faster, or because it stamps differently?
# Output: scratchpad/m1_copytime_20261215.out
#   bash probes/dos/runs/m1_copytime.sh [machine]          default M2
set -u
cd "$(dirname "$0")/../../.."
make -s dos > /dev/null || exit 1
m=${1:-M2}
T=${ZEROBAS_DOS_TMP:-/tmp/zerobas-dos}/m1_copytime; mkdir -p $T/sub; cp build/MSXDOS.SYS $T/sub/
for who in microsoft ours; do
  echo "######## $who ($m)"
  sub=(); [ $who = ours ] && sub=(--subject $T/sub)
  python3 -u probes/dos/session_probe.py $m --rows 3 ${sub[@]+"${sub[@]}"} --script probes/dos/runs/cmd_copy.txt > $T/$who.log 2>&1
  grep -E "^-- step [0-9]+:" $T/$who.log | head -9
  grep -E "^   C[2-4]\.(TXT|DAT) " $T/$who.log | sed 's/sha=.*//'
done
