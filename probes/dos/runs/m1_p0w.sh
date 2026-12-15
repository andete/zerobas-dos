#!/usr/bin/env bash
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
#
# M1 slice 4 (room for COMMAND.COM's batch area): which bytes of page 0 below the FCBs ($0000-$005B) Microsoft's
# MSXDOS.SYS writes, and when -- at its start, at COMMAND.COM's start, and at each warm boot (TINY, CLOBBER: a RET
# and a failing check). KCWR / KCRD: the addresses its own code writes / reads, by address only (commandcom_probe.py
# --kcells, here over all of $0000-$005B). Ours installs page 0 once at its start and rewrites only $0000-$0002 and
# $0005-$0007 at the warm boot, as these show Microsoft's does.
#   bash probes/dos/runs/m1_p0w.sh [machines]       default CF M2
# Output as committed: scratchpad/m1_p0w_20261215.out
set -u
cd "$(dirname "$0")/../../.."
python3 -u probes/dos/commandcom_probe.py --kcells --kcells-p0 ${@:-CF M2} 2>&1 | grep -E "^=====|PHASE|KCWR|KCRD|\|" \
    | cut -c1-250
