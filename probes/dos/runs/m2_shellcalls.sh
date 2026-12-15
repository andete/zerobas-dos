#!/usr/bin/env bash
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
#
# M2, the calls in the references (2026-12-15): what Microsoft's COMMAND.COM prints around the calls where ours
# differs -- the prompt (SELDSK E = FFh, two characters, CURDRV), after BUFIN, DIR /W's entries, the STROUT between
# FOPEN and the read when a program is loaded, DEL / REN with nothing to print. Each $0005 call (function, DE) with
# the characters the console printed between them, as the BIOS's CHPUT entry $00A2 got them (ZB_CHPUT: the
# character only; a control character with the cursor row,column before it). Microsoft's MSXDOS.SYS and COMMAND.COM, then ours on Microsoft's MSXDOS.SYS.
# Output: scratchpad/m2_shellcalls_20261215.out
#   bash probes/dos/runs/m2_shellcalls.sh [machine]          default CF
set -u
cd "$(dirname "$0")/../../.."
make -s dos > /dev/null || exit 1
T=${ZEROBAS_DOS_TMP:-/tmp/zerobas-dos}/m2_shellcalls; rm -rf $T; mkdir -p $T/sub; cp build/COMMAND.COM $T/sub/
cat > $T/script.txt <<'S'
F:FN0.COM=0E00CD0500C9
F:T1.TXT="HELLO\r\n\x1a"
F:T2.TXT="SECOND\r\n\x1a"
T:DEL Q.Q
T:ERASE T2.TXT
T:REN T1.TXT T3.TXT
T:DIR /W
T:FN0
T:B:
T:A:
S
for who in microsoft ours; do
  echo "######## $who"
  sub=(); [ $who = ours ] && sub=(--subject $T/sub)
  ZB_CHPUT=1 python3 -u probes/dos/session_probe.py ${1:-CF} --rows 4 ${sub[@]+"${sub[@]}"} --script $T/script.txt > $T/$who.log 2>&1
  # from the first command line on: calls as "C=xx(DE)" and the characters printed as one quoted run
  python3 - $T/$who.log <<'P'
import sys
line, chars, started = [], "", False
def flush():
    global chars
    if chars:
        line.append('"' + chars + '"')
        chars = ""
for l in open(sys.argv[1]):
    f = l.split()
    if not l.startswith("CL ") or len(f) < 4:
        continue
    if f[2] == "CHPUT":
        a = int(f[3][2:], 16)
        chars += (chr(a) if 32 <= a < 127 and a != 34 else "<%02X>" % a) + ("@%s,%s" % (f[4][2:], f[5][2:]) if a < 32 else "")
        continue
    if f[2] != "0005":
        continue
    c, de = f[3][2:], f[4][3:]
    if c in ("02", "09"):
        continue                    # their characters show as CHPUT's
    flush()
    if c == "0A":
        if started:
            print(" ".join(line))
        line, started = ["BUFIN |"], True
        continue
    line.append(f"{c}({de})" if c in ("0E",) else c)
flush()
print(" ".join(line))
P
done
