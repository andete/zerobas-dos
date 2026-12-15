#!/usr/bin/env bash
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
#
# M1 slice 4: cmd_more under ours -- Microsoft's MSXDOS.SYS prints "^C" after a CTRL+STOP in COPY's printer wait, a
# CTRL+STOP at the prompt and a Ctrl-C in TYPE's output; ours printed none. Our own code traced (session_probe
# --trace): the BDOS calls, our Ctrl-C handler (brk), the warm boot, around each key. Found: the handler was
# entered again from inside its own "^C" while CTRL+STOP was still held (SP 16 lower each time); it now waits for
# the release first.
#   bash probes/dos/runs/m1_more.sh [machines]        default M2
# Output as committed: scratchpad/m1_more_20261215.out
set -u
cd "$(dirname "$0")/../../.."
T="${ZEROBAS_DOS_TMP:-/tmp/zerobas-dos}/more"; rm -rf $T; mkdir -p $T/s
make -s dos > /dev/null || exit 1
cp build/MSXDOS.SYS $T/s/
grep "^F:" probes/dos/runs/cmd_more.txt > $T/script.txt
printf 'P:\nQ:COPY T1.TXT PRN\nS:\nX:stop\nS:\nP:\nQ:COPY T1.TXT AUX\nS:\nX:stop\nS:\nP:\nK:TYPE LONG.TXT\\r\nU:OF THE LONG FILE\nK:\\x03\nS:\nP:\n' >> $T/script.txt
for m in ${@:-M2}; do
  ZB_TRACE_TIME=1 ZB_TRACE_EXTRA="${EXTRA:-brk r_wboot}" python3 -u probes/dos/session_probe.py $m --subject $T/s \
      --trace build/msxdos.sym --rows 4 --script $T/script.txt > $T/$m.log 2>&1
  echo "===== $m"
  # the handler's wait for CTRL+STOP's release enters brk again per BREAKX (IX = $00B7): folded into a count
  grep -E "^-- step|^TR|^   \|" $T/$m.log | grep -vE "BDOS C=0[29] |ROM A=" | uniq \
    | awk '/ brk .*IX=00B7/ { n++; next } n { print "   (brk again while CTRL+STOP is held: x" n ")"; n = 0 } { print }' \
    | head -${LINES_OUT:-200}
done
