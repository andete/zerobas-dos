#!/usr/bin/env bash
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
#
# M1 slice 2: how long a reload takes -- CLOBBER (spoils the checksum, so the warm boot reloads COMMAND.COM) three
# times, each step's time from the session probe (T: waits for A>). Ours (build/) and Microsoft's, per machine.
#   bash probes/dos/runs/m1_loadtime.sh [machines]       LABEL=... names the build in the output
# Output as committed: scratchpad/m1_loadtime_20261215.out (CF-3300): ours 0.2-0.5 s slower per reload -- why
# cmd_reload_drive's step after the key waited too little for ours (now U:B>). Loading the file as one record instead
# of byte records was tried and left out: the attempt overflowed the resident part, and nothing showed it would help.
set -u
cd "$(dirname "$0")/../../.."
make -s dos || exit 1
T="${ZEROBAS_DOS_TMP:-/tmp/zerobas-dos}/loadtime"; rm -rf $T; mkdir -p $T; cp build/MSXDOS.SYS $T/
for who in ours microsoft; do
  sub=""; [ $who = ours ] && sub="--subject $T"
  echo "######## $who ${LABEL:-}"
  python3 -u probes/dos/session_probe.py ${@:-CF} $sub --rows 3 --steps \
    "F:CLOBBER.COM=2100003911C0FF19110002B7ED52444D2100023600545D130BEDB0C9" "P:" "T:REM" "T:CLOBBER" "T:CLOBBER" "T:CLOBBER" \
    2>&1 | grep -E "^=====|^-- step"
done
