#!/usr/bin/env bash
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
#
# The swap matrix's boot side, Microsoft's files: a disk formatted by zerobas's disk ROM (runs/zbformat_bootin.sh
# writes it) with Microsoft's MSXDOS.SYS / COMMAND.COM copied onto it (session_probe --base: image to image, never
# read), booted on the four references and on zerobas, then the DIR script.
# Output as committed: scratchpad/zbformat_msdos_20261214.out
set -u
cd "$(dirname "$0")/../../.."
img=/tmp/zerobas-dos/zb_formatted.dsk
[ -f $img ] || python3 -u probes/dos/session_probe.py ZB --keep-blank $img --script probes/dos/runs/cmd_zbformat.txt > /dev/null 2>&1
python3 -u probes/dos/session_probe.py CF HB M2 M5 ZB --rows 10 --base $img --script probes/dos/runs/cmd_dir.txt > scratchpad/zbformat_msdos_20261214.out 2>&1
