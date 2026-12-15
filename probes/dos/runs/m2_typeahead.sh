#!/usr/bin/env bash
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
#
# M2 slice 3: keys typed while COPY runs. cmd_twodrive's "Q:A:" during COPY: Microsoft's lost the A: and kept the
# Enter, ours the opposite. A long copy (128 KB) on the CF-3300, DIR T1.TXT typed 0.5 s into it; Microsoft's and ours:
# the screens, and which BDOS functions each COMMAND.COM calls during the copy (ZB_CALLS: C only, counted).
# Output: scratchpad/m2_typeahead_20261215.out
#   bash probes/dos/runs/m2_typeahead.sh [machine]          default CF
set -u
cd "$(dirname "$0")/../../.."
make -s dos > /dev/null || exit 1
T=${ZEROBAS_DOS_TMP:-/tmp/zerobas-dos}/m2_typeahead; rm -rf $T; mkdir -p $T/sub; cp build/COMMAND.COM $T/sub/
printf 'T:DIR T1.TXT\nK:COPY MSXBUDIC.ROM X.ROM\\r\nW:0.5\nK:DIR T1.TXT\\r\nS:\nP:\nT:DIR X.ROM\n' > $T/script.txt
for who in microsoft ours; do
  echo "######## $who"
  sub=(); [ $who = ours ] && sub=(--subject $T/sub)
  ZB_CALLS=1 python3 -u probes/dos/session_probe.py ${1:-CF} --rows 8 ${sub[@]+"${sub[@]}"} --script $T/script.txt > $T/$who.log 2>&1
  awk '/^-- step [1-9]/{print} /^   \|/{print}' $T/$who.log | grep -v "^   |  *$" | tail -40
  echo "-- BDOS functions called from the COPY command line to the next prompt (C, count)"
  awk '/^CL/ && /C=0A/ {n++} /^CL/ && n==2 {print $4}' $T/$who.log | sort | uniq -c
done
