#!/usr/bin/env bash
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
#
# M1 slice 4: cmd_open_wp -- after COPY's write-protect error answered A, Microsoft's MSXDOS.SYS asks a second time
# (the disk swapped for a write-protected copy mid-session); ours went back to A>.
# 1. Microsoft's calls into the ROMs and their RAM routines, in order (bdosmap_probe --com wpabort.asm --ro, ruling
#    2026-12-03: targets and registers on an external interface), booted from a write-protected disk, three ways:
#    our program's FMAKE (COPY=0); FOPEN, RDBLK, then FMAKE, as COPY does (COPY=1); COMMAND.COM's own COPY run from
#    AUTOEXEC.BAT after our program has typed the answers ahead (COPY=2). The console output, the slot switches and
#    the interrupts are left out (grep). Found: each warm boot -- a program's RET and the Abort alike -- starts with
#    $F368, $50A9 with HL = $D606, $F36B.
# 2. Ours, traced (session_probe --trace) on cmd_open_wp's own COPY steps (keys R I A A), built from 97cd1d6 (no
#    $50A9 in the warm boot: no second question after the A) and from the working tree.
#   bash probes/dos/runs/m1_wp.sh [machines]        default M2 (SKIP_MS=1: ours only; REVS="commit ... work")
# Output as committed: scratchpad/m1_wp_20261215.out
set -u
cd "$(dirname "$0")/../../.."
NOISE="IX=0038|7900|DDA9|DE92|DF07|DE4F|53A8|00B7|00A2|009C|009F|DE96|hooks"
for m in ${@:-M2}; do
  [ -n "${SKIP_MS:-}" ] && break               # SKIP_MS=1: only the traces of ours
  for v in 0 1 2; do
    then=(); [ $v = 2 ] && then=(--then "COPY SECOND.DAT W1.TXT")
    echo "######## Microsoft's, wpabort COPY=$v ($m)"
    ZB_CALLS_IN_ORDER=1 python3 -u probes/dos/bdosmap_probe.py --com wpabort.asm --equ COPY=$v ${then[@]+"${then[@]}"} --ro $m 2>&1 \
      | sed -n '/calls in order/,/in order (row 1/p' | grep -vE "$NOISE" | head -${LINES_OUT:-400} | cut -c1-160
  done
done
T="${ZEROBAS_DOS_TMP:-/tmp/zerobas-dos}/wp"; rm -rf $T; mkdir -p $T
# cmd_open_wp's own COPY steps (D:ro to the first P:, keys R I A A), then D:main
awk '/^D:ro/{f=1} f{print} f && /^P:/{exit}' probes/dos/runs/cmd_open_wp.txt > $T/s.txt; echo "D:main" >> $T/s.txt
grep "^F:T1" probes/dos/runs/cmd_open_wp.txt | cat - $T/s.txt > $T/script.txt
for rev in ${REVS:-97cd1d6 work}; do           # 97cd1d6: before the warm boot called $50A9; REVS: others
  mkdir -p $T/$rev/src $T/$rev/s
  if [ $rev = work ]; then tar -cf - Makefile src tools | tar -x -C $T/$rev/src || exit 1
  else git archive $rev | tar -x -C $T/$rev/src || exit 1; fi
  make -s -C $T/$rev/src dos > /dev/null || exit 1
  cp $T/$rev/src/build/MSXDOS.SYS $T/$rev/s/
  for m in ${@:-M2}; do
    ZB_TRACE_TIME=1 ZB_TRACE_EXTRA="${EXTRA:-dskerr w50a9 r_load}" python3 -u probes/dos/session_probe.py $m \
        --subject $T/$rev/s --trace $T/$rev/src/build/msxdos.sym --rows 6 --script $T/script.txt > $T/$m.log 2>&1
    echo "######## ours, $rev ($m)"
    grep -E "^-- step|^TR|^   \|" $T/$m.log | grep -vE "BDOS C=0[29] |ROM A=" | uniq | head -${LINES_OUT:-140}
  done
done
