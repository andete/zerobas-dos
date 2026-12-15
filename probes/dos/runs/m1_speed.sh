#!/usr/bin/env bash
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
#
# M1 slice 3: console speed -- three DIRs (42 files each), each step's time from the session probe (T: waits for
# A>), under ours (build/) and Microsoft's MSXDOS.SYS, with Microsoft's COMMAND.COM. LABEL=... names the build.
#   bash probes/dos/runs/m1_speed.sh [machines]        default CF
# Output as committed: scratchpad/m1_speed_20261215.out
set -u
cd "$(dirname "$0")/../../.."
make -s dos || exit 1
T="${ZEROBAS_DOS_TMP:-/tmp/zerobas-dos}/speed"; rm -rf $T; mkdir -p $T; cp build/MSXDOS.SYS $T/
for who in ours microsoft; do
  sub=""; [ $who = ours ] && sub="--subject $T"
  echo "######## $who ${LABEL:-}"
  python3 -u probes/dos/session_probe.py ${@:-CF} $sub --rows 3 --steps "P:" "T:REM" "T:DIR" "T:DIR" "T:DIR" \
    2>&1 | grep -E "^=====|^-- step"
done
