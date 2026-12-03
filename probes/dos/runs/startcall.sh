#!/usr/bin/env bash
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
#
# completeness map S4: the unpublished disk-ROM entries Microsoft's MSXDOS.SYS calls at its start, called by our
# stand-in with Microsoft's registers and with varied inputs, on the three machines.
# Output as committed: scratchpad/startcall_20261203.out
set -u
cd "$(dirname "$0")/../../.."
python3 -u probes/dos/startcall_probe.py CF HB M2 > scratchpad/startcall_20261203.out 2>&1
