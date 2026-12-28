#!/usr/bin/env bash
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
#
# M1: our MSXDOS.SYS (build/, `make dos`) with Microsoft's COMMAND.COM as the subject of recorded session scripts
# (SUBJECT_FILES=COMMAND.COM: M2, our COMMAND.COM on Microsoft's MSXDOS.SYS; "MSXDOS.SYS COMMAND.COM": both ours):
# each script is run with --subject and --record into a subject answer of ours, then judged against the reference
# answer (tests/recorded/<script>.json) by tools/compare_recorded.py. One summary block per script.
#   bash probes/dos/runs/subject.sh SCRIPT ...        machines: SUBJECT_MACHINES (default CF HB M2 M5); SUBJECT_REV=commit
#                                                     builds that commit's files instead of the working tree's; answers
#                                                     of ours in subject_rec (M1), subject_rec_cmd (M2), subject_rec_both
#   SUBJECT_JOBS: how many scripts run at the same time (default 4; each has a scratch folder of its own), reported in order
#   SUBJECT_CB=1: M3 in CI -- both ours on C-BIOS 0.35's disk machine (CB; 0.34 until 2026-12-20), booted from tests/base/ (--base cb), judged
#   against tests/recorded_cb/ (recorded_cb.sh); no Microsoft file is opened. Exit status: 1 if any script disagrees
# Output as committed: evidence/m1_reload_20261215.out (session_reload cmd_reload_drive cmd_twodrive)
#                      evidence/m1_fake_20261215.out (--fake 3000 8000 20000, see the end of this script)
set -u
cd "$(dirname "$0")/../../.."
FILES=${SUBJECT_FILES:-MSXDOS.SYS}
[ -n "${SUBJECT_CB:-}" ] && FILES="MSXDOS.SYS COMMAND.COM"    # CB: both ours, never a Microsoft file
case "$FILES" in
  MSXDOS.SYS) T="${ZEROBAS_DOS_TMP:-/tmp/zerobas-dos}/subject_rec" ;;
  COMMAND.COM) T="${ZEROBAS_DOS_TMP:-/tmp/zerobas-dos}/subject_rec_cmd" ;;
  *) T="${ZEROBAS_DOS_TMP:-/tmp/zerobas-dos}/subject_rec_both" ;;
esac
rm -rf $T/files; mkdir -p $T/files
B=build
if [ -n "${SUBJECT_REV:-}" ]; then          # another commit's files (git archive), e.g. to tell a regression from timing
  rm -rf $T/rev; mkdir -p $T/rev; git archive $SUBJECT_REV | tar -x -C $T/rev || exit 1
  make -s -C $T/rev dos > /dev/null || exit 1; B=$T/rev/build
else
  make -s dos || exit 1
fi
for f in $FILES; do cp $B/$f $T/files/ || exit 1; done
if [ "${1:-}" = --fake ]; then
  shift
  for size in "$@"; do
    for who in ours microsoft; do
      sub=""; [ $who = ours ] && sub="--subject $T/files"
      echo "######## cmd_reload_$size $who"
      python3 -u probes/dos/session_probe.py ${SUBJECT_MACHINES:-CF HB M2} $sub --rows 6 \
          --script probes/dos/runs/cmd_reload_$size.txt > $T/fake_${size}_$who.log 2>&1
      awk '/^=====/{print} /^-- step/{s=$0} /FAKE AF=|IY=|END|PAST/{print "   " $0}' $T/fake_${size}_$who.log | uniq
    done
  done
  exit 0
fi
one() {                                     # one script: run ours, judge the answer; its block of the report in $T/$1.sum
  local s=$1 machines=${SUBJECT_MACHINES:-CF HB M2 M5} base="" rec=tests/recorded
  if [ "$s" = cmd_twodrive ]; then machines=M5; fi
  if [ "$s" = cmd_copyab ] && [ -z "${SUBJECT_CB:-}" ]; then machines="CF HB M2"; fi
  if [ -n "${SUBJECT_CB:-}" ]; then machines=CB; base="--base cb"; rec=tests/recorded_cb; fi
  rm -f $T/$s.json $T/$s.bad
  python3 -u probes/dos/session_probe.py $machines $base --subject $T/files --script probes/dos/runs/$s.txt \
      --record $T/$s.json > $T/$s.log 2>&1
  python3 tools/compare_recorded.py --wording src/wording.json $rec/$s.json $T/$s.json $machines > $T/$s.cmp 2>&1
  { echo "######## $s"
    cat $T/$s.cmp
    if grep -qE "difference|[Ee]rror:|Traceback" $T/$s.cmp; then
      touch $T/$s.bad
      grep -E "openMSX said|NO OUTPUT|Traceback|Error" $T/$s.log | head -3   # why a session ended early (CI has no log)
    fi; } > $T/$s.sum
}
export -f one; export T
for s in "$@"; do rm -f $T/$s.sum; done
printf '%s\n' "$@" | xargs -P "${SUBJECT_JOBS:-4}" -I{} bash -c 'one {}'
rc=0
for s in "$@"; do                           # the report in the order asked for; a script without a verdict is a failure
  if [ -f $T/$s.sum ]; then cat $T/$s.sum; else echo "######## $s"; echo "NO VERDICT"; rc=1; fi
  if [ -f $T/$s.bad ]; then rc=1; fi
done
exit $rc

# The reload's entry registers (no recorded answer: blockers.sh's stand-in COMMAND.COM prints them): each
#   bash probes/dos/runs/subject.sh --fake SIZE ...  runs cmd_reload_<SIZE> under ours and under Microsoft's, the
# stand-in's report lines side by side.
