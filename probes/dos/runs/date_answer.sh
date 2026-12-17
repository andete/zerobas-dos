#!/usr/bin/env bash
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
#
# D-M3CBIOS, cmd_open_misc on C-BIOS: at the start's "Enter new date:" Microsoft's answer echoed 12 characters of a
# 14-character line (BASIC A:HI.B), ours all 14. Two questions about the answer to DATE's / TIME's question:
#  1. how long it may be: on the CF-3300 (date format 0, YY-MM-DD), answers of 15 and 20 characters, and a valid
#     date or time followed by more than 12 characters; the bells counted (ZB_CHPUT: CHPUT 07h);
#  2. what a line that leaves a state (DATE.md, "A refused line can spoil the next empty answer") does to a next
#     answer that is NOT empty but valid: on the CF-3300 `12345` then `85-3-3`; on the VG-8020 + HBD-F1 (format 1,
#     MM-DD-YY) `3` then `3-3-85`, and `3-3-` then `3-4-85`.
# Under Microsoft's two files and under both ours. Screens, BDOS calls (SDATE's registers), bells.
#   DOSDISK=... bash probes/dos/runs/date_answer.sh
# Output as committed: scratchpad/date_answer_20261217.out (the run after the fix; before it, ours: no bell, and the
# valid answer after a spoiling line kept)
set -u
cd "$(dirname "$0")/../../.."
T="${ZEROBAS_DOS_TMP:-/tmp/zerobas-dos}/date_answer"
mkdir -p "$T"
printf 'S:\nQ:DATE\nQ:1234567890ABCDE\nK:\\r\nK:\\r\nP:\nQ:TIME\nQ:1234567890ABCDEFGHIJ\nK:\\r\nK:\\r\nP:\nQ:DATE\nQ:12345\nQ:85-3-3\nK:\\r\nK:\\r\nP:\nQ:DATE\nQ:85-3-3XXXXXXXXX\nK:\\r\nP:\nQ:TIME\nQ:1:2XXXXXXXXXXXX\nK:\\r\nP:\nQ:DATE\nK:\\r\nP:\n' > $T/CF.txt
printf 'S:\nK:\\r\nP:\nQ:DATE\nQ:3\nQ:3-3-85\nK:\\r\nK:\\r\nP:\nQ:DATE\nK:\\r\nP:\nQ:DATE\nQ:3-3-\nQ:3-4-85\nK:\\r\nK:\\r\nP:\nQ:DATE\nK:\\r\nP:\n' > $T/HB.txt
for m in CF HB; do
  for who in reference build; do
    if [ $who = build ]; then sub="--subject build"; else sub=""; fi
    ZB_CHPUT=1 ZB_REGS=1 python3 -u probes/dos/session_probe.py $m $sub --script $T/$m.txt > $T/$m.$who.log 2>&1
    echo "######## $m $who"
    # per step: its calls (console output, CONST polls and the CHPUT lines left out; SDATE / STIME with registers)
    # and the screen's last rows
    awk '/^-- disk/{f=1} !f' $T/$m.$who.log | grep -E "^-- step|TIMEOUT|^   \||^CL .* C=(0A|0E|19|2A|2B|2C|2D) " |
      grep -v "^   |\s*$" | grep -v -E 'MSXDOS +SYS|COMMAND +COM|Copyright|BSD-2' |
      awk '/^-- step/{print; n=0; next} /^CL/{if ($3 != "0005") next; s="     "; for (i=4;i<=NF;i++) if ($i ~ /^(C|DE|HL)=/) s=s" "$i; print s; next} {n++; if (n<=4) print}'
    echo "bells (CHPUT A=07): $(grep -c 'CHPUT A=07' $T/$m.$who.log)"
  done
done
