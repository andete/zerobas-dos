#!/usr/bin/env bash
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
#
# M1 slice 4: cmd_basic under ours -- `BASIC` brought the MSX1 machines back to our banner and the date prompt, and on
# the MSX2 machines CALL SYSTEM never came back. Our own code traced (--trace, with the emulated time): our start
# (`start`, run again?), the warm boot, the load, every BDOS call, on cmd_basic's first steps (BASIC, PRINT FRE(0),
# CALL SYSTEM). A "start" line with SP=DC00 after LOAD is COMMAND.COM entered at $0100 (the same address).
#   bash probes/dos/runs/m1_basic.sh [machines]        default CF M2
# Output as committed: scratchpad/m1_basic_20261215.out
set -u
cd "$(dirname "$0")/../../.."
T="${ZEROBAS_DOS_TMP:-/tmp/zerobas-dos}/basic"; rm -rf $T; mkdir -p $T/s
make -s dos > /dev/null || exit 1
cp build/MSXDOS.SYS $T/s/
printf 'Q:BASIC\nQ:PRINT FRE(0)\nQ:CALL SYSTEM\nP:\nT:DIR T1.TXT\n' > $T/s.txt
grep "^F:T1" probes/dos/runs/cmd_basic.txt | cat - $T/s.txt > $T/script.txt
for m in ${@:-CF M2}; do
  ZB_TRACE_TIME=1 ZB_TRACE_EXTRA="${EXTRA:-start brk dskerr}" python3 -u probes/dos/session_probe.py $m --subject $T/s \
      --trace build/msxdos.sym --rows 6 --script $T/script.txt > $T/$m.log 2>&1
  echo "===== $m"
  grep -E "^-- step|^TR|^   \|" $T/$m.log | grep -vE "BDOS C=0[29] |ROM A=" | uniq | head -${LINES_OUT:-80}
done
