#!/usr/bin/env bash
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
#
# contract D: what decides the cold-start date prompt ($F338 at COMMAND.COM's start, CF-3300 and NMS 8250), and $D61A
# written 00 (G1-G3, D3, D4). Output as committed: scratchpad/cells4_20261203.out
# Run from the repository root:  bash probes/dos/runs/cells4.sh > scratchpad/cells4_20261203.out
set -u
cd "$(dirname "$0")/../../.."
B='TEST.BAT=TINY\r\nTINY\r\n'
run() { name=$1; key=$2; shift 2; echo "######## $name ($key): $*"; python3 -u probes/dos/commandcom_probe.py $key "$@" 2>&1 | grep -E "^(-- PHASE|   (POKE|IN |\|))" | cut -c1-200; }
run G0-none        CF
run G1-f338-00     CF --poke open:F338=00
run G0-none        M2
run G2-f338-01     M2 --poke open:F338=01
run G3-f338-00     M2 --poke open:F338=00
run D3-d61a-00     CF --poke tiny:D61A=00
run D4-d61a-batch  CF --file "$B" --poke tiny:D61A=00 --cmd tiny=TEST
