#!/usr/bin/env bash
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
#
# M2 slice 0: the M0 stub COMMAND.COM (src/command/command.asm) on Microsoft's MSXDOS.SYS shows its line again about
# every 10 s with no key typed (subject_smoke_20261214.out). Every call into $0005 / $F37D (ZB_CALLS: the caller's C
# and DE only) for 40 s, nothing typed, then one key; then stubsp.asm, the same with its own stack. Output: scratchpad/m2_stub_20261215.out
#   bash probes/dos/runs/m2_stub.sh [machines]          default CF
set -u
cd "$(dirname "$0")/../../.."
make -s dos > /dev/null || exit 1
T=${ZEROBAS_DOS_TMP:-/tmp/zerobas-dos}/m2_stub; rm -rf $T; mkdir -p $T/stub/sub $T/stubsp/sub
cp build/COMMAND.COM $T/stub/sub/
(cd probes/dos && pasmo stubsp.asm $T/stubsp/sub/COMMAND.COM) || exit 1      # the stub with its own stack
printf 'W:40\nK:x\nW:5\n' > $T/script.txt
for v in stub stubsp; do
  echo "######## $v"
  ZB_CALLS=1 python3 -u probes/dos/session_probe.py ${@:-CF} --rows 8 --subject $T/$v/sub --script $T/script.txt > $T/$v.log 2>&1
  grep -E "^=====|^-- step|^CL|^   \|" $T/$v.log | uniq -c | sed 's/^ *1 /   /'
done
# the stub again with --trace-cmd on its label loop (the CONIN loop after STROUT): never reached if STROUT never returns
echo "######## stub, --trace-cmd loop"
cp build/command.sym $T/stub/sub/command.sym
ZB_TRACE_CMD="loop" python3 -u probes/dos/session_probe.py ${@:-CF} --rows 4 --subject $T/stub/sub \
    --trace-cmd $T/stub/sub/command.sym --script $T/script.txt > $T/stub_tc.log 2>&1
grep -E "^=====|^-- step|^TC" $T/stub_tc.log | uniq -c | sed 's/^ *1 /   /'
# and on stubsp's (its own stack): reached
(cd probes/dos && pasmo stubsp.asm $T/stubsp/x.com $T/stubsp/sub/command.sym) > /dev/null || exit 1
echo "######## stubsp, --trace-cmd loop"
ZB_TRACE_CMD="loop" python3 -u probes/dos/session_probe.py ${@:-CF} --rows 4 --subject $T/stubsp/sub \
    --trace-cmd $T/stubsp/sub/command.sym --script $T/script.txt > $T/stubsp_tc.log 2>&1
grep -E "^=====|^-- step|^TC" $T/stubsp_tc.log | uniq -c | sed 's/^ *1 /   /'
