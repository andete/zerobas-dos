#!/usr/bin/env bash
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
#
# how far a DOS boot gets: the VG-8020 + NMS 1200 with the oracle disk (phase0-f37d.md rule 10); our stand-in
# MSXDOS.SYS entered on zerobas's ROM and the CF-3300 (phase0-surface.md, contract A)
# Output as committed: scratchpad/bootwatch_20261203.out
# Run from the repository root:  bash probes/dos/runs/bootwatch.sh > scratchpad/bootwatch_20261203.out
set -u
cd "$(dirname "$0")/../../.."
python3 -u probes/dos/bootwatch_probe.py VG --oracle
python3 -u probes/dos/bootwatch_probe.py ZB CF --standin 1500
