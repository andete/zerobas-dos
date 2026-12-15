#!/usr/bin/env bash
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
#
# M1 slice 3: the registers a program gets back from $0005 (and from $F37D, the control), under ours (build/) and
# Microsoft's MSXDOS.SYS: probes/dos/progenv.asm's test 1 ("0005 fn A BC DE HL" lines for VERSION, CURDRV, GDATE,
# GTIME, ALLOC, CONST), on the NMS 8250 (80 columns). EXTRA="--equ RDF=1": ours built with that (resident.asm).
#   bash probes/dos/runs/m1_regs.sh [machines]
# Output as committed: scratchpad/m1_regs_20261215.out
set -u
cd "$(dirname "$0")/../../.."
T="${ZEROBAS_DOS_TMP:-/tmp/zerobas-dos}/regs"; rm -rf $T; mkdir -p $T/s
if [ -n "${EXTRA:-}" ]; then
  make -s -B dos PASMO="pasmo $EXTRA" > /dev/null 2>&1 || exit 1
  cp build/MSXDOS.SYS $T/s/; make -s -B dos > /dev/null 2>&1
fi
make -s dos > /dev/null || exit 1
[ -f $T/s/MSXDOS.SYS ] || cp build/MSXDOS.SYS $T/s/
(cd probes/dos && pasmo progenv.asm $T/PROGENV.COM > /dev/null 2>&1) || exit 1
P=$(python3 -c "import sys; print(open(sys.argv[1],'rb').read().hex().upper())" $T/PROGENV.COM)
for who in ours microsoft; do
  sub=""; [ $who = ours ] && sub="--subject $T/s"
  echo "######## $who${EXTRA:+ ($EXTRA)}"
  python3 -u probes/dos/session_probe.py ${@:-M2} $sub --rows 24 --steps "F:PROGENV.COM=$P" "T:PROGENV 1" 2>&1 \
    | grep -E "^=====|\|  (0005|F37D) "
done
