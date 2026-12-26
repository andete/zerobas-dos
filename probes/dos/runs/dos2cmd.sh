#!/bin/sh
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
# D-DOS2CMD: our COMMAND2.COM (make dos2) next to the original. One part:
#   calls  which system calls the original makes, command by command (ruling of 2026-12-26, docs/spec-plan.md)
#   rec    every recorded session with ours in the original's place, on the original MSXDOS2.SYS
#   both   the same with both files ours
#   time   the time of single commands, the original's and ours
#   in     what a program finds: the original's answer, then how ours differs
#   deep   shells inside each other until the memory is used up: the original, then ours
#   DOS2DISK=(a 2.20 system disk) DOS2SYS=(the 2.30 + 2.31 pair) DOS2TOOLS=(the tools' folder) sh probes/dos/runs/dos2cmd.sh PART
cd "$(dirname "$0")/../../.."
: "${DOS2DISK:?}" "${DOS2SYS:?}"
make dos2 >/dev/null || exit 1
S=/tmp/zerobas-dos/com2only; mkdir -p $S; cp build/COMMAND2.COM $S/          # ours, without our MSXDOS2.SYS
P="python3 -u probes/dos"
case "$1" in
calls) $P/session2_probe.py calls --brief --on ST all ;;
rec) DOS2SUBJECT=$S $P/session2_probe.py verify all ;;
both) DOS2SUBJECT=build $P/session2_probe.py verify all ;;
time) DOS2SUBJECT=$S $P/dos2cmdtime_probe.py ;;
in)
    t=/tmp/zerobas-dos/dos2cmd.$$
    $P/dos2in_probe.py --com > "$t.o" & DOS2SUBJECT=$S $P/dos2in_probe.py --com > "$t.u"; wait
    cat "$t.o"; echo "== ours (>), where it differs"; diff "$t.o" "$t.u"; rm -f "$t".* ;;
deep) for w in "" $S; do echo "== ${w:+ours}"; ${w:+env DOS2SUBJECT=$w} $P/session2_probe.py show --on ST deep | grep -v '(screen)' | grep -c 'Not enough'; done ;;
*) sed -n 5,12p "$0"; exit 2 ;;
esac
