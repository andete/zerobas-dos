#!/usr/bin/env bash
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
#
# completeness map C5 / C7: the internal commands and batch files, one script each, on the three machines
# Output as committed: scratchpad/cmd_<name>_20261203.out
# Run from the repository root:  bash probes/dos/runs/sessions_cmd.sh [names...]
set -u
cd "$(dirname "$0")/../../.."
for s in ${@:-dir type copy delren misc batch width format format2 basic open_date open_misc open_files open_wp}; do
  python3 -u probes/dos/session_probe.py CF HB M2 --rows 10 --script probes/dos/runs/cmd_$s.txt > scratchpad/cmd_${s}_20261203.out 2>&1
done
