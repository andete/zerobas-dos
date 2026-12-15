#!/usr/bin/env bash
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
#
# phase0-f37d rules 6 and V4 again, after rule 18 (stale SLTTBL): f37d E3 on the NMS 1200 and the NMS 8250 without
# and with --sltsync; absbridge V4 (control) against V12 (V4 keeping SLTTBL) on the CF-3300, NMS 8250, HBD-F1.
# Output as committed: scratchpad/slt_f37d_20261215.out, scratchpad/slt_absbridge_20261215.out
set -u
cd "$(dirname "$0")/../../.."
o=scratchpad/slt_f37d_20261215.out; : > $o
echo "######## f37d, as first run" >> $o
python3 -u probes/dos/f37d_probe.py VG M2 >> $o 2>&1
echo "######## f37d --sltsync" >> $o
python3 -u probes/dos/f37d_probe.py VG M2 --sltsync >> $o 2>&1
python3 -u probes/dos/absbridge_probe.py CF M2 HB --variants 4,12 > scratchpad/slt_absbridge_20261215.out 2>&1
