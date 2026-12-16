#!/usr/bin/env bash
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
# (Its input is a corpus program from CORPUS_DIR, not in this repository: the output records crossings only, and
# reproducing it needs that program.)
#
# D-M4RELOC step 3: corpus program 3 (id 0396e87a00, a memory manager: it lowers the disk ROM's RAM, then BASIC's
# CALL SYSTEM starts MSX-DOS again) once ours move as Microsoft's do (m4_mm.sh found ours stopping at the start's
# floor check, then looping in function 00h). Per pair: every $50A9 crossing (HL = MSX-DOS's base, DE = its end;
# contract B) -- at power-on and after CALL SYSTEM --, how many function 00h calls follow the program's 6Bh call, and
# whether the session's last prompt came. Crossings only, never a screen line or a byte of the program (zerobas's
# corpus rules).
#   CORPUS_DIR=... bash probes/dos/runs/m4_mmafter.sh       machines: M4_MACHINES (default M2)
# Output as committed: scratchpad/m4_mmafter_20261216.out
set -u
cd "$(dirname "$0")/../../.."
[ -d "${CORPUS_DIR:-}" ] || { echo "set CORPUS_DIR"; exit 1; }
T="${ZEROBAS_DOS_TMP:-/tmp/zerobas-dos}/m4_mmafter"; rm -rf $T; mkdir -p $T/both
make -s dos > /dev/null || exit 1
cp build/MSXDOS.SYS build/COMMAND.COM $T/both/
NAME=$(python3 -c "
import sys; sys.path.insert(0, 'probes/dos'); import corpus_diff as D
n, b = D.corpus_programs('$CORPUS_DIR', {'0396e87a00'})['0396e87a00']
open('$T/p.bin', 'wb').write(b); print(n)") || exit 1
printf 'Q:%s\nW:4\nK:\\r\nS:\nP:\n' "${NAME%.*}" > $T/p.txt
slot() { case $1 in CF) echo "3 1";; M2|M5) echo "3 3";; HB) echo "2 0";; esac; }
for m in ${M4_MACHINES:-M2}; do
  for who in microsoft ours; do
    sub=""; [ $who = ours ] && sub="--subject $T/both"
    ZB_REGS=1 ZB_ROMENTRY="$(slot $m):50A9" python3 -u probes/dos/session_probe.py $m $sub --corpus "$NAME=$T/p.bin" \
      --script $T/p.txt > $T/${m}_$who.log 2>&1
    rc=$?
    l=$T/${m}_$who.log
    echo "######## $m, $who (rc $rc)"
    grep "ROM 50A9" $l | sed 's/.*DE=\([0-9A-F]*\).*HL=\([0-9A-F]*\).*/  $50A9: base \2 end \1/'
    echo "  function 00h calls after 6Bh: $(grep -E '^CL ' $l | sed -n '/C=6B/,$p' | grep -c 'C=00 ')"
    echo "  calls from the second \$50A9 to the first BUFIN (a cold COMMAND.COM: STROUT, FOPEN of AUTOEXEC.BAT):" \
      $(grep -E '^CL ' $l | grep -o "0005 C=[0-9A-F]*\|ROM 50A9" | sed -n '/50A9/,$p' | sed -n '2,$p' \
        | sed -n '/50A9/,/C=0A/p' | sed 's/0005 //' | tr '\n' ' ')
    echo "  last prompt: $(grep -q TIMEOUT $l && echo 'no (TIMEOUT)' || echo yes)"
  done
done
