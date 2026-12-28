#!/bin/sh
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
# D-DOS2PROG: other people's programs on MSX-DOS 2, and the memory they take. One part:
#   place  where MSXDOS2.SYS goes when a resident program has taken high memory: the original, ours, and whether they differ
#   flag   LOAD_FLAG ($0037) after a program's calls, and calls to $F37D by a program: the original, and how ours differs
#   sweep  every .COM program of the private corpus, the original pair twice and ours
#   disk   the programs with these ids, each with a copy of the disk it came from: sh dos2prog.sh disk ID,ID
#   disks  the corpus's own MSX-DOS 2 disks, started whole on the three kernels
#   trace  the same ids: system calls, and the addresses outside its memory that a program jumps to and reads
#   far    as trace, much further, without the ordinary system calls
#   vary   the same ids, each started at six moments under both: how it ends, on the FS-A1ST and the FS-A1GT
#   DOS2DISK=... DOS2SYS=... [CORPUS_DIR=...] sh probes/dos/runs/dos2prog.sh PART
cd "$(dirname "$0")/../../.."
: "${DOS2DISK:?}" "${DOS2SYS:?}"
[ "$1" = disk ] || [ "$1" = sweep ] || [ "$1" = far ] || [ "$1" = vary ] || make dos2 >/dev/null || exit 1       # (long runs: do not rebuild meanwhile)
T=/tmp/zerobas-dos/dos2prog.$$; mkdir -p "$T/sys"; cp build/MSXDOS2.SYS "$T/sys/"   # ours, with the original's shell
P="python3 -u probes/dos"
case "$1" in
place)
    A="E7B0 E720 E707 E706 E600 E200 DC00 D800 D000 CD80 CC80 CC20"
    for k in ST GT; do
        $P/dos2low_probe.py --on $k $A > "$T/o" & DOS2SUBJECT="$T/sys" $P/dos2low_probe.py --on $k $A > "$T/u"; wait
        cat "$T/o"; sed 's/the original/ours/' "$T/o" | diff - "$T/u" && echo "$k, our MSXDOS2.SYS under the same COMMAND2.COM: the same"
    done
    DOS2SUBJECT=build $P/dos2low_probe.py --on C20 $A ;;
flag)
    for a in "--flag ST C20 GT" ""; do
        $P/dos2f37d_probe.py $a > "$T/o" & DOS2SUBJECT=build $P/dos2f37d_probe.py $a > "$T/u"; wait
        cat "$T/o"; diff "$T/o" "$T/u" && echo "ours: the same"
    done ;;
disks) for k in ST GT C20; do $P/corpus2_probe.py disks --on $k; done ;;
sweep) for r in 1-60 61-120 121-180 181-240; do $P/corpus2_probe.py sweep --only $r; done ;;
disk) $P/corpus2_probe.py sweep --disk --ids "$2" ;;
trace) $P/corpus2_probe.py trace --ids "$2" ;;
far) $P/corpus2_probe.py trace --far --ids "$2" ;;
vary) for k in ST GT; do $P/corpus2_probe.py sweep --disk --vary --on $k --ids "$2" & done; wait ;;
*) sed -n 5,15p "$0"; exit 2 ;;
esac
