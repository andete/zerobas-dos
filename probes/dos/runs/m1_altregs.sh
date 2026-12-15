#!/usr/bin/env bash
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
#
# M1 slice 4 (room for COMMAND.COM's batch area, $D613-$D6D4): which registers the page-0 RDSLT, CALSLT and CALLF
# keep -- the alternates, IX, IY -- under Microsoft's MSXDOS.SYS and under ours (build/). probes/dos/altregs.asm.
#   bash probes/dos/runs/m1_altregs.sh [machines]       default CF HB M2
# Output as committed: scratchpad/m1_altregs_20261215.out
set -u
cd "$(dirname "$0")/../../.."
T="${ZEROBAS_DOS_TMP:-/tmp/zerobas-dos}/altregs"; rm -rf $T; mkdir -p $T/s
make -s dos > /dev/null || exit 1
cp build/MSXDOS.SYS $T/s/
(cd probes/dos && pasmo altregs.asm $T/ALTREGS.COM > /dev/null) || exit 1
printf 'F:ALTREGS.COM=%s\nT:ALTREGS\n' "$(xxd -p $T/ALTREGS.COM | tr -d '\n')" > $T/s.txt
for who in microsoft ours; do
  sub=""; [ $who = ours ] && sub="--subject $T/s"
  echo "######## $who      AF'  BC'  DE'  HL'  IX  / +  IY   BC   DE   HL"
  python3 -u probes/dos/session_probe.py ${@:-CF HB M2} $sub --rows 8 --script $T/s.txt 2>&1 \
    | awk '/^=====/{print} /^   \|  [RCF+] /{print}' | uniq
done
