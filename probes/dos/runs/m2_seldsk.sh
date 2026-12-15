#!/usr/bin/env bash
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
#
# M2 (2026-12-15): what SELDSK with E = FFh answers in A -- Microsoft's COMMAND.COM calls it before every prompt
# (shell.md "Around a command line") and calls no LOGIN when a drive is named -- and how Microsoft's refuses a drive
# that is not there: "C:" alone, "DIR C:", "TYPE C:X", "C:FN0". SD.COM, ours, prints SELDSK FFh's A as a digit
# ('0' + A), then the current drive (CURDRV) the same way. Microsoft's MSXDOS.SYS and COMMAND.COM; with the calls.
# Output: scratchpad/m2_seldsk_20261215.out
#   bash probes/dos/runs/m2_seldsk.sh [machines]      default CF M5 (one drive; two drives)
set -u
cd "$(dirname "$0")/../../.."
T=${ZEROBAS_DOS_TMP:-/tmp/zerobas-dos}/m2_seldsk; rm -rf $T; mkdir -p $T
cat > $T/script.txt <<'S'
F:SD.COM=1EFF0E0ECD0500C6305F0E02CD05000E19CD0500C6305F0E02CD0500C9
F:FN0.COM=0E00CD0500C9
T:SD
T:C:
T:DIR C:
T:TYPE C:X
T:C:FN0
T:SD
S
for m in ${@:-CF M5}; do
  echo "######## $m"
  python3 -u probes/dos/session_probe.py $m --rows 14 --script $T/script.txt > $T/$m.log 2>&1
  python3 - $T/$m.log <<'P'
import sys
calls, out = [], []
for l in open(sys.argv[1]):
    if l.startswith("-- step"):
        print(l.rstrip())
    elif l.startswith("   |"):
        print(l.rstrip())
P
done
