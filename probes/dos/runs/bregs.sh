#!/usr/bin/env bash
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
#
# zerobas's report of 2026-12-20 (its D-DOSCIBDOS): the registers $0005 hands back, and a program's entry and the
# memory past its file, under four pairs -- Microsoft's (ms), our MSXDOS.SYS with Microsoft's COMMAND.COM 1.11 (sys),
# Microsoft's MSXDOS.SYS with our COMMAND.COM (cmd), both ours (both) -- on the CF-3300, the NMS 8250 and C-BIOS 0.35
# (zerobas's disk ROM), each booted from the same blank base disk (--base cb). probes/dos/bregs.asm: BREGS 0 the
# entry, 1-4 the calls, one row each: "fn A F BC DE HL IX IY" after the call (markers in: B 77h, HL A55Ah, IX 1357h,
# IY 2468h, DE 9BDFh where not an input).
#   DOSDISK=... DOSCMD=... bash probes/dos/runs/bregs.sh [machines]
# Output as committed: evidence/bregs_20261220.out (before the D-BDOSREGS fixes; after: regs101_20261220.out)
set -u
cd "$(dirname "$0")/../../.."
T="${ZEROBAS_DOS_TMP:-/tmp/zerobas-dos}/bregs"; rm -rf $T; mkdir -p $T/sys $T/cmd $T/both
make -s dos > /dev/null || exit 1
cp build/MSXDOS.SYS $T/sys/; cp build/COMMAND.COM $T/cmd/; cp build/MSXDOS.SYS build/COMMAND.COM $T/both/
(cd probes/dos && pasmo bregs.asm $T/BREGS.COM > /dev/null 2>&1) || exit 1
P=$(python3 -c "import sys; print(open(sys.argv[1],'rb').read().hex().upper())" $T/BREGS.COM)
for m in ${@:-CF M2 CB}; do
  for who in ms sys cmd both; do
    sub=""; [ $who != ms ] && sub="--subject $T/$who"
    echo "######## $m $who"
    python3 -u probes/dos/session_probe.py $m --base cb $sub --rows 24 \
        --steps "F:BREGS.COM=$P" "S:" "K:\r" "P:" "T:MODE 40" "T:BREGS 0" "T:BREGS 1" "T:BREGS 2" "T:BREGS 3" "T:BREGS 4" > $T/$m.$who.log 2>&1
    awk '/^-- step [4-8]:/ {f=0; if (seen[$3]++) next; print; f=1; next} /^-- (step|disk)/{f=0} f' $T/$m.$who.log \
      | grep -E "^-- step|^   \|[0-9A-F]{2}" | sed 's/  (t=.*//'
    grep -c TIMEOUT $T/$m.$who.log | sed 's/^/timeouts: /'
  done
done
