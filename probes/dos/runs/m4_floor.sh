#!/usr/bin/env bash
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
#
# D-M4RELOC: where Microsoft's MSXDOS.SYS / COMMAND.COM place themselves against the bottom of the disk ROM's RAM.
# FL.COM (m4_floor.asm, ours) writes a floor into $F34B and prints $4030's answer ("F=HHHH"); then BASIC and CALL
# SYSTEM start MSXDOS.SYS again. Recorded per floor: FL's answer before and after the restart, the $4030 / $50A9
# crossings of the restart (ZB_ROMENTRY: contract B, target and registers) and the first BUFIN call's registers
# (SP: COMMAND.COM's stack, DE: its buffer). Microsoft's pair only (ours stops at its floor check, D-M4RELOC).
#   bash probes/dos/runs/m4_floor.sh        machines: M4_MACHINES (default M2); floors: M4_FLOORS
# Output as committed: scratchpad/m4_floor_20261216.out
set -u
cd "$(dirname "$0")/../../.."
T="${ZEROBAS_DOS_TMP:-/tmp/zerobas-dos}/m4_floor"; rm -rf $T; mkdir -p $T
pasmo probes/dos/runs/m4_floor.asm $T/fl.com > /dev/null || exit 1
HEX=$(xxd -p $T/fl.com | tr -d '\n')
slot() { case $1 in CF) echo "3 2 8B";; M2|M5) echo "3 3 8F";; HB) echo "2 0 02";; esac; }
for m in ${M4_MACHINES:-M2}; do
  set -- $(slot $m); sl="$1 $2"; id=$3
  { echo "F:FL.COM=$HEX"; printf 'Q:FL %s\nP:\n' $id
    for x in ${M4_FLOORS:-DB80}; do
      printf 'Q:FL %s %s\nP:\nQ:BASIC\nQ:CALL SYSTEM\nP:\nQ:FL %s\nP:\n' $x $id $id; done; } > $T/$m.txt
  ZB_ROMENTRY="$sl:4030,50A9" ZB_REGS=1 python3 -u probes/dos/session_probe.py $m --rows 3 --script $T/$m.txt \
    > $T/$m.log 2>&1
  echo "######## $m, Microsoft's pair (rc $?)"
  awk '/^-- step/{st=$0} /^   \|.*F=[0-9A-F]{4}/{if (st!=last) {print st; last=st}; print}
       /^CL .*ROM (4030|50A9)/{print; c=1} /^CL .*0005 C=0A/{if (c) {print; c=0}}' $T/$m.log | cut -c1-150
done
