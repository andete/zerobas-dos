#!/usr/bin/env bash
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
#
# Review pass 1 (build-design section 6): bdosmap with its "kernel" class split at $4030's answer, so the ROM's moves
# into MSXDOS.SYS's own code (class and direction only) are told from the disk ROM's RAM code.
# Output as committed: scratchpad/bdosmap_split_20261214.out
set -u
cd "$(dirname "$0")/../../.."
python3 -u probes/dos/bdosmap_probe.py CF HB M2 > scratchpad/bdosmap_split_20261214.out 2>&1
