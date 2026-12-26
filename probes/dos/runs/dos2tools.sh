#!/bin/sh
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
# D-DOS2TOOLS: our XCOPY, XDIR, CHKDSK, DISKCOPY, FIXDISK and UNDEL (make dos2) next to the originals. One part:
#   tools  every recorded session that starts one of them, ours in the original's place, on the original system files
#   all    the same with MSXDOS2.SYS and COMMAND2.COM ours too
#   fuzz   CHKDSK and UNDEL on disks made at random (toolfuzz_probe.py): 192 disks
#   del    what the kernel leaves on the disk when it deletes (dos2del_probe.py)
#   prot   CHKDSK /F on a write-protected disk, and programs on a disk without a volume id: the original, then ours
#   DOS2DISK=(a 2.20 system disk) DOS2SYS=(the 2.30 + 2.31 pair) DOS2TOOLS=(the tools' folder) sh probes/dos/runs/dos2tools.sh PART
cd "$(dirname "$0")/../../.."
: "${DOS2DISK:?}" "${DOS2SYS:?}" "${DOS2TOOLS:?}"
make dos2 >/dev/null || exit 1
T=/tmp/zerobas-dos/tools2.$$; mkdir -p $T            # ours, without our system files; each run its own
for t in XCOPY XDIR CHKDSK DISKCOPY FIXDISK UNDEL; do cp build/$t.COM $T/ || exit 1; done
P="python3 -u probes/dos"
O=/tmp/zerobas-dos/dos2tools.$$
two() { "$1" "$2" > $O.1 2>&1 & "$1" "$3" > $O.2 2>&1; wait; cat $O.1 $O.2; rm -f $O.1 $O.2; }   # two runs side by side
sess() { DOS2SUBJECT=$SUB $P/session2_probe.py verify --on "$1" $(grep -l '^O:' probes/dos/runs/d2_*.txt | xargs grep -L 'show only' | sed 's/.*d2_//; s/\.txt//'); }
fuzz() { set -- $1; $P/toolfuzz_probe.py "$1" --on "$2" --seeds "$3"; }
case "$1" in
tools|all) [ "$1" = all ] && SUB=build || SUB=$T
    two sess ST C20; two sess GT D20 ;;
fuzz) two fuzz "chkdsk ST 1-32" "undel C20 1-24"; two fuzz "chkdsk C20 33-64" "undel ST 25-48"
      two fuzz "chkdsk GT 65-88" "undel GT 49-72"; two fuzz "chkdsk D20 201-224" "undel D20 201-208" ;;
del) $P/dos2del_probe.py ;;
prot) for w in "" $T; do echo "== ${w:+ours}"; DOS2SUBJECT=$w $P/session2_probe.py show --on ST toolprot toolprota | grep -v '(screen)\|boot'; done
      for w in "" build; do echo "== ${w:+ours}"; DOS2SUBJECT=$w $P/session2_probe.py show --on ST oldver | grep -v '(screen)\|boot\|facts'; done ;;
*) sed -n 5,11p "$0"; exit 2 ;;
esac
