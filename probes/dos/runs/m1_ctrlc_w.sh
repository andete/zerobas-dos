#!/usr/bin/env bash
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
#
# M1 slice 4: session_ctrl's Ctrl-C during TYPE (step 12, typed W seconds after TYPE LONG.TXT) on the CF-3300 --
# with $50A9 at every warm boot ours lost it (the whole file typed) where the recorded reference shows ^C. The wait
# varied, under Microsoft's MSXDOS.SYS and under ours: does the Ctrl-C come through ("^C" after the TYPE line)?
#   bash probes/dos/runs/m1_ctrlc_w.sh [machine] [waits]       default CF, "1.1 1.3 1.5 1.7 1.9 2.1"
# Output as committed: scratchpad/m1_ctrlc_w_20261215.out
set -u
cd "$(dirname "$0")/../../.."
T="${ZEROBAS_DOS_TMP:-/tmp/zerobas-dos}/ctrlcw"; rm -rf $T; mkdir -p $T/s
make -s dos > /dev/null || exit 1
cp build/MSXDOS.SYS $T/s/
m=${1:-CF}
for w in ${2:-1.1 1.3 1.5 1.7 1.9 2.1}; do
  awk -v w="$w" 'f == 0 && /^K:TYPE LONG.TXT/ { print; getline; print "W:" w; f = 1; next } { print }' \
      probes/dos/runs/session_ctrl.txt > $T/script.txt
  for side in microsoft ours; do
    sub=(); [ $side = ours ] && sub=(--subject $T/s)
    python3 -u probes/dos/session_probe.py $m ${sub[@]+"${sub[@]}"} --rows 4 --script $T/script.txt > $T/log 2>&1
    r=$(awk '/^-- step 13:/{f=1; next} /^-- step/{f=0} f && /^   \|/' $T/log | tr '\n' '~' | sed 's/   |  //g')
    echo "W=$w $side: $r"
  done
done
