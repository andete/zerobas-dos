#!/usr/bin/env bash
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
#
# D-M4RELOC 4: session_errors as it was before 2026-12-16 (built here: without the K:D / K:I / P: after step 11):
# step 12 typed "DIR SDR.TXT" into the disk-error question asked again after the Ignore -- D a wrong key, I the
# Ignore -- and the rest ahead into the listing; under both ours moved its Enter went missing too (a timeout). openMSX's `type` holds each key down 1/15 s whatever the MSX
# does (src/input/Keyboard.cc, KeyInserter): a key down while interrupts are off longer than that is never scanned.
# Per pair, the interrupts taken at $0038 from step 11 to step 12's prompt (ZB_IRQ: times only), the gaps over 1/15 s,
# the longest one, and the prompt row (our own typed text).
#   bash probes/dos/runs/m4_keyloss.sh          machine: M4_MACHINE (default CF); claim M4_CLAIM (default 200)
# Output as committed: scratchpad/m4_keyloss_20261216.out
set -u
cd "$(dirname "$0")/../../.."
T="${ZEROBAS_DOS_TMP:-/tmp/zerobas-dos}/m4_keyloss"; rm -rf $T; mkdir -p $T/both
m=${M4_MACHINE:-CF}; n=${M4_CLAIM:-200}
make -s dos > /dev/null || exit 1
cp build/MSXDOS.SYS build/COMMAND.COM $T/both/
pasmo probes/dos/runs/m4_claim.asm $T/claim.bin > /dev/null || exit 1
python3 -c "
b = bytearray(open('$T/claim.bin', 'rb').read()); b[0x10:0x12] = ($n).to_bytes(2, 'little')
open('$T/c.rom', 'wb').write(bytes(b) + bytes(16384 - len(b)))"
python3 -c "
s = open('probes/dos/runs/session_errors.txt').read()
assert 'D:main\\nK:D\\nK:I\\nP:\\nT:DIR SDR.TXT' in s
open('$T/old.txt', 'w').write(s.replace('D:main\\nK:D\\nK:I\\nP:\\nT:DIR SDR.TXT', 'D:main\\nT:DIR SDR.TXT'))" || exit 1
for run in "microsoft-moved::$T/c.rom" "ours-moved:--subject $T/both:$T/c.rom" "ours-unmoved:--subject $T/both:" \
           "microsoft-unmoved::"; do
  IFS=: read who sub cart <<< "$run"
  ZB_CART=$cart ZB_IRQ=38.5:47 ZB_NOCALLS= python3 -u probes/dos/session_probe.py $m $sub \
    --script $T/old.txt > $T/$who.log 2>&1
  echo "######## $m, $who"
  grep -E "^-- step 1[12]" $T/$who.log | cut -c1-60
  grep -o "IRQ t=[0-9.]*" $T/$who.log | sed 's/IRQ t=//' | python3 -c '
import sys
t = [float(x) for x in sys.stdin]
g = [(b - a, a) for a, b in zip(t, t[1:])]
long = [x for x in g if x[0] > 1 / 15]
print(f"  {len(t)} interrupts {t[0]:.2f}-{t[-1]:.2f} s; longest gap {max(g)[0]*1000:.0f} ms at {max(g)[1]:.3f};",
      f"{len(long)} gaps over 67 ms:", " ".join(f"{a:.3f}+{d*1000:.0f}" for d, a in long[:12]))'
  awk '/^-- step 12/,/^-- step 13/' $T/$who.log | grep -E "^   \|.*A>" | head -3 | cut -c1-40
done
