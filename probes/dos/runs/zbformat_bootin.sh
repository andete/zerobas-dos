#!/usr/bin/env bash
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
#
# The swap matrix's boot side: a disk formatted by zerobas's disk ROM (cbios-disk-rom-4, pinned machine ZB) starting
# our stand-in MSXDOS.SYS (probes/dos/bootin.asm) on the four references and on zerobas. zerobas's boot sector is open
# source; only its BPB and directory are read here, as for any image.
# Outputs as committed: scratchpad/zbformat_20261214.out, scratchpad/zbformat_bootin_20261214.out
set -u
cd "$(dirname "$0")/../../.."
img=/tmp/zerobas-dos/zb_formatted.dsk
python3 -u probes/dos/session_probe.py ZB --rows 10 --keep-blank $img --script probes/dos/runs/cmd_zbformat.txt > scratchpad/zbformat_20261214.out 2>&1
python3 -u probes/dos/bootin_probe.py CF HB M2 M5 ZB --base $img > scratchpad/zbformat_bootin_20261214.out 2>&1
