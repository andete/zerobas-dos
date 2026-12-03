#!/usr/bin/env bash
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
#
# completeness map C5: DIR's width threshold (33-35) and /W per row, CF-3300 only (the width rule held on all three
# machines in cmd_width). Output as committed: scratchpad/cmd_width2_20261203.out
set -u
cd "$(dirname "$0")/../../.."
python3 -u probes/dos/session_probe.py CF --rows 10 --script probes/dos/runs/cmd_width2.txt > scratchpad/cmd_width2_20261203.out 2>&1
