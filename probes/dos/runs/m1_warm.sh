#!/usr/bin/env bash
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
#
# M1 slice 1, the failure after a program (m1_slice1_20261215.out: CF-3300 / NMS 8250 / 8255 clear the screen after
# RET.COM; the HBD-F1 is back at A>): PR.COM prints a line through STROUT, then RETs -- does the program run?
# Result (CF-3300): before the SLTTBL fix in resident.asm's sswx the screen cleared and the program's RET went astray;
# with it "printed!" and back at A> through the warm boot (the trace: WBOOT, no LOAD: the passing check).
# Output as committed: scratchpad/m1_warm_20261215.out
set -u
cd "$(dirname "$0")/../../.."
make -s dos || exit 1
T="${ZEROBAS_DOS_TMP:-/tmp/zerobas-dos}/m1"; rm -rf $T; mkdir -p $T; cp build/MSXDOS.SYS $T/
python3 -u probes/dos/session_probe.py ${@:-CF} --subject $T --rows 8 --trace build/resident.sym --steps \
  'F:PR.COM=1109010e09cd0500c97072696e746564210d0a24' "P:" "T:PR"
