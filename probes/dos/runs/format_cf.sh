#!/usr/bin/env bash
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
#
# completeness map C5: FORMAT's choices 3 and 4, which only the CF-3300's ROM offers.
# Output as committed: evidence/cmd_format3_20261203.out, evidence/cmd_format4_20261203.out
set -u
cd "$(dirname "$0")/../../.."
for c in 3 4; do
  python3 -u probes/dos/session_probe.py CF --rows 12 --script probes/dos/runs/cmd_format$c.txt > evidence/cmd_format${c}_20261203.out 2>&1
done
