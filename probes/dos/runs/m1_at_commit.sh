#!/usr/bin/env bash
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
#
# A regression check: our MSXDOS.SYS as built at an earlier commit (a temporary git worktree), run through one of the
# error scripts (SUBJECT / OUT, see m1_errors.sh), the dmkerr / badfat N= and R= lines shown.
#   MACH=CF bash probes/dos/runs/m1_at_commit.sh REV SCRIPT       e.g. HEAD dmkerr
set -u
cd "$(dirname "$0")/../../.."
rev=$1; sc=$2
W="${ZEROBAS_DOS_TMP:-/tmp/zerobas-dos}/wt_$rev"; rm -rf "$W"; git worktree prune
git worktree add -q --detach "$W" "$rev" || exit 1
(cd "$W" && make -s dos > /dev/null) || exit 1
T="${ZEROBAS_DOS_TMP:-/tmp/zerobas-dos}/atc"; rm -rf $T; mkdir -p $T; cp "$W/build/MSXDOS.SYS" $T/
echo "######## $sc on MSXDOS.SYS at $(git rev-parse --short $rev)"
SUBJECT=$T OUT=$T/out MACH=${MACH:-CF} bash probes/dos/runs/$sc.sh ${MACH:-CF} > /dev/null 2>&1
grep -E "^######## case|^=====|N=|R=" $T/out | uniq
git worktree remove --force "$W"
git checkout -q -- probes/dos/runs/cmd_*.txt
