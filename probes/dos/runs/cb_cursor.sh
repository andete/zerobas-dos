#!/usr/bin/env bash
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
#
# Is there a cursor at MSX-DOS's prompt? Microsoft's pair and ours, on C-BIOS 0.34's disk machine (CB, zerobas's
# disk ROM, booted from tests/base/) and on the NMS 8250 (M2): the screen's last two non-blank rows once at A> (the
# probe answers the date with Return). A cursor shows as "." after the prompt in the screen dump.
#   make dos && bash probes/dos/runs/cb_cursor.sh
# Output as committed: scratchpad/cb_cursor_20261216.out
set -u
cd "$(dirname "$0")/../../.."
T="${ZEROBAS_DOS_TMP:-/tmp/zerobas-dos}/cb_cursor"
mkdir -p $T/both && cp build/MSXDOS.SYS build/COMMAND.COM $T/both/ && printf 'S:\n' > $T/s.txt
for who in microsoft ours; do
  for m in CB M2; do
    args=(--script $T/s.txt)
    [ $who = ours ] && args+=(--subject $T/both)
    [ $m = CB ] && args+=(--base cb)
    python3 -u probes/dos/session_probe.py $m "${args[@]}" > $T/${who}_$m.log 2>&1
    echo "$who $m: $(awk '/^-- step 0/{f=1} /^-- disk/{f=0} f' $T/${who}_$m.log | grep '^   |' | grep -v '^   |\s*$' | tail -2 | sed 's/^   |  //' | tr '\n' '/')"
  done
done
