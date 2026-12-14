#!/usr/bin/env bash
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
#
# rom-surface review pass 2: under our stand-in's own page 0 (variant 5), does the disk ROM ever reach $003B or $004B,
# the two non-published page-0 addresses its RAM code calls under Microsoft's page 0? Variant 10 = variant 5 with
# traps there too. Also: does the CF-3300's absolute-sector hang (rule 18) reach either?
# Output as committed: scratchpad/absbridge_p0x_20261214.out
set -u
cd "$(dirname "$0")/../../.."
python3 -u probes/dos/absbridge_probe.py CF M2 HB --variants 10 > scratchpad/absbridge_p0x_20261214.out 2>&1
