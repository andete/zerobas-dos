#!/usr/bin/env bash
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
#
# M1 slice 4: cmd_copy's wildcard COPY copied one file under ours. Our own code traced (--trace) on cmd_copy's script:
# the BDOS calls COMMAND.COM's COPY makes, by function and DE (SFIRST 11h, FOPEN 0Fh, SNEXT 12h, the FCB block calls),
# the first 40 of them from the first wildcard COPY on -- SNEXT names the FCB SFIRST was given, with another FOPEN between.
#   bash probes/dos/runs/m1_snext.sh [machine]        default M2
# Output as committed: scratchpad/m1_snext_20261215.out
set -u
cd "$(dirname "$0")/../../.."
T="${ZEROBAS_DOS_TMP:-/tmp/zerobas-dos}/snext"; rm -rf $T; mkdir -p $T/s
make -s dos > /dev/null || exit 1
cp build/MSXDOS.SYS $T/s/
python3 -u probes/dos/session_probe.py ${1:-M2} --subject $T/s --trace build/msxdos.sym \
    --script probes/dos/runs/cmd_copy.txt > $T/log 2>&1
grep -E "^-- step|^TR BDOS C=(0F|10|11|12|13|16|1A|26|27) " $T/log | awk '/^-- step.*COPY .*\*/{p=1} p' | head -40
