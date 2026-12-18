#!/usr/bin/env bash
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
#
# D-M3CBIOS: cmd_progenv's step 14 (PROGENV 4, DIRIO polled, then Ctrl-C) ends in BREAK under ours on zerobas's disk
# ROM and returns 03 under Microsoft's -- but only after PROGENV 2 and 3. Which earlier step it takes: sessions of
# PROGENV.COM with a chosen list of cases (default "4", "2 4", "3 4", "2 3 4"), both pairs, on ZBDOS_$ZB_REV.
#   bash probes/dos/runs/m3_progenv4.sh ["case list" ...]
set -u
cd "$(dirname "$0")/../../.."
REV=${ZB_REV:-d11245c65}
T="${ZEROBAS_DOS_TMP:-/tmp/zerobas-dos}/m3_progenv4"
rm -rf $T; mkdir -p $T/files
make -s dos || exit 1
cp build/MSXDOS.SYS build/COMMAND.COM $T/files/
M=$(python3 -u probes/dos/zb_machine.py $REV | sed -n 's/^machine \([^:]*\):.*/\1/p')
[ -n "$M" ] || { echo "no machine built"; exit 1; }
export CB_MACHINE=$M
F=$(grep '^F:' probes/dos/runs/cmd_progenv.txt)
[ $# -gt 0 ] || set -- "4" "2 4" "3 4" "2 3 4"
for list in "$@"; do
  s=$T/s.txt; { echo "$F"; for c in $list; do printf 'K:PROGENV %s\\r\nU:W\nK:\\x03\nS:\nP:\n' $c; done; } > $s
  for who in ms ours; do
    sub=(); [ $who = ours ] && sub=(--subject $T/files)
    python3 -u probes/dos/session_probe.py CB --base cb ${sub[@]+"${sub[@]}"} --script $s --record $T/$who.json > $T/$who.log 2>&1
  done
  echo "######## cases $list"
  python3 tools/compare_recorded.py --wording src/wording.json $T/ms.json $T/ours.json CB 2>&1
done
