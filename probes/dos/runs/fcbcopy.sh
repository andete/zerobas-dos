#!/usr/bin/env bash
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
#
# completeness map S7: the FCB bytes MSXDOS.SYS hands back after each FCB function, $0005 against $F37D, three machines.
# Output as committed: scratchpad/fcbcopy_20261203.out
set -u
cd "$(dirname "$0")/../../.."
python3 -u probes/dos/fcbcopy_probe.py CF HB M2 > scratchpad/fcbcopy_20261203.out 2>&1
