#!/usr/bin/env bash
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
#
# The start-call probe on zerobas's disk ROM, built from a pushed commit (probes/dos/zb_machine.py): which de-facto
# entries answer as on the three reference ROMs (scratchpad/startcall_20261203.out).
# Output as committed: scratchpad/startcall_zb_20261203.out
set -u
cd "$(dirname "$0")/../../.."
ZB=${ZB:-ZBDOS_91afb407d}
python3 -u probes/dos/zb_machine.py "${ZB#ZBDOS_}" > /dev/null || exit 1
python3 -u probes/dos/startcall_probe.py ZB --zb "$ZB" > scratchpad/startcall_zb_20261203.out 2>&1
