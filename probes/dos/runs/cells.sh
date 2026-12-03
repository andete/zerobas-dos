#!/usr/bin/env bash
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
#
# contract D: the shared cells by their effect, CF-3300 (X1-X8)
# Output as committed: scratchpad/cells_CF_20261203.out
# Run from the repository root:  bash probes/dos/runs/cells.sh > scratchpad/<that file>
set -u
cd "$(dirname "$0")/../../.."
run() { name=$1; shift; echo "######## $name: $*"; python3 -u probes/dos/commandcom_probe.py CF "$@" 2>&1 | grep -E "^(-- PHASE|   (POKE|IN |RET|KRD|\|))" ; }
run X1-fcb-name   --poke clobber:D630=54494E5920202020434F4D
run X2-d613-zero  --poke tiny:D613=000000000000
run X3-d613-c400  --poke tiny:D613=00C4
run X4-d615-c400  --poke tiny:D615=00C4
run X5-d617-c400  --poke tiny:D617=00C4
run X6-d619-ff    --poke tiny:D619=FF
run X7-d61a-ff    --poke tiny:D61A=FF
run X8-f23b-01    --poke dir:F23B=01
