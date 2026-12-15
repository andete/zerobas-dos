#!/usr/bin/env bash
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
#
# M1 slice 3: RDSEQ under ours stopped after one record (dmkerr G 4: N=01 where Microsoft's gives N=20).
# probes/dos/rdseq.asm opens a 3-record file of ours and reads it with RDSEQ three times, printing A and its own FCB's
# bytes 12-36 after each call -- under ours (build/) and under Microsoft's MSXDOS.SYS, one after the other.
#   bash probes/dos/runs/m1_rdseq.sh [machines]        default M2 (80 columns)
# Output as committed: scratchpad/m1_rdseq_20261215.out (the build with $F306 set: all three records read)
#
# The experiments that found the cause, each a build of ours or of rdseq.asm with one change (the finding:
# rom-surface.md, "$F306"); with the cell left 00h ours read one record and then A = 01h:
#   RDF=0       ours writes 00h to $F306 (--equ RDF0=1) before each entry (the default writes 01h): one record -- the cause
#   RDA=22h     ours enters the FCB functions with A = 22h (Microsoft's A at RDSEQ's entry): still one record
#   RDN=33      ours copies 33 FCB bytes in for RDSEQ, not 37: still one record
#   RDS=1       ours enters the ROM at SP = $DBFE (Microsoft's) with r_disp's return address kept in a cell: still one
#   RDX=1       ours sends RDSEQ through $F37D with its FCB copy, not by RET into $4775: three records
#   VIAF37D=1   rdseq.asm calls $F37D itself, not $0005: three records under both
#   RDHL=n      rdseq.asm calls every RDSEQ with HL = n (0 and 2 tried): HL is not it
# RDA / RDN / RDS / RDX / RDF build ours from the sources as of commit 0e7d913, which still had those switches (and
# more room, msxdos.inc: CODEEND); slice 4 removed them when the dispatcher changed.
# XING=1 runs Microsoft's side only, through bdosmap_probe.py (rows 1 FOPEN, 2-4 RDSEQ; ruling 2026-12-03): the
# registers at each entry by RET (SP included), and the addresses MSXDOS.SYS's own code writes from $4030's floor up
# (the address and the writer's class, never a value). As committed: scratchpad/m1_rdseq_xing_20261215.out
set -u
cd "$(dirname "$0")/../../.."
if [ -n "${XING:-}" ]; then
  python3 -u probes/dos/bdosmap_probe.py --com rdseq.asm --equ ROWS=1 ${@:-M2} 2>&1 \
    | grep -E "^=====|-by-RET->.(4462|4775):|^     [0-9]+ (kernel|page0) [0-9A-F]{4}  x"
  exit 0
fi
T="${ZEROBAS_DOS_TMP:-/tmp/zerobas-dos}/rdseq"; rm -rf $T; mkdir -p $T/s
EQU="${RDA:+--equ RDA=$RDA} ${RDN:+--equ RDN=$RDN} ${RDX:+--equ RDX=1} ${RDS:+--equ RDS=1} ${RDF:+--equ RDF0=1}"
if [ -n "${EQU// /}" ]; then
  mkdir -p $T/src && git archive 0e7d913 | tar -x -C $T/src || exit 1
  make -s -C $T/src dos PASMO="pasmo $EQU" > /dev/null 2>&1 || exit 1
  cp $T/src/build/MSXDOS.SYS $T/s/
fi
make -s dos > /dev/null || exit 1
[ -f $T/s/MSXDOS.SYS ] || cp build/MSXDOS.SYS $T/s/
(cd probes/dos && pasmo ${VIAF37D:+--equ VIAF37D=1} ${RDHL:+--equ RDHL=$RDHL} rdseq.asm $T/RDSEQ.COM > /dev/null 2>&1) \
  || exit 1
R=$(python3 -c "import sys; print(open(sys.argv[1],'rb').read().hex().upper())" $T/RDSEQ.COM)
B=$(python3 -c "print(''.join('R%02d'%i + 'x'*125 + '\\\\r\\\\n' for i in range(3)))")
for who in ours microsoft; do
  sub=""; [ $who = ours ] && sub="--subject $T/s"
  echo "######## $who${EQU// /}${VIAF37D:+ VIAF37D}${RDHL:+ RDHL=$RDHL}"
  python3 -u probes/dos/session_probe.py ${@:-M2} $sub --rows 22 --steps "F:RDSEQ.COM=$R" "F:BAD.TXT=\"$B\"" "P:" \
    "T:RDSEQ" 2>&1 | awk '/^=====/{print} /^-- step 1:/{p=1} p && /^   \|/{sub(/^   \|  /,""); print}' | grep -v "^A>"
done
