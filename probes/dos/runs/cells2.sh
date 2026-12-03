#!/usr/bin/env bash
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
#
# contract D: X3, X5, X6 repeated on the VG-8020 + HBD-F1 and the NMS 8250
# Output as committed: scratchpad/cells_HBM2_20261203.out
# Run from the repository root:  bash probes/dos/runs/cells2.sh > scratchpad/<that file>
set -u
cd "$(dirname "$0")/../../.."
run() { m=$1; name=$2; shift 2; echo "######## $m $name: $*"; python3 -u probes/dos/commandcom_probe.py $m "$@" 2>&1 | grep -E "^(-- PHASE|   (POKE|IN |RET|KRD|\|))" ; }
for m in HB M2; do
  run $m X3-d613-c400 --poke tiny:D613=00C4
  run $m X5-d617-c400 --poke tiny:D617=00C4
  run $m X6-d619-ff   --poke tiny:D619=FF
done
