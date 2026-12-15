#!/usr/bin/env bash
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
#
# judge again, without running anything, every recorded script's latest answers of ours (subject.sh's subject_rec)
# against the recorded answers -- after a comparator change. Output: scratchpad/m1_judge_20261215.out
#   bash probes/dos/runs/m1_judge.sh [scripts]       default: every tests/recorded/*.json
set -u
cd "$(dirname "$0")/../../.."
T="${ZEROBAS_DOS_TMP:-/tmp/zerobas-dos}/subject_rec"
for f in ${@:-$(ls tests/recorded/*.json | xargs -n1 basename | sed 's/\.json$//')}; do
  [ -f $T/$f.json ] || { printf "%-18s (no answers of ours: run subject.sh %s)\n" $f $f; continue; }
  printf "%-18s " $f
  python3 tools/compare_recorded.py --wording src/wording.json tests/recorded/$f.json $T/$f.json | tr '\n' ' '; echo
done
