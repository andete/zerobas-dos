#!/usr/bin/env bash
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
#
# cmd_open_date's quirk (DATE.md, open): on the format-1 machine, the empty Enter after "DATE 2001-3-3" (a line that
# does not parse) calls GDATE, then SDATE with DE = D30D, where an Enter after other refusals keeps the date with no
# call. Which failures lead there: lines that stop the parse at different places, as the command's argument and as
# the answer to "Enter new date:", each followed by empty Enters; GDATE / SDATE with every register (calls at the
# crossing, ruling 2026-12-14). Microsoft's pair; with OURS=1, our COMMAND.COM on Microsoft's MSXDOS.SYS (the same
# lines, to set side by side: GDATE as 2A, SDATE with its DE and HL).
# Runs as kept: the defaults, then BAD_CF="85-3- 85- 85-3x 85x 1985-3 85-3" BAD_HB="3-3- 3- 3x 3-3x 3-3-x 3-",
# each also with OURS=1; joined per case by datequirk_join.py.
# Result: no separator after the first field (3, 3x, 2001-3-3; 85, 85x, 12345) leaves a state -- the next empty
# answer: GDATE, SDATE with DE = D30D left over, refused, when the year is last; "Invalid date" with no call when it
# is first; no digit for the year when it is last (3-3-, 3-3-x): SDATE with DE = D355, HL = F459 left over, no GDATE.
# Any other stop leaves none. A line ending after the second field takes the year from GDATE when it is last (3-3,
# 3-3x, 3-123). Ours: the same calls on all 24 cases.
# Output: scratchpad/m2_datequirk_20261216.out
set -u
cd "$(dirname "$0")/../../.."
T=${ZEROBAS_DOS_TMP:-/tmp/zerobas-dos}/m2_datequirk; rm -rf $T; mkdir -p $T
SUB=""
if [ -n "${OURS:-}" ]; then make -s dos || exit 1; mkdir -p $T/files; cp build/COMMAND.COM $T/files/; SUB="--subject $T/files"; fi
for m in ${@:-HB CF}; do
  if [ $m = CF ]; then BAD=${BAD_CF:-"85-3-123 85-3 85 x 85-13-3 12345"}; else BAD=${BAD_HB:-"2001-3-3 3-3 3 x 13-3-85 3-123"}; fi
  { for b in $BAD; do
      echo "Q:DATE $b"; echo 'K:\r'; echo 'K:\r'; echo 'K:\r'; echo "P:"
      echo "Q:DATE"; echo "K:$b\r"; echo 'K:\r'; echo 'K:\r'; echo 'K:\r'; echo "P:"
    done
  } > $T/$m.txt
  echo "######## $m"
  ZB_CALLS=1 ZB_REGS=1 python3 -u probes/dos/session_probe.py $m $SUB --rows 3 --script $T/$m.txt > $T/$m.log 2>&1
  # a step's calls come before its "-- step" line
  python3 - $T/$m.log <<'P'
import re, sys
calls = []
for l in open(sys.argv[1]):
    if l.startswith("CL "):
        x = re.sub(r"^CL t=\S+ \S+ ", "", l.strip())
        mc = re.search(r"C=(..)", x)
        c = mc.group(1) if mc else ""
        if c == "2A":
            calls.append("2A")
        elif c == "2B":
            calls.append("2B " + " ".join(re.findall(r"(?:DE|HL)=\S+", x)))
        elif c in ("09", "0A"):
            calls.append(c)
    elif l.startswith("-- step"):
        print("%-36s %s" % (l.strip()[8:44], " | ".join(calls))); calls = []
P
done
