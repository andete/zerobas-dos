#!/usr/bin/env bash
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
#
# M2 slice 3: the BDOS calls each COPY form makes (ZB_CALLS: the function C and DE at $0005 / $F37D, the interface
# crossing only), Microsoft's COMMAND.COM and ours, on Microsoft's MSXDOS.SYS. Console output calls (02h, 09h) are
# folded into one count per run. Output: scratchpad/m2_copycalls_20261215.out
#   bash probes/dos/runs/m2_copycalls.sh [machine]          default M2 (a clock: the stamps move)
set -u
cd "$(dirname "$0")/../../.."
make -s dos > /dev/null || exit 1
T=${ZEROBAS_DOS_TMP:-/tmp/zerobas-dos}/m2_copycalls; rm -rf $T; mkdir -p $T/sub; cp build/COMMAND.COM $T/sub/
cat > $T/script.txt <<'S'
F:T1.TXT="HELLO\r\nWORLD\r\n\x1a"
F:T2.TXT="SECOND\r\n\x1a"
F:E0.TXT=""
T:COPY T1.TXT C1.TXT
T:COPY T1.TXT+T2.TXT C2.TXT
T:COPY T*.TXT *.BAK
T:COPY E0.TXT E1.TXT
T:COPY NUL E2.TXT
T:COPY T1.TXT CON
K:COPY CON C6.TXT\r
K:ABC\r
K:\x1a\r
P:
T:COPY /B MSXBUNSE.ROM+MSXBUNSE.ROM BIG.DAT
T:COPY BIG.DAT
S
for who in microsoft ours; do
  echo "######## $who"
  sub=(); [ $who = ours ] && sub=(--subject $T/sub)
  ZB_CALLS=1 python3 -u probes/dos/session_probe.py ${1:-M2} --rows 4 ${sub[@]+"${sub[@]}"} --script $T/script.txt > $T/$who.log 2>&1
  # one line per command line (from the BUFIN that read it to the next BUFIN): its calls in order, console output
  # runs folded as "out*N"
  awk '/^CL/ { c=$4; sub("C=","",c); d=$5; sub("DE=","",d)
               if (c == "0A") { if (line != "") print line; line="BUFIN |"; o=0; next }
               if (c == "02" || c == "09") { o++; next }
               if (o) { line=line " out*" o; o=0 }
               line=line " " c "@" d }
       END { if (o) line=line " out*" o; print line }' $T/$who.log | grep -v "^BUFIN | *$" | tail -9
done
