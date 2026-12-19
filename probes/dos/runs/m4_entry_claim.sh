#!/usr/bin/env bash
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
#
# 2026-12-19 (docs review, program-environment.md: "a program's IY there was not recorded"): the registers a program
# gets at its entry when MSX-DOS sits one or two pages lower -- args_probe.py's ARGS.COM (one line "ARGS") with a
# cartridge of ours claiming N bytes before the disk ROM (--claim; 200 = one page, 473 = two, as m4_cmdplace.sh), under
# Microsoft's pair and both ours.
#   bash probes/dos/runs/m4_entry_claim.sh       machines: M4_MACHINES (default "M2 CF"); claims: M4_CLAIMS
# Output as committed: evidence/review_measure_20261219.out (its first part)
set -u
cd "$(dirname "$0")/../../.."
T="${ZEROBAS_DOS_TMP:-/tmp/zerobas-dos}/m4_entry_claim"; rm -rf $T; mkdir -p $T/both
make -s dos > /dev/null || exit 1
cp build/MSXDOS.SYS build/COMMAND.COM $T/both/
for n in ${M4_CLAIMS:-0 200 473}; do
  for who in microsoft ours; do
    sub=""; [ $who = ours ] && sub="--subject $T/both"
    echo "######## $who, claim $n"
    python3 -u probes/dos/args_probe.py ${M4_MACHINES:-M2 CF} --line ARGS --claim $n $sub 2>&1 | grep -E '^=====|regs|claim|NO LOG|did not run'
  done
done
