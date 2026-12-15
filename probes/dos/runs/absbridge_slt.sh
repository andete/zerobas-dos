#!/usr/bin/env bash
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
#
# phase0-f37d rule 18, the lead from M1 slice 1: the stand-in (variant 5, page 1 RAM, $F37D) against variant 11, the
# same with its slot routines keeping SLTTBL in step (p0svc.inc SLTSYNC). Prediction: 5 hangs on the CF-3300, 11 not.
# Output as committed: scratchpad/absbridge_slt_20261215.out
set -u
cd "$(dirname "$0")/../../.."
python3 -u probes/dos/absbridge_probe.py CF M2 HB --variants 5,11 > scratchpad/absbridge_slt_20261215.out 2>&1
