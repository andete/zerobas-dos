#!/usr/bin/env bash
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
#
# M4 (corpus program 0396e87a00 on the NMS 8250): after CALL SYSTEM with the disk ROM's RAM lower, Microsoft's
# MSXDOS.SYS runs lower. Does BASIC's CLEAR (HIMEM) alone do it, and by how much? m4_reloc.txt: CLEAR 200,&HDC00 /
# &HD800 / &HC000, each followed by CALL SYSTEM. Recorded: the crossings into $4030 / $50A9 (contract B: target and
# registers, while page 1 shows the disk ROM), each $0005 call's registers (SP: COMMAND.COM's stack), and the prompt
# lines. Under ours only our own trace (the start at $0100 from the step after each RDBLK of a CALL SYSTEM).
#   bash probes/dos/runs/m4_reloc.sh        machines: M4_MACHINES (default M2); the disk ROM's slot per machine
# Output as committed: scratchpad/m4_reloc_20261216.out
set -u
cd "$(dirname "$0")/../../.."
T="${ZEROBAS_DOS_TMP:-/tmp/zerobas-dos}/m4_reloc"; rm -rf $T; mkdir -p $T/both
make -s dos > /dev/null || exit 1
cp build/MSXDOS.SYS build/COMMAND.COM $T/both/
slot() { case $1 in CF) echo "3 2";; M2) echo "3 3";; HB) echo "2 0";; M5) echo "3 3";; esac; }
for m in ${M4_MACHINES:-M2}; do
  for who in ${M4_PAIRS-microsoft ours}; do
    sub=""; [ $who = ours ] && sub="--subject $T/both --trace build/resident.sym"
    ZB_ROMENTRY="$(slot $m):4030,50A9" ZB_REGS=1 python3 -u probes/dos/session_probe.py $m $sub --rows 3 \
      --script probes/dos/runs/m4_reloc.txt > $T/${m}_$who.log 2>&1
    echo "######## $m, $who (rc $?)"
    grep -E "^-- step|^   \||^CL .*(ROM |0005 C=0A)|^TR (WBOOT|LOAD)" $T/${m}_$who.log | cut -c1-150 \
      | awk '/0005 C=0A/{k=$0; sub(/ t=[0-9.]+/,"",k); sub(/HL=[0-9A-F]+/,"",k); if (k==last) next; last=k} {print}'
  done
done
