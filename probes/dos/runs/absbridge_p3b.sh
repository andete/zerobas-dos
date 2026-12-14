#!/usr/bin/env bash
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
#
# phase0-f37d rule 18 / build-design section 6: the stand-in (variant 5, page 1 RAM, $F37D) with our own routine at
# $003B, the page-0 address the disk ROM's RAM code calls (bdosmap_split, ruling 2026-12-14); variant 5 as control.
# Output as committed: scratchpad/absbridge_p3b_20261214.out
set -u
cd "$(dirname "$0")/../../.."
python3 -u probes/dos/absbridge_probe.py CF M2 HB --variants 5,9 > scratchpad/absbridge_p3b_20261214.out 2>&1
