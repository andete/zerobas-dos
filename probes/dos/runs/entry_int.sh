#!/usr/bin/env bash
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
#
# Jump or RET, the cause (entry_jr_20261214.out: a 14- or 16-byte registered block is entered by RET, a $0823-word
# one by a jump, whatever the sum or the address). Cases a (short) and e (long, same sum) again, each entry now with
# the last 12 steps outside the TPA before it: class, SP, IFF ("INT" = page 0's $0038, an interrupt); never a PC.
# Then g / h: 255 and 256 words (does the word count's high byte decide?); then 9-16, 32, 64, 128 words.
# Output as committed: scratchpad/entry_int_20261214.out
set -u
cd "$(dirname "$0")/../../.."
o=scratchpad/entry_int_20261214.out; : > $o
run() { echo "######## case $1" >> $o; ALGS=3 REGINC="$2" REG_OPTS=--ret-in REG_CUT=2000 bash probes/dos/runs/reg.sh 2>&1 | grep -E "^####|PHASE|IN R?(B000|C300|8000) " >> $o; }
run "a B000 14" ""
run "e B000 0823 words, padding 00h" "PADB equ 4152\nPADFILL equ 0\n"
run "g B000 00FF words" "PADB equ 496\nPADFILL equ 0\n"
run "h B000 0100 words" "PADB equ 498\nPADFILL equ 0\n"
for w in 9 10 11 12 13 14 15 16 32 64 128; do run "w B000 $w words" "PADB equ $((w * 2 - 14))\nPADFILL equ 0\n"; done
