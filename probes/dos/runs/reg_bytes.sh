#!/usr/bin/env bash
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
#
# Review pass 1 (build-design section 6): which bytes of the checksum MSXDOS.SYS compares (regshell ALG 3 the right
# word sum, 6 one off in the low byte, 7 one off in the high byte), and the registers at our block's entry ($B000).
# Output as committed: scratchpad/reg_bytes_20261214.out
set -u
cd "$(dirname "$0")/../../.."
# --ret-in logs every return into the TPA; only the entries at our block ($B000) and COMMAND.COM ($C300) are kept
ALGS="3 6 7" REG_OPTS=--ret-in bash probes/dos/runs/reg.sh 2>&1 | grep -Ev "IN R([0-9A-AC-F]|B[1-9A-F]|B0[1-9A-F]|B00[1-9A-F])" | grep -Ev "IN R(C[0-24-9A-F]|C3[1-9A-F]|C30[1-9A-F])" > scratchpad/reg_bytes_20261214.out
