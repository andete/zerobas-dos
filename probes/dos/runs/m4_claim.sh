#!/usr/bin/env bash
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
#
# D-M4RELOC: where Microsoft's MSXDOS.SYS / COMMAND.COM place themselves when a cartridge scanned before the disk ROM
# claims N bytes (m4_claim.asm, ours: HIMEM := $F380 - N in its INIT; zerobas measured the disk ROMs then moving
# their RAM, the $4030 value included, down by N, up to N = 473). Per N, from power-on to the first prompt:
#   both:        the start's $50A9 crossing (HL = its base, DE = its end; contract B), the first BUFIN call's SP / DE
#                (COMMAND.COM's stack and buffer), whether the prompt came;
#   ours also:   our start's HL right after its $4030 call (ZB_TRACE_START at gotfl, from build/msxdos.sym: the
#                floor), and, with no prompt, whether it reached nomem (only then: our COMMAND.COM, loaded at $0100
#                too, may run code at that address).
#   bash probes/dos/runs/m4_claim.sh     machines: M4_MACHINES (default "CF M2"); claims: M4_CLAIMS (decimal)
# Output as committed: scratchpad/m4_claim_20261216.out (before ours moved), m4_reloc_ours_20261216.out (after)
set -u
cd "$(dirname "$0")/../../.."
T="${ZEROBAS_DOS_TMP:-/tmp/zerobas-dos}/m4_claim"; rm -rf $T; mkdir -p $T/both
make -s dos > /dev/null || exit 1
cp build/MSXDOS.SYS build/COMMAND.COM $T/both/
sym() { printf '%04X' 0x$(grep "^$1[[:space:]]" build/msxdos.sym | sed 's/.*EQU \([0-9A-F]*\)H/\1/'); }
GOTFL=$(sym gotfl); NOMEM=$(sym nomem)
pasmo probes/dos/runs/m4_claim.asm $T/claim.bin > /dev/null || exit 1
printf 'P:\n' > $T/s.txt
slot() { case $1 in CF) echo "3 1";; M2|M5) echo "3 3";; HB) echo "2 0";; esac; }
for m in ${M4_MACHINES:-CF M2}; do
  for n in ${M4_CLAIMS:-0 16 136 137 142 143 200 300 392 393 398 399 473}; do
    cart=""
    if [ $n -gt 0 ]; then
      python3 -c "
import sys; b = bytearray(open('$T/claim.bin', 'rb').read()); b[0x10:0x12] = ($n).to_bytes(2, 'little')
open('$T/c$n.rom', 'wb').write(bytes(b) + bytes(16384 - len(b)))"
      cart=$T/c$n.rom
    fi
    ZB_CART=$cart ZB_TRACE_START="0:$GOTFL,$NOMEM" ZB_ROMENTRY="$(slot $m):50A9" ZB_REGS=1 python3 -u \
      probes/dos/session_probe.py $m --subject $T/both --trace build/resident.sym --script $T/s.txt > $T/${m}_${n}_ours.log 2>&1
    ZB_CART=$cart ZB_ROMENTRY="$(slot $m):50A9" ZB_REGS=1 python3 -u probes/dos/session_probe.py $m \
      --script $T/s.txt > $T/${m}_${n}_ms.log 2>&1
    floor=$(grep -m1 "START $GOTFL" $T/${m}_${n}_ours.log | sed 's/.* HL=\([0-9A-F]*\).*/\1/')
    nomem=$(grep -c "START $NOMEM" $T/${m}_${n}_ours.log)
    oprompt=$(grep -c "^-- step 0: 'P:'  (t=" $T/${m}_${n}_ours.log); otime=$(grep -c "TIMEOUT" $T/${m}_${n}_ours.log)
    ms=$(grep -m1 "ROM 50A9" $T/${m}_${n}_ms.log | sed 's/.*DE=\([0-9A-F]*\).*HL=\([0-9A-F]*\).*/base \2 end \1/')
    bf=$(grep -m1 "0005 C=0A" $T/${m}_${n}_ms.log | sed 's/.* DE=\([0-9A-F]*\).*SP=\([0-9A-F]*\).*/BUFIN DE \1 SP \2/')
    mtime=$(grep -c "TIMEOUT" $T/${m}_${n}_ms.log)
    os=$(grep -m1 "ROM 50A9" $T/${m}_${n}_ours.log | sed 's/.*DE=\([0-9A-F]*\).*HL=\([0-9A-F]*\).*/base \2 end \1/')
    obf=$(grep -m1 "0005 C=0A" $T/${m}_${n}_ours.log | sed 's/.* DE=\([0-9A-F]*\).*SP=\([0-9A-F]*\).*/BUFIN DE \1 SP \2/')
    printf '%s N=%-3s $4030=%s | Microsoft: %s, %s%s | ours: %s, %s, %s\n' $m $n "${floor:-?}" "${ms:-no 50A9}" \
      "${bf:-no BUFIN}" "$([ $mtime -gt 0 ] && echo ', no prompt')" "${os:-no 50A9}" "${obf:-no BUFIN}" \
      "$([ $otime -eq 0 ] && echo prompt || ([ $nomem -gt 0 ] && echo nomem || echo 'no prompt'))"
  done
done
