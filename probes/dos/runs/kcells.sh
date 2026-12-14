#!/usr/bin/env bash
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
#
# Build-design blockers (2026-12-14): which of the shared cells ($0000-$0007, $D613-$D658, $F323-$F326) MSXDOS.SYS's
# own code reads and writes, by phase (its start, a warm boot with the check passing: TINY; failing: CLOBBER), who
# writes $F323-$F326, and the registers at COMMAND.COM's first entry. Addresses only.
# Output as committed: scratchpad/kcells_20261214.out
set -u
cd "$(dirname "$0")/../../.."
python3 -u probes/dos/commandcom_probe.py --kcells CF HB M2 > scratchpad/kcells_20261214.out 2>&1
