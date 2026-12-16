#!/usr/bin/env bash
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
#
# DIR at narrow widths (cmd_open_misc: at MODE 1 Microsoft's DIR line has no size column): MODE n, then DIR T1.TXT
# and DIR /W, for n = 1..21; per width the characters DIR sends by CONOUT (C = 02h, E the character: calls at the
# crossing), as text. Microsoft's pair.
# Result: the size only when the cursor, after the 12-character name, is not at a row's start and 8 columns are
# left on its row: widths 21, 20, 11, 10 show it; 19-13, 12 (the name ends a row), 9-1 do not (CF-3300).
# Output: scratchpad/m2_dirnarrow_20261216.out
set -u
cd "$(dirname "$0")/../../.."
T=${ZEROBAS_DOS_TMP:-/tmp/zerobas-dos}/m2_dirnarrow; rm -rf $T; mkdir -p $T
for m in ${@:-CF M2}; do
  { echo 'F:T1.TXT="HELLO\r\n\x1a"'
    for n in 21 20 19 18 17 16 15 14 13 12 11 10 9 8 7 6 5 4 3 2 1; do
      echo "T:MODE $n"; echo "T:DIR T1.TXT"; echo "T:DIR T1.TXT /W"; done
    echo "T:MODE 40"
  } > $T/$m.txt
  echo "######## $m"
  ZB_CALLS=1 python3 -u probes/dos/session_probe.py $m --rows 2 --script $T/$m.txt > $T/$m.log 2>&1
  python3 - $T/$m.log <<'P'
import re, sys
# a step's calls come before its "-- step" line (session_probe prints the header when the step ends)
out = []
for l in open(sys.argv[1]):
    if l.startswith("-- step"):
        step = l.strip()[8:]
        print("%-34s %s" % (step[:34], "".join(out).replace("\r", "{CR}").replace("\n", "{LF}")))
        out = []
    m = re.match(r"CL t=\S+ \S+ C=(02|09) DE=(....)", l)
    if m: out.append(chr(int(m.group(2)[2:], 16)) if m.group(1) == "02" else "{STROUT}")
P
done
