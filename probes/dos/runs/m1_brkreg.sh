#!/usr/bin/env bash
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
#
# M1 slice 4: cmd_batch -- a Ctrl-C at a batch file's PAUSE: Microsoft's gives "^C" and "Terminate batch file (Y/N)?",
# ours (then) "^C" and the batch went on. What asks? probes/dos/brkreg.asm registers a resident block of ours the way
# COMMAND.COM does and prints the registers MSXDOS.SYS re-enters it with: after a RET (ret), after a Ctrl-C at CONIN
# (brk), the same from a batch file (bat), with the cells $D613-$D658 that changed, and from a batch file with
# COMMAND.COM renamed away first (batnc: a reload would ask for the DOS disk); then the answers: x then lower-case n
# (batxn: the batch goes on), lower-case y (baty: it ends) -- under Microsoft's MSXDOS.SYS and under ours (build/).
# The finding: MSXDOS.SYS asks, before anything of COMMAND.COM's runs (batnc asks too), and re-enters as after a RET.
#   bash probes/dos/runs/m1_brkreg.sh [machines]       default CF HB M2
# Output as committed: scratchpad/m1_brkreg_20261215.out
set -u
cd "$(dirname "$0")/../../.."
T="${ZEROBAS_DOS_TMP:-/tmp/zerobas-dos}/brkreg"; rm -rf $T; mkdir -p $T/s
make -s dos > /dev/null || exit 1
cp build/MSXDOS.SYS $T/s/
(cd probes/dos && pasmo brkreg.asm $T/BRKREG.COM > /dev/null && pasmo --equ RETONLY=1 brkreg.asm $T/BRKRET.COM > /dev/null) || exit 1
hex() { xxd -p "$1" | tr -d '\n'; }
printf 'F:BRKRET.COM=%s\nQ:BRKRET\n' "$(hex $T/BRKRET.COM)" > $T/ret.txt
printf 'F:BRKREG.COM=%s\nQ:BRKREG\nK:\\x03\nS:\n' "$(hex $T/BRKREG.COM)" > $T/brk.txt
printf 'F:BRKREG.COM=%s\nF:B.BAT="BRKREG\\r\\nREM after\\r\\n"\nQ:B\nK:\\x03\nS:\n' "$(hex $T/BRKREG.COM)" > $T/bat.txt
for who in microsoft ours; do
  sub=""; [ $who = ours ] && sub="--subject $T/s"
  printf 'F:BRKREG.COM=%s\nF:B.BAT="BRKREG\\r\\nREM after\\r\\n"\nT:REN COMMAND.COM X.COM\nQ:B\nK:\\x03\nS:\n' "$(hex $T/BRKREG.COM)" > $T/batnc.txt
  printf 'F:BRKREG.COM=%s\nF:B.BAT="BRKREG\\r\\nREM after\\r\\n"\nQ:B\nK:\\x03\nS:\nK:x\nS:\nK:n\nS:\n' "$(hex $T/BRKREG.COM)" > $T/batxn.txt
  printf 'F:BRKREG.COM=%s\nF:B.BAT="BRKREG\\r\\nREM after\\r\\n"\nQ:B\nK:\\x03\nS:\nK:y\nS:\n' "$(hex $T/BRKREG.COM)" > $T/baty.txt
for case in ret brk bat batnc batxn baty; do
    echo "######## $case under $who"
    python3 -u probes/dos/session_probe.py ${@:-CF HB M2} $sub --rows 5 --script $T/$case.txt 2>&1 \
      | awk '/^=====/{if (b) print b; print; b=""; next} /^-- step/{b=""; next} /^   \|/{b=b $0 "\n"} END{printf "%s", b}' 
  done
done
