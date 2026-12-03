#!/usr/bin/env bash
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
#
# completeness map S10-S13: scripted MSX-DOS sessions on the three machines
# Output as committed: scratchpad/session_<name>_20261203.out
# Run from the repository root:  bash probes/dos/runs/sessions.sh
set -u
cd "$(dirname "$0")/../../.."
for s in ctrl reload errors; do
  python3 -u probes/dos/session_probe.py CF HB M2 --script probes/dos/runs/session_$s.txt > scratchpad/session_${s}_20261203.out 2>&1
done
