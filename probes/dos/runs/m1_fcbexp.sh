#!/usr/bin/env bash
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
#
# M1 slice 3 experiment: does RDSEQ (warm.asm G 4, dmkerr's fault-free image) stop after one record because the FCB
# copy shares the reload's FCB ($DC5B)? A build with FCBBUF at $DB30 instead (pasmo --equ FCBX=1; inside the stack
# reserve, below what the stack was measured to reach -- an experiment, not a layout), CF-3300.
# Output as committed: scratchpad/m1_fcbexp_20261215.out
set -u
cd "$(dirname "$0")/../../.."
make -s dos || exit 1
T="${ZEROBAS_DOS_TMP:-/tmp/zerobas-dos}/fcbexp"; rm -rf $T; mkdir -p $T/a $T/b
cp build/MSXDOS.SYS $T/a/
(cd src/msxdos && pasmo --equ FCBX=1 resident.asm $T/res.bin $T/res.sym > /dev/null && \
  sed 's/^/; /' /dev/null && cp $T/res.bin ../../build/resident_x.bin && \
  sed 's#build/resident.bin#build/resident_x.bin#; s#build/resident.sym#build/resident_x.sym#' msxdos.asm > $T/msxdos_x.asm && \
  cp $T/res.sym ../../build/resident_x.sym && cp $T/msxdos_x.asm ./msxdos_x.asm && \
  pasmo msxdos_x.asm $T/b/MSXDOS.SYS > /dev/null 2>&1; rm -f msxdos_x.asm) || exit 1
for v in a b; do
  echo "######## FCBBUF $( [ $v = a ] && echo 'at $DC5B (as built)' || echo 'at $DB30')"
  SUBJECT=$T/$v OUT=$T/out_$v MACH=CF bash probes/dos/runs/dmkerr.sh > /dev/null 2>&1
  grep -E "^######## case|N=" $T/out_$v | uniq
done
git checkout -q -- probes/dos/runs/cmd_dmkerr_*.txt
rm -f build/resident_x.bin build/resident_x.sym
