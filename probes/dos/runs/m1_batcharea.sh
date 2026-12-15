#!/usr/bin/env bash
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
#
# M1 slice 4: how far up COMMAND.COM's batch state reaches, under Microsoft's MSXDOS.SYS. Ours put its code at $D659
# (just past the cells the start writes) and cmd_batch hung on M2 / M5: COMMAND.COM writes on past $D658. TWR lines
# are the addresses COMMAND.COM's own code writes above the TPA (commandcom_probe.py), by address only.
#   nest   P1 T1.TXT T2.TXT, P1 calling P2 with %2 %0: the short case
#   long   a 155-character command line (nine 13-character arguments and a 26-character one) into P2.BAT
#   q200   P2 and 200 Q's: past the line's own limit, the highest address
# and, with --kcells, Ctrl-C at a PAUSE inside P3.BAT answered Y (which code reads and writes $D619, and that the
# question comes before COMMAND.COM is entered again: KCRD / KCWR and the IN / OUT returns per phase).
#   bash probes/dos/runs/m1_batcharea.sh [machines]       default M2
# Output as committed: scratchpad/m1_batcharea_20261215.out
set -u
cd "$(dirname "$0")/../../.."
M="${@:-M2}"
P=probes/dos/commandcom_probe.py
echo "######## nest"
python3 -u $P --file T1.TXT="HELLO\r\n" --file T2.TXT="SECOND\r\n" \
    --file P1.BAT="REM first\r\nTYPE %1\r\nP2 %2 %0\r\nTYPE T2.TXT\r\n" --file P2.BAT="TYPE %1\r\nREM %2 is %2\r\n" \
    --cmd tiny="P1 T1.TXT T2.TXT" --cmd dir="DIR T1.TXT" $M 2>&1 | grep -E "^=====|PHASE|TWR|\|" | cut -c1-250
L="P2 $(python3 -c "print(' '.join(f'ARG{i:02d}XXXXXXXX' for i in range(9)))") ZZZZZZZZZZZZZZZZZZZZZZZZZZ"
echo "######## long (${#L} characters)"
python3 -u $P --file P2.BAT="REM %1 %9\r\nREM done\r\n" --cmd tiny="$L" --cmd dir="REM" $M 2>&1 \
    | grep -E "^=====|PHASE|TWR|\|" | cut -c1-250
L="P2 $(python3 -c "print('Q'*200)")"
echo "######## q200"
python3 -u $P --file P2.BAT="REM %1\r\nREM done\r\n" --cmd tiny="$L" --cmd dir="REM" $M 2>&1 \
    | grep -E "^=====|PHASE|TWR" | cut -c1-250
echo "######## ctrlc-y"
python3 -u $P --kcells --ret-in --file P3.BAT="PAUSE in p3\r\nREM x\r\n" --cmd tiny=P3 --cmd dir=$'\x03' \
    --cmd clobber=Y --cmd after=TINY $M 2>&1 | grep -v "^   IN R" | grep -E "^=====|PHASE|KC|IN |OUT |\|" | cut -c1-250
