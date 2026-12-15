#!/usr/bin/env bash
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
#
# M2 (2026-12-15): which FCB bytes make an all-?' SFIRST return the volume label (probes/dos/sfvol.asm). Prediction:
# byte 12 (the extent) or the drive byte decides; the volume label is directory slot 0 of the test disk.
# Output: scratchpad/m2_sfvol_20261215.out
# Output: scratchpad/m2_sfvol_20261215.out
#   bash probes/dos/runs/m2_sfvol.sh [machines]          default CF
set -u
cd "$(dirname "$0")/../../.."
T=${ZEROBAS_DOS_TMP:-/tmp/zerobas-dos}/m2_sfvol; mkdir -p $T
(cd probes/dos && pasmo sfvol.asm $T/SFVOL.COM) || exit 1
hex=$(python3 -c "import sys; print(open(sys.argv[1],'rb').read().hex().upper())" $T/SFVOL.COM)
printf 'F:SFVOL.COM=%s\nT:SFVOL\n' $hex > $T/script.txt
python3 -u probes/dos/session_probe.py ${@:-CF} --rows 14 --script $T/script.txt
