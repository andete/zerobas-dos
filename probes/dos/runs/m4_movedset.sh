#!/usr/bin/env bash
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
#
# D-M4RELOC step 3: the recorded scripts with both ours MOVED -- a cartridge of ours (m4_claim.asm) claiming N bytes
# before the disk ROM (default 200: one page on the CF-3300 and the NMS 8250, m4_claim_20261216.out), judged against
# the recorded answers of Microsoft's pair unmoved (subject.sh, ZB_CART). What a move may change -- a program's
# ($0006) -- no recorded script shows; everything else should agree as unmoved (m4_reloc_set_20261216.out).
#   bash probes/dos/runs/m4_movedset.sh SCRIPT ...     claim: M4_CLAIM; machines: SUBJECT_MACHINES (default CF M2)
# Output as committed: scratchpad/m4_movedset_20261216.out
set -u
cd "$(dirname "$0")/../../.."
T="${ZEROBAS_DOS_TMP:-/tmp/zerobas-dos}/m4_movedset"; rm -rf $T; mkdir -p $T
n=${M4_CLAIM:-200}
pasmo probes/dos/runs/m4_claim.asm $T/claim.bin > /dev/null || exit 1
python3 -c "
b = bytearray(open('$T/claim.bin', 'rb').read()); b[0x10:0x12] = ($n).to_bytes(2, 'little')
open('$T/c.rom', 'wb').write(bytes(b) + bytes(16384 - len(b)))"
ZB_CART=$T/c.rom SUBJECT_MACHINES="${SUBJECT_MACHINES:-CF M2}" SUBJECT_FILES="MSXDOS.SYS COMMAND.COM" \
  bash probes/dos/runs/subject.sh "$@"
