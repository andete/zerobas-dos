#!/usr/bin/env bash
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
#
# contract D: batch FCB, $D61A, $F30E, $F338 (B0, B1, D2, F1-F4), CF-3300
# Output as committed: scratchpad/cells3_CF_20261203.out
# Run from the repository root:  bash probes/dos/runs/cells3.sh > scratchpad/<that file>
set -u
cd "$(dirname "$0")/../../.."
B='TEST.BAT=TINY\r\n'
run() { name=$1; shift; echo "######## $name: $*"; python3 -u probes/dos/commandcom_probe.py CF "$@" 2>&1 | grep -E "^(-- PHASE|   (POKE|IN |RET|TWR|TRD|\|))" | cut -c1-200; }
run B0-batch-run   --file "$B" --cmd tiny=TEST
run B1-batch-fcb   --file "$B" --poke tiny:D62F=00544553542020202042415400 --poke tiny:D619=FF --cmd tiny=REM
run D2-d61a-01     --poke tiny:D61A=01
run F1-f30e-00     --poke dir:F30E=00
run F2-f30e-01     --poke dir:F30E=01
run F3-f30e-02     --poke dir:F30E=02
run F4-f338-01     --poke open:F338=01
