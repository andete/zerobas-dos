#!/usr/bin/env bash
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
#
# M1 slice 4: session_ctrl on the CF-3300 went wrong after the layout change: the picture after the Ctrl-C during TYPE
# showed no ^C. Our own code traced (--trace, with the emulated time): TYPE's FOPEN and RDBLK, the ROM's return from
# each, and brk. The finding: how long FOPEN / RDBLK take moves in whole disk rotations (0.2 s) with our code's timing
# -- 0e7d913, the working tree and the working tree with 8 NOPs per BDOS call each differ -- so the break came before
# or after session_ctrl's S: picture by chance; the script now waits for the prompt (P:) after each Ctrl-C.
#   bash probes/dos/runs/m1_ctrlc.sh [machine]        default CF
#   P0="labels"  at each of our labels, the page-0 addresses ($0000-$005B) changed since our start (not values)
#   REV=<commit>  trace that commit's build instead (git archive into the temp folder); VAR=<file> applies a patch of
#                 probes/dos/runs/ to the working tree's sources first, with CODEEND $DB40 (an experiment's room)
# Output as committed: scratchpad/m1_ctrlc_20261215.out (0e7d913, the working tree, VAR=m1_ctrlc_nops.patch, then
# VAR=m1_ctrlc_callf37d.patch: $F37D entered by CALL, not JP -- the same)
set -u
cd "$(dirname "$0")/../../.."
T="${ZEROBAS_DOS_TMP:-/tmp/zerobas-dos}/ctrlc"; rm -rf $T; mkdir -p $T/s
mkdir -p $T/src
if [ -n "${REV:-}" ]; then git archive $REV | tar -x -C $T/src || exit 1
else tar -cf - Makefile src tools | tar -x -C $T/src || exit 1; fi
if [ -n "${VAR:-}" ]; then
  (cd $T/src && patch -s -p1 < "$OLDPWD/probes/dos/runs/$VAR" && sed -i '' 's/^CODEEND  equ 0DB20h/CODEEND  equ 0DB40h/' src/inc/msxdos.inc) || exit 1
fi
make -s -C $T/src dos > /dev/null || exit 1
cp $T/src/build/MSXDOS.SYS $T/s/
echo "######## ${REV:-working tree}${VAR:+ + $VAR}"
ZB_TRACE_TIME=1 ZB_TRACE_P0="${P0:-}" ZB_TRACE_EXTRA="${EXTRA:-brk}" python3 -u probes/dos/session_probe.py ${1:-CF} --subject $T/s --trace $T/src/build/msxdos.sym \
    --script probes/dos/runs/session_ctrl.txt > $T/log 2>&1
grep -E "^-- step|^TR" $T/log | awk '/^-- step 1[0-4]:/{print; next} /BDOS C=(0F|27) /{print; w=1; next} w && /ROM A=/{print; w=0}
    /TR .*brk /{print}' | awk '/^-- step 15:/{exit} {print}' | head -${LINES_OUT:-40}
