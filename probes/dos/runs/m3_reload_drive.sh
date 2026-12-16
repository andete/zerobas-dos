#!/usr/bin/env bash
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
#
# D-M3CBIOS, cmd_reload_drive on C-BIOS 0.34's disk machine (CB): Microsoft's pair asks for drive B at A:TINY there
# (never on the four references); both ours do not. Which half: the script under M1 (our MSXDOS.SYS, Microsoft's
# COMMAND.COM) and M2 (Microsoft's MSXDOS.SYS, our COMMAND.COM) on CB, from the base disk as recorded, each judged
# against tests/recorded_cb/cmd_reload_drive.json (the "information" rows: the disk rows name the test disk's files).
# Part 2: the crossings at A:TINY. Part 3: SFIRST's DTA drive byte on the CF-3300 and CB (m3_sfdrive.txt, m3_sf.asm).
#   bash probes/dos/runs/m3_reload_drive.sh [SCRIPT]      M3_HALVES_ONLY=1: the halves alone (m3_halves_20261216.out)
# Output as committed: scratchpad/m3_reload_drive_20261216.out
set -u
cd "$(dirname "$0")/../../.."
s=${1:-cmd_reload_drive}
T="${ZEROBAS_DOS_TMP:-/tmp/zerobas-dos}/m3_halves"
make -s dos > /dev/null || exit 1
for half in "M1 MSXDOS.SYS" "M2 COMMAND.COM"; do
  set -- $half
  rm -rf $T/$1; mkdir -p $T/$1/files; cp build/$2 $T/$1/files/
  python3 -u probes/dos/session_probe.py CB --base cb --subject $T/$1/files --script probes/dos/runs/$s.txt \
      --record $T/$1/$s.json > $T/$1/$s.log 2>&1
  echo "######## $s $1 (ours: $2)"
  python3 tools/compare_recorded.py --wording src/wording.json tests/recorded_cb/$s.json $T/$1/$s.json CB 2>&1 \
      | grep -v "^   effect"
done
[ -n "${M3_HALVES_ONLY:-}" ] && exit 0                  # M3_HALVES_ONLY=1: part 1 only (any SCRIPT)
# Part 2: the crossings at A:TINY (m3_tiny.txt) under Microsoft's pair (the test disk copy) and both ours (--base cb):
# C, DE, the registers, the SFIRST FCB (ruling 2026-12-16) -- lines "CL", from B: to TINY's own call.
rm -rf $T/both; mkdir -p $T/both; cp build/MSXDOS.SYS build/COMMAND.COM $T/both/
for who in microsoft ours; do
  sub=""; [ $who = ours ] && sub="--subject $T/both --base cb"
  ZB_CALLS=1 ZB_REGS=1 ZB_FCB=1 python3 -u probes/dos/session_probe.py CB $sub --script probes/dos/runs/m3_tiny.txt \
      > $T/tiny_$who.log 2>&1
  echo "######## A:TINY, $who"
  awk '/^-- step/{print} /CL /{print "   " $0}' $T/tiny_$who.log | sed -n '/step 0/,/step 2/p' | grep -v CHPUT
done
# Part 3: SF.COM under Microsoft's pair, on Microsoft's disk ROM (CF) and zerobas's (CB): the screen at the end
pasmo probes/dos/runs/m3_sf.asm $T/sf.com || exit 1
[ "$(xxd -p $T/sf.com | tr -d '\n')" = "$(sed -n 's/^F:SF.COM=//p' probes/dos/runs/m3_sfdrive.txt)" ] || { echo "m3_sf.asm and m3_sfdrive.txt differ"; exit 1; }
for m in CF CB; do
  python3 -u probes/dos/session_probe.py $m --rows 10 --script probes/dos/runs/m3_sfdrive.txt > $T/sf_$m.log 2>&1
  echo "######## SF.COM on $m"
  awk '/^-- step/{s=$0} /^   \|/{l[s]=l[s] "\n" $0} END{print s; print l[s]}' $T/sf_$m.log | grep -v "^   |\s*$" | sed '/^$/d' \
      | sed -n '1p; /^   |  A>SF$/,$p'                    # from our first command: no line of Microsoft's banner
done
