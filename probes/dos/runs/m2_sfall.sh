#!/usr/bin/env bash
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
#
# M2 (2026-12-15): an all-'?' search's first entries, with the FCB's extent byte 0 and '?' (probes/dos/sfall.asm):
# why Microsoft's bare DIR /W prints LIST only after its SNEXT. Prediction: with extent '?' SFIRST returns an entry
# DIR does not show (not a file's first extent, or a volume label), so LIST comes from the SNEXT; or SFIRST with a blank name, the name then filled
# with '?', and SNEXT going on from where SFIRST stopped.
# Output: scratchpad/m2_sfall_20261215.out
#   bash probes/dos/runs/m2_sfall.sh [machines]          default CF
set -u
cd "$(dirname "$0")/../../.."
T=${ZEROBAS_DOS_TMP:-/tmp/zerobas-dos}/m2_sfall; mkdir -p $T
(cd probes/dos && pasmo sfall.asm $T/SFALL.COM) || exit 1
hex=$(python3 -c "import sys; print(open(sys.argv[1],'rb').read().hex().upper())" $T/SFALL.COM)
printf 'F:SFALL.COM=%s\nT:SFALL\n' $hex > $T/script.txt
python3 -u probes/dos/session_probe.py ${@:-CF} --rows 14 --script $T/script.txt
