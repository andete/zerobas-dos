#!/usr/bin/env bash
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
#
# 2026-12-20, after zerobas's register report: our MSXDOS.SYS's FCB functions return in Microsoft's order (copy back,
# then the HL rule: BC = 0, HL = 0, A) and our COMMAND.COM starts a program with HL = $5800, as 1.11. Every recorded
# script again: both ours on the four references (tests/recorded/), our MSXDOS.SYS with Microsoft's COMMAND.COM 1.11
# there (the swap), both ours on C-BIOS 0.35 (tests/recorded_cb/); then bregs.sh for the registers.
#   DOSDISK=... DOSCMD=... bash probes/dos/runs/regs101.sh
# Output as committed: evidence/regs101_20261220.out
set -u
cd "$(dirname "$0")/../../.."
ALL=$(ls tests/recorded/*.json | xargs -n1 basename | sed 's/\.json$//')
echo "#### both ours, the references"
SUBJECT_FILES="MSXDOS.SYS COMMAND.COM" bash probes/dos/runs/subject.sh $ALL
echo "#### our MSXDOS.SYS, Microsoft's COMMAND.COM 1.11, the references"
SUBJECT_FILES=MSXDOS.SYS bash probes/dos/runs/subject.sh $ALL
echo "#### both ours, C-BIOS 0.35"
SUBJECT_CB=1 bash probes/dos/runs/subject.sh $(sed -n 's/^SUITES=\${@:-\(.*\)}$/\1/p' probes/dos/runs/recorded_cb.sh)
echo "#### bregs"
bash probes/dos/runs/bregs.sh
