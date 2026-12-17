#!/usr/bin/env bash
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
#
# M4: the registers a program gets at its entry, under Microsoft's pair and both ours (args_probe.py's ARGS.COM, one
# line "ARGS"): the corpus sweep's divergent programs part before any call or outside read.
#   bash probes/dos/runs/m4_entry.sh            machines: M4_MACHINES (default CF HB M2)
# Output as committed: scratchpad/m4_entry_20261217.out
set -u
cd "$(dirname "$0")/../../.."
T="${ZEROBAS_DOS_TMP:-/tmp/zerobas-dos}/m4_entry"; rm -rf $T; mkdir -p $T/both
make -s dos > /dev/null || exit 1
cp build/MSXDOS.SYS build/COMMAND.COM $T/both/
for who in microsoft ours; do
  sub=""; [ $who = ours ] && sub="--subject $T/both"
  echo "######## $who"
  python3 -u probes/dos/args_probe.py ${M4_MACHINES:-CF HB M2} --line ARGS $sub 2>&1 | grep -E '^=====|regs'
done
