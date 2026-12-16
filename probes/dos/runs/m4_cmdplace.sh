#!/usr/bin/env bash
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
#
# D-M4RELOC step 2: where Microsoft's COMMAND.COM 1.08 (and MSXDOS.SYS's own uses of the shared cells) sit when
# MSXDOS.SYS is moved down by a claiming cartridge: commandcom_probe --kcells --claim N at N = 0 (not moved), 200
# (one page) and 473 (two pages), each with a batch file (BT.BAT: TINY, DIR) as the last phase, so the batch cells
# are used. Addresses and crossings only (rulings 2026-12-03 / 12-14); the screens are not printed.
#   bash probes/dos/runs/m4_cmdplace.sh        machines: M4_MACHINES (default "M2 CF"); claims: M4_CLAIMS
# Output as committed: scratchpad/m4_cmdplace_20261216.out
set -u
cd "$(dirname "$0")/../../.."
for m in ${M4_MACHINES:-M2 CF}; do
  for n in ${M4_CLAIMS:-0 200 473}; do
    echo "######## $m, claim $n"
    python3 -u probes/dos/commandcom_probe.py $m --kcells --claim $n --file 'BT.BAT=TINY\r\nDIR\r\n' \
      --cmd after=BT 2>&1 | grep -v "^   |"
  done
done
