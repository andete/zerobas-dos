#!/usr/bin/env bash
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
#
# M4: corpus program 3 (id 0396e87a00, a memory manager) returns to the prompt on the NMS 8250 under Microsoft's pair,
# but under both ours calls function 00h in a loop. Crossings only, never a screen line, a printed character or a byte
# of the program (zerobas's corpus rules); the times are the NMS 8250's (the session is deterministic).
# Part 1, each pair: from the program's 6Bh call on, every $0005 / $F37D call with all registers (ZB_REGS), CALSLT /
#   CALLF (ZB_CALSLT), and the de-facto disk-ROM entries $4030 / $50A9 (ZB_ROMENTRY: contract B, target and
#   registers); under ours also our resident part's trace.
# Part 2, ours: who writes our resident part ($D606-$DC7F) from code not ours, from 21.5 s (ZB_TRACE_WRITES):
#   address ranges per writer class (rom / page0 / tpa / high) per 0.25 s, with our trace lines between.
# Part 3, ours: our start at $0100 after CALL SYSTEM read it again (RDBLK at 23.0755 s; ZB_TRACE_START): which of its
#   steps run (0100 entry, 0142 after page 0, 0149 after $4030, 0151 the floor check passed, 0189 nomem).
#   CORPUS_DIR=... bash probes/dos/runs/m4_mm.sh       machines: M4_MACHINES (default M2)
# Output as committed: scratchpad/m4_mm_20261216.out
set -u
cd "$(dirname "$0")/../../.."
[ -d "${CORPUS_DIR:-}" ] || { echo "set CORPUS_DIR"; exit 1; }
T="${ZEROBAS_DOS_TMP:-/tmp/zerobas-dos}/m4_mm"; rm -rf $T; mkdir -p $T/both
make -s dos > /dev/null || exit 1
cp build/MSXDOS.SYS build/COMMAND.COM $T/both/
NAME=$(python3 -c "
import sys; sys.path.insert(0, 'probes/dos'); import corpus_diff as D
n, b = D.corpus_programs('$CORPUS_DIR', {'0396e87a00'})['0396e87a00']
open('$T/p.bin', 'wb').write(b); print(n)") || exit 1
printf 'Q:%s\nW:4\nK:\\r\nS:\nP:\n' "${NAME%.*}" > $T/p.txt
slot() { case $1 in CF) echo "3 1";; M2|M5) echo "3 3";; HB) echo "2 0";; esac; }
run() { python3 -u probes/dos/session_probe.py "$@" --corpus "$NAME=$T/p.bin" --script $T/p.txt; }
for m in ${M4_MACHINES:-M2}; do
  for who in ${M4_PAIRS-microsoft ours}; do
    sub=""; [ $who = ours ] && sub="--subject $T/both --trace build/resident.sym"
    ZB_REGS=1 ZB_CALSLT=1 ZB_ROMENTRY="$(slot $m):4030,50A9" run $m $sub > $T/${m}_$who.log 2>&1
    echo "######## part 1: $m, $who (rc $?)"
    grep -E "^(CL|TR) " $T/${m}_$who.log | grep -v "CHPUT\|CALSLT IX=0038" | sed -n '/C=6B/,$p' | cut -c1-150 \
      | head -${M4_LINES:-40}
  done
  ZB_TRACE_WRITES=21.5 ZB_TRACE_TIME=1 ZB_NOCALLS=1 run $m --subject $T/both --trace build/resident.sym \
    > $T/${m}_writes.log 2>&1
  echo "######## part 2: $m, ours: writes into our resident part by code not ours (rc $?)"
  grep -E "^TR " $T/${m}_writes.log | python3 -c '
import re, sys
def rng(s):
    s, out, a, b = sorted(s), [], None, None
    for x in s:
        if a is None: a = b = x
        elif x == b + 1: b = x
        else: out.append((a, b)); a = b = x
    out.append((a, b))
    return " ".join(f"{x:04X}" if x == y else f"{x:04X}-{y:04X}" for x, y in out)
win = None
def flush():
    for c in sorted(win[2]) if win else []:
        print(f"  t={win[0]:.3f}..{win[1]:.3f} {c:5s} {rng(win[2][c])}")
for l in sys.stdin:
    m = re.match(r"TR (?:t=[0-9.]+ )?WR ([0-9A-F]{4}) (\w+) t=([0-9.]+)", l)
    if not m:
        t = re.match(r"TR t=([0-9.]+)", l)
        if t and float(t.group(1)) >= 21.5 and "BDOS" not in l and "  ROM" not in l:
            flush(); win = None; print(l.rstrip())
        continue
    a, c, t = int(m.group(1), 16), m.group(2), float(m.group(3))
    if win is None or t - win[0] > 0.25:
        flush(); win = [t, t, {}]
    win[1] = t; win[2].setdefault(c, set()).add(a)
flush()' | cut -c1-400
  ZB_TRACE_START="23.076:0100,0142,0149,0151,0189" ZB_TRACE_TIME=1 ZB_NOCALLS=1 run $m --subject $T/both \
    --trace build/resident.sym > $T/${m}_start.log 2>&1
  echo "######## part 3: $m, ours: our start after CALL SYSTEM (rc $?)"
  grep -E "^TR t=" $T/${m}_start.log | awk '{split($2,a,"="); if (a[2]>=23.07) print}' | grep -v "BDOS\|  ROM" | head -4
done
