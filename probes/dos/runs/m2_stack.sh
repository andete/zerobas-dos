#!/usr/bin/env bash
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
#
# How deep our COMMAND.COM's stack goes (build-design 4: the build keeps 128 bytes below STKTOP $D600 for it). Every
# recorded script, our COMMAND.COM on Microsoft's MSXDOS.SYS (--subject), with session_probe's ZB_STACK=1: at each
# BUFIN the ranges of $D400-$D5FF that changed since the one before (cap::changed: addresses only; the first line,
# the load itself, skipped). Our variables end below varend; from there to STKTOP it is our stack alone (a program's
# starts at $D529 and grows down). Per script and machine: the lowest address changed at or above varend -- the
# deepest the stack went (a byte written with the value it had is not seen: a lower bound, over many lines), and
# whether anything changed in the 16 bytes below varend (the last variables, or a stack that went deeper).
# BOTH=1: our MSXDOS.SYS under it too (whose BDOS may run on the caller's stack).
# Result: at most 114 bytes but under FORMAT (MODE through INITXT on the NMS 8250); FORMAT's ROM dialogue 154 on the
# NMS 8250 (to $D566, over COPY's variables), with either MSXDOS.SYS. Kept as two build checks (Makefile).
# Output: scratchpad/m2_stack_20261216.out
set -u
cd "$(dirname "$0")/../../.."
T=${ZEROBAS_DOS_TMP:-/tmp/zerobas-dos}/m2_stack; rm -rf $T; mkdir -p $T/files
make -s dos || exit 1
cp build/COMMAND.COM $T/files/
[ -n "${BOTH:-}" ] && cp build/MSXDOS.SYS $T/files/      # BOTH=1: our MSXDOS.SYS too
grep -E "^(varend|STKTOP|VARBASE) " build/shell.sym
VAREND=$(awk '$1 == "varend" {print $3}' build/shell.sym | tr -d H)
for s in ${@:-cmd_dir cmd_type cmd_copy cmd_copy2 cmd_delren cmd_misc cmd_batch cmd_format cmd_format2 cmd_basic \
          cmd_open_date cmd_open_misc cmd_open_files cmd_open_wp cmd_reload_drive cmd_progenv cmd_datewidth cmd_edit \
          cmd_more session_ctrl session_reload session_errors cmd_drive}; do
  for m in ${MACHINES:-CF M2}; do
    ZB_STACK=1 python3 -u probes/dos/session_probe.py $m --subject $T/files --rows 2 \
        --script probes/dos/runs/$s.txt > $T/$s.$m.log 2>&1
    python3 - $s $m $T/$s.$m.log $VAREND <<'P'
import re, sys
s, m, log, vend = sys.argv[1:]
vend = int(vend, 16)
low = None; n = 0; below = set(); deep = []
for l in open(log):
    if " STK " not in l:
        continue
    n += 1
    if n == 1:
        continue
    rs = [(int(a), int(b)) for a, b in re.findall(r"(\d+) (\d+)", l.split(" STK ", 1)[1])]
    if any(a < vend + 32 and b > vend - 64 for a, b in rs if b > vend + 32):      # a line that reached near varend
        deep.append("      line %d: " % n + " ".join("%04X-%04X" % (a, b - 1) for a, b in rs if b > vend - 64))
    for a, b in rs:
        for x in range(max(a, vend - 16), b):
            if x >= vend:
                low = x if low is None or x < low else low
            else:
                below.add(x)
print("%-18s %s  BUFIN %4d  stack reached %s (%s bytes)  changed just below varend: %s" % (s, m, n,
      "%04X" % low if low is not None else "-", 0x600 + 0xD000 - low if low is not None else "-",
      " ".join("%04X" % x for x in sorted(below)) or "-"))
for d in deep:
    print(d)
P
  done
done
