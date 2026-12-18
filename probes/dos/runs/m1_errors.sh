#!/usr/bin/env bash
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
#
# M1 slice 3: the disk-error cases measured under Microsoft's MSXDOS.SYS (diskve, abort, badmedia with I and with A,
# dmkerr's six, badfat) run under both MSXDOS.SYS files with the screens recorded (REC), and each pair judged by
# tools/compare_recorded.py as the recorded set is. Ours' raw output: evidence/m1_<case>_20261215.out; the
# verdicts: stdout (as committed: evidence/m1_errors_20261215.out).
# (Ours' raw outputs as committed, slice 3 then slice 4's run again with SUF=_s4: m1_abort_20261215.out, m1_abort_s4_20261215.out, m1_badfat_20261215.out, m1_badfat_s4_20261215.out, m1_badmedia_20261215.out, m1_badmedia_s4_20261215.out,
# m1_badmedia_A_20261215.out, m1_badmedia_A_s4_20261215.out, m1_diskve_20261215.out, m1_diskve_s4_20261215.out, m1_dmkerr_20261215.out, m1_dmkerr_s4_20261215.out.) The generators rewrite their cmd_*.txt with
# this run's temporary paths (IMGDIR: one fixed place per case, so both sides run the same script text); the
# committed ones are put back at the end. Known, not ours to match: the SP warm.asm's routine records at the
# handler's entry is 2 lower under ours (the ROM is entered one word deeper: $DBFC, Microsoft's $DBFE); abort's
# mode E (the direct-form control: the ROM jumps through the routine's own bytes as an address) is undefined under
# both, and differs from its step on.
#   bash probes/dos/runs/m1_errors.sh [case ...]
#   SUF=_s4  names ours' raw outputs m1_<case>_s4_20261215.out: slice 4's rerun after the layout change (verdicts as
#            committed: evidence/m1_errors_s4_20261215.out), leaving slice 3's in place
set -u
cd "$(dirname "$0")/../../.."
make -s dos > /dev/null || exit 1
T="${ZEROBAS_DOS_TMP:-/tmp/zerobas-dos}/m1err"; rm -rf $T; mkdir -p $T/files $T/ms $T/ours
cp build/MSXDOS.SYS $T/files/
for c in ${@:-diskve abort badmedia badmedia_A dmkerr badfat}; do
  sc=$c; ans=""; mach="CF HB M2"
  if [ $c = badmedia_A ]; then sc=badmedia; ans=A; mach=CF; fi
  IMGDIR=$T/img_$c REC=$T/ms OUT=$T/ms_$c.out ANS=$ans MACH="$mach" bash probes/dos/runs/$sc.sh $mach > /dev/null 2>&1
  IMGDIR=$T/img_$c SUBJECT=$T/files REC=$T/ours OUT=evidence/m1_${c}${SUF:-}_20261215.out ANS=$ans MACH="$mach" \
    bash probes/dos/runs/$sc.sh $mach > /dev/null 2>&1
  for j in $T/ms/*.json; do
    b=$(basename $j)
    echo "######## $c: ${b%.json}"
    python3 tools/compare_recorded.py --wording src/wording.json $j $T/ours/$b $mach 2>&1
    mv $j $T/ms_$b
  done
done
git checkout -q -- probes/dos/runs/cmd_diskve.txt probes/dos/runs/cmd_abort.txt probes/dos/runs/cmd_badmedia.txt \
  probes/dos/runs/cmd_badmedia_A.txt probes/dos/runs/cmd_badfat.txt probes/dos/runs/cmd_dmkerr_*.txt
