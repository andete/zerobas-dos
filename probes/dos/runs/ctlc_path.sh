#!/usr/bin/env bash
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
#
# Review pass 1 (build-design section 6): how a Ctrl-C at a program's CONIN reaches MSXDOS.SYS (probes/dos/ctlc.asm
# under bdosmap_probe.py --com): the ROM's moves into page 0 and MSXDOS.SYS's code (class, stack direction, published
# page-0 entries only) and the RAM cells the ROM reads, in order.
# Output as committed: scratchpad/ctlc_path_20261214.out
set -u
cd "$(dirname "$0")/../../.."
python3 -u probes/dos/bdosmap_probe.py --com ctlc.asm CF HB M2 2>&1 | awk -f probes/dos/runs/ctlc_trim.awk > scratchpad/ctlc_path_20261214.out
