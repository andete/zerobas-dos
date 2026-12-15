#!/usr/bin/env bash
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
#
# M1 slice 4: under ours, CALL SYSTEM is "Illegal function call" (NMS 8250) and BASIC asks the disk ROM's date
# question (CF-3300): zerobas found CALL SYSTEM gated by the disk ROM's work cell $F346 ("MSX-DOS has been booted")
# and $F340 a warm seed for MSX-DOS. Who writes $F33E-$F346 under Microsoft's MSXDOS.SYS, and when -- from power-on
# through BASIC and CALL SYSTEM: commandcom_probe's FW, by address and the writer's class only (msxdos: its own code;
# rom; diskrom-ram; boot), never a value; and which of them MSXDOS.SYS's own code reads (KCRD), and TPA code (TRD:
# after CALL SYSTEM that is MSXDOS.SYS's start run again at $0100, and COMMAND.COM).
#   bash probes/dos/runs/m1_f346.sh [machines]        default CF M2
# Output as committed: scratchpad/m1_f346_20261215.out
set -u
cd "$(dirname "$0")/../../.."
for m in ${@:-CF M2}; do
  python3 -u probes/dos/commandcom_probe.py --kcells --kc F33E-F346 --fw F33E-F346 --cmd tiny=BASIC --cmd "dir=CALL SYSTEM" \
      --cmd clobber=DIR $m 2>&1 | grep -E "^=====|PHASE|FW|KC|TRD|TWR|\|" | cut -c1-200
done
