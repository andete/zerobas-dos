#!/usr/bin/env bash
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
#
# D-ABSCODE: transplant controls per code region, CF-3300
# Output as committed: scratchpad/transplant_CF_code_coarse.out
# Run from the repository root:  bash probes/dos/runs/coarse.sh > scratchpad/<that file>
set -u
cd "$(dirname "$0")/../../.."
for r in 0xD606-0xFFFF 0xFD9A-0xFFCA 0xD606-0xDD0E 0xF380-0xF3AE 0xFFCA-0xFFFF; do
  echo "=== ranges $r"
  python3 -u probes/dos/absbridge_transplant.py CF --code --controls-only --ranges $r 2>&1 | grep -E "CONTROL|STOP|ERROR|TIMEOUT|^DIFF" | sed -E 's/^(DIFF [0-9]+).*/\1/'
done
