#!/usr/bin/env bash
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
#
# D-M3CBIOS, cmd_more: Microsoft's TYPE of a 400-line file makes one random block read (27h) and then prints; ours
# read 128 bytes at a time, printing between reads -- where a typed Ctrl-C can be lost (a key typed during a disk
# read). How does Microsoft's TYPE read? On the CF-3300 under Microsoft's files and under both ours: TYPE of our
# 11,201-byte M.TXT and of our 60,001-byte B.TXT (lines of 28 X's, then Ctrl-Z): SETDTA's DE, RDBLK's DE (the FCB)
# and HL (the count) at the crossing, the count returned (ZB_REGS: the next call's registers are not used), and how
# many characters are printed between reads.
#   DOSDISK=... bash probes/dos/runs/type_read.sh
# Output as committed: scratchpad/type_read_20261217.out (the run after the fix; before it, ours: 128 bytes per read)
set -u
cd "$(dirname "$0")/../../.."
T="${ZEROBAS_DOS_TMP:-/tmp/zerobas-dos}/type_read"
mkdir -p "$T"
python3 - "$T" <<'PY'
import sys
t = sys.argv[1]
m = "".join(f"LINE {i:04d} OF THE LONG FILE\\r\\n" for i in range(1, 401)) + "\\x1a"
b = "X" * 28 + "\\r\\n"
big = b * 2000 + "\\x1a"
open(f"{t}/st.txt", "w").write(f'F:M.TXT="{m}"\nF:B.TXT="{big}"\nS:\nK:\\r\nP:\nT:TYPE M.TXT\nT:TYPE B.TXT\nW:60\nP:\n')
PY
for who in reference build; do
  if [ $who = build ]; then sub="--subject build"; else sub=""; fi
  ZB_REGS=1 python3 -u probes/dos/session_probe.py CF $sub --script $T/st.txt > $T/$who.log 2>&1
  echo "######## $who"
  # the calls from the first TYPE on: SETDTA, FOPEN, RDBLK with DE / HL; console output counted per run
  awk '/T:TYPE M.TXT/{f=1} /^-- disk/{f=0} f' $T/$who.log | grep -E '^-- step|^CL .*0005 C=' |
    awk '/^-- step/{if (n) print "      out x" n; n=0; sub(/\(t=.*/,""); print; next}
         $4 ~ /C=0[29]/ {n++; next}
         {if (n) print "      out x" n; n=0; s="     "; for (i=4;i<=NF;i++) if ($i ~ /^(C|DE|HL)=/) s=s" "$i; print s}
         END {if (n) print "      out x" n}'
done
