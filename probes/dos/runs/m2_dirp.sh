#!/usr/bin/env bash
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
#
# M2 slice 1: DIR /P on the CF-3300 under our COMMAND.COM (Microsoft's MSXDOS.SYS): before the pause our screen held
# rows 1-12 only (cmd_dir step 9), Microsoft's a full screen. Snapshots every 0.5 s during the listing, ours and
# Microsoft's. Output: scratchpad/m2_dirp_20261215.out
#   bash probes/dos/runs/m2_dirp.sh [machine]          default CF
set -u
cd "$(dirname "$0")/../../.."
make -s dos > /dev/null || exit 1
T=${ZEROBAS_DOS_TMP:-/tmp/zerobas-dos}/m2_dirp; rm -rf $T; mkdir -p $T/sub; cp build/COMMAND.COM $T/sub/
printf 'T:DIR T1.TXT\nK:DIR /P\\r\nW:0.5\nW:0.5\nW:0.5\nW:0.5\nW:0.5\nW:0.5\nS:\n' > $T/script.txt
for who in microsoft ours; do
  echo "######## $who"
  sub=(); [ $who = ours ] && sub=(--subject $T/sub)
  python3 -u probes/dos/session_probe.py ${1:-CF} --rows 24 ${sub[@]+"${sub[@]}"} --script $T/script.txt > $T/$who.log 2>&1
  awk '/^-- step [1-9]/{print; n=0; next} /^   \|/{n++; if (n<=3 || n>=22) print}' $T/$who.log
done
# every CONOUT / STROUT of ours during DIR /P (ZB_CALLS): control characters other than CR and LF
echo "######## ours, CONOUT's control characters"
ZB_CALLS=1 python3 -u probes/dos/session_probe.py ${1:-CF} --rows 4 --subject $T/sub --script $T/script.txt > $T/calls.log 2>&1
grep "^CL" $T/calls.log | awk '{c=$4; e=substr($5,6,2)} c=="C=02" && e < "20" && e != "0D" && e != "0A" {print} c=="C=09" {n9++} END {print "STROUT calls:", n9}' | head -20
