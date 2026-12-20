#!/usr/bin/env bash
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
#
# C-BIOS 0.35 (2026-12-20, disk ROM = zerobas tag cbios-disk-rom-7): both ours (SUBJECT_CB=1, no Microsoft file) on
# all 28 scripts recorded there (recorded_cb.sh), judged against Microsoft's answers recorded on 0.35.
# Output: evidence/cb035_ours_20261220.out
set -u
cd "$(dirname "$0")/../../.."
out=evidence/cb035_ours_20261220.out
all=$(sed -n 's/^SUITES=\${@:-\(.*\)}$/\1/p' probes/dos/runs/recorded_cb.sh)
SUBJECT_CB=1 bash probes/dos/runs/subject.sh $all > $out.body 2>&1
n=$(echo $all | wc -w | tr -d ' ')
bad=$(awk '/^######## /{s=$2} /^CB: [0-9]+ difference/{print s}' $out.body | sort -u | tr '\n' ' ')
nb=$(echo $bad | wc -w | tr -d ' ')
{ echo "Result: 2026-12-20, both ours on C-BIOS 0.35's disk machine against Microsoft's answers recorded there: $((n - nb)) of $n agree${bad:+; differ: $bad}"
  echo; echo "#### SUBJECT_CB=1 bash probes/dos/runs/subject.sh $all"; cat $out.body; } > $out
rm -f $out.body; head -1 $out
