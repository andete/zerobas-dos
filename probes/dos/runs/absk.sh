#!/usr/bin/env bash
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
#
# phase0-f37d rule 18 under our MSXDOS.SYS (it keeps SLTTBL in step): absk.asm's absolute sectors through $0005 and
# $F37D, buffers in pages 2, 0, 3, with Microsoft's COMMAND.COM; then the same under Microsoft's MSXDOS.SYS (control).
# Output as committed: scratchpad/absk_20261215.out
set -u
cd "$(dirname "$0")/../../.."
make -s dos || exit 1
T="${ZEROBAS_DOS_TMP:-/tmp/zerobas-dos}/absk"; rm -rf $T; mkdir -p $T/ours
cp build/MSXDOS.SYS $T/ours/
(cd probes/dos && pasmo absk.asm $T/ABSK.COM > /dev/null) || exit 1
hex=$(xxd -p $T/ABSK.COM | tr -d '\n')
for who in ours microsoft; do
  echo "######## MSXDOS.SYS: $who"
  sub=""; [ $who = ours ] && sub="--subject $T/ours"
  python3 -u probes/dos/session_probe.py ${@:-CF M2 HB} $sub --rows 10 --steps "F:ABSK.COM=$hex" "P:" "T:ABSK"
done
