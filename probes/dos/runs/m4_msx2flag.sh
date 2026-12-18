#!/usr/bin/env bash
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
#
# 2026-12-18 (Joost: flag MSX2-only programs in the corpus test): does session_probe's ZB_MSX2 flag see a program use
# what only an MSX2 has? M2X.COM (m4_msx2.asm, ours) calls CHGMOD with A = 5 through CALSLT (SCREEN), reads EXBRSA
# (EXB), reads $002D by RDSLT (VER), writes the palette port (VDP); a bare DIR is the program that uses nothing of
# it. Both files ours, per machine: the MSX2 lines said.
#   bash probes/dos/runs/m4_msx2flag.sh       machines: M4_MACHINES (default "M2 CF")
# Output as committed: scratchpad/m4_msx2flag_20261218.out
set -u
cd "$(dirname "$0")/../../.."
T="${ZEROBAS_DOS_TMP:-/tmp/zerobas-dos}/m4_msx2flag"; rm -rf $T; mkdir -p $T/both
make -s dos > /dev/null || exit 1
cp build/MSXDOS.SYS build/COMMAND.COM $T/both/
pasmo probes/dos/runs/m4_msx2.asm $T/m2x.com > /dev/null || exit 1
HEX=$(xxd -p $T/m2x.com | tr -d '\n')
printf 'F:M2X.COM=%s\nP:\nQ:M2X\nP:\nT:DIR M2X.COM\n' "$HEX" > $T/m2x.txt
printf 'P:\nT:DIR M2X.COM\n' > $T/none.txt
for m in ${M4_MACHINES:-M2 CF}; do
  for s in m2x none; do
    log=$T/${m}_$s.log
    ZB_MSX2=1 python3 -u probes/dos/session_probe.py $m --subject $T/both --rows 24 --script $T/$s.txt > $log 2>&1
    echo "######## $m, $s: steps $(grep -c '^-- step' $log), timeouts $(grep -c TIMEOUT $log)"
    grep -E "^CL .* MSX2 |openMSX said|Traceback" $log | sed 's/^CL t=[0-9.]* /   /' || echo "   (no MSX2 line)"
  done
done
