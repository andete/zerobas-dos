#!/usr/bin/env bash
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
#
# M2 slice 1: SFIRST's DMA layout (probes/dos/sfdump.asm) under Microsoft's pair, on a machine with a clock (the file
# gets a date and time) and one without. Prediction: drive byte, name, attribute, then the directory entry's own
# layout (+23 time, +25 date, +27 cluster, +29 size: a 33-byte image, drive byte + 32-byte entry).
# Output: scratchpad/m2_sfdump_20261215.out
#   bash probes/dos/runs/m2_sfdump.sh [machines]          default M2 CF
set -u
cd "$(dirname "$0")/../../.."
T=${ZEROBAS_DOS_TMP:-/tmp/zerobas-dos}/m2_sfdump; mkdir -p $T
(cd probes/dos && pasmo sfdump.asm $T/SFDUMP.COM) || exit 1
hex=$(python3 -c "import sys; print(open(sys.argv[1],'rb').read().hex().upper())" $T/SFDUMP.COM)
printf 'F:SFDUMP.COM=%s\nT:SFDUMP\nT:DIR SFDUMP.DAT\n' $hex > $T/script.txt
python3 -u probes/dos/session_probe.py ${@:-M2 CF} --rows 20 --script $T/script.txt
