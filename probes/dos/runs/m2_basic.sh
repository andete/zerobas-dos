#!/usr/bin/env bash
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
#
# Slice 5 (build-design 5.1): what Microsoft's COMMAND.COM hands the disk ROM's BASIC entry $4022 -- HL at the jump,
# and the ADDRESSES in COMMAND.COM's memory the ROM then reads (commandcom_probe's KRD; addresses only, ruling
# 2026-12-03) -- for several command lines; and the DE of BUFIN in the same session (a register at the crossing), so
# that the addresses read can be set against the line typed. Run on the CF-3300.
# Result: HL = $D06E at the jump whatever the line, and the ROM reads no address of COMMAND.COM's memory but its
# stack ($D515-$D528, $C1F6-$C1FF, $D342-$D346, $D356); COMMAND.COM wrote the tail $0080 (" HI.BAS": $0080-$0088) and
# the FCBs $005C-$007C first, as for any command -- the file name reaches BASIC there. BUFIN's DE: $D347 (the date
# prompt), then $D356.
# Output: scratchpad/m2_basic_20261216.out
set -u
cd "$(dirname "$0")/../../.."
for line in "BASIC" "BASIC HI.BAS" "BASIC   A:HI.BAS  /X Y"; do
  echo "######## $line"
  python3 -u probes/dos/commandcom_probe.py CF --cmd "tiny=$line" --cmd "dir=CALL SYSTEM" --cmd clobber=DIR 2>&1 |
    awk '/^-- PHASE/{p=$3} p=="tiny" && /^   (OUT|IN |KRD|TRD|TWR)/' | grep -v "0038-interrupt" | cut -c1-220
done
echo "######## BUFIN's DE"
T=${ZEROBAS_DOS_TMP:-/tmp/zerobas-dos}/m2_basic; rm -rf $T; mkdir -p $T
printf 'T:REM\n' > $T/s.txt
ZB_CALLS=1 ZB_REGS=1 python3 -u probes/dos/session_probe.py CF --rows 4 --script $T/s.txt 2>&1 | grep "^CL .*C=0A " | head -3 | cut -c1-200
