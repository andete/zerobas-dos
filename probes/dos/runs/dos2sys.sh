#!/bin/sh
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
# D-DOS2SYS: our MSXDOS2.SYS (make dos2) next to the original, always with the original COMMAND2.COM. One part:
#   in     what MSXDOS2.SYS finds when CALL SYSTEM starts it, and that the original ignores HIMEM
#   shell  what the shell is given and what follows when it ends: the original's answers, then how ours differ
#   call   function calls, parameters and stack in every page; hand: error and abort routines, the BIOS table; time: speed
#   rec    every recorded session with ours in the original's place
#   DOS2DISK=(a 2.20 system disk) DOS2SYS=(the 2.30 + 2.31 pair) DOS2TOOLS=(the tools' folder) sh probes/dos/runs/dos2sys.sh PART
cd "$(dirname "$0")/../../.."
: "${DOS2DISK:?}" "${DOS2SYS:?}"
make dos2 >/dev/null || exit 1
S=/tmp/zerobas-dos/sys2only; mkdir -p $S; cp build/MSXDOS2.SYS $S/          # ours, without our COMMAND2.COM
P="python3 -u probes/dos"
norm() { # registers that only show where each one's stack and buffers are, the copyright line, repeated starts
    sed 's/ DE=[0-9A-F]*//;s/ IX=[0-9A-F]*//;s/ SP=[0-9A-F]*//;s/Copyright (1990) ASCII Corporation/LINE2/;s/zerobas-dos, BSD-2-Clause/LINE2/' "$1" |
        grep -v ": the same$" | awk '/=====/{print;delete s;next} {k=$0; sub(/^ +[0-9]: /,"",k)} !(k in s){print k; s[k]=1}'; }
case "$1" in
in) $P/dos2in_probe.py --basic; for h in E780 E300 DF00; do echo "== HIMEM lowered to $h by the boot sector"; $P/dos2in_probe.py --com --himem=$h ST; done ;;
shell)
    t=${TMPDIR:-/tmp}/dos2sys.$$
    $P/dos2shell_probe.py > "$t.o" & DOS2SUBJECT=$S $P/dos2shell_probe.py > "$t.u"; wait
    norm "$t.o" > "$t.no"; norm "$t.u" > "$t.nu"
    if diff "$t.no" "$t.nu"; then echo "ours: the same in all $(grep -c ===== "$t.nu") runs"; fi
    cat "$t.no"; rm -f "$t".* ;;
call) $P/dos2call_probe.py ;;
hand) $P/dos2hand_probe.py --all ;;
time) $P/dos2time_probe.py ;;
rec) DOS2SUBJECT=$S $P/session2_probe.py verify all ;;
*) sed -n 5,12p "$0"; exit 2 ;;
esac
