#!/usr/bin/env bash
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
#
# Jump or RET (entry_how_20261214.out: the passing warm boot jumps to COMMAND.COM's $C300, RETs to our block's
# $B000). regshell ALG 3 (the right sum) with the block at another address or padded to COMMAND.COM's length:
# a $B000 14 bytes (the control), b $C300 14 bytes, c $B000 + padding to $0823 words, d $8000 14 bytes; then
# e c's length with 00h padding (a's sum), f a 16-byte block with c's sum $82AB: length or sum.
# "from=kernel pSP=DBFE" then SP=DC00 is a RET; pSP=DC00 a jump. CF-3300 (reg.sh's machine).
# Output as committed: scratchpad/entry_jr_20261214.out
set -u
cd "$(dirname "$0")/../../.."
o=scratchpad/entry_jr_20261214.out; : > $o
run() { echo "######## case $1" >> $o; ALGS=3 REGINC="$2" REG_OPTS=--ret-in bash probes/dos/runs/reg.sh 2>&1 | grep -E "^####|PHASE|IN R?(B000|C300|8000) " >> $o; }
run "a B000 14" ""
run "b C300 14" "RESAT equ 0C300h\n"
run "c B000 0823 words" "PADB equ 4152\n"
run "d 8000 14" "RESAT equ 08000h\n"
run "e B000 0823 words, padding 00h (sum as a)" "PADB equ 4152\nPADFILL equ 0\n"
run "f B000 16 bytes, sum as c" "PADW equ 04D0Ch\n"
