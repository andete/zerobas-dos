#!/usr/bin/env bash
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
#
# Review pass 3 (shell.md): reg_bytes_20261214.out logs our block's entry as "IN RB000" (SP up by 2: a RET) but
# COMMAND.COM's as plain "IN C300" (SP not up by 2). The same run (regshell ALG 3 6 7, --ret-in), now with the code
# class and SP of the instruction just before each entry into the TPA ("from=", "pSP="; never a PC).
# Then the same for Microsoft's COMMAND.COM on its own.
# Output as committed: scratchpad/entry_how_20261214.out
set -u
cd "$(dirname "$0")/../../.."
ALGS="3 6 7" REG_OPTS=--ret-in bash probes/dos/runs/reg.sh 2>&1 | grep -Ev "IN R([0-9A-AC-F]|B[1-9A-F]|B0[1-9A-F]|B00[1-9A-F])" | grep -Ev "IN R(C[0-24-9A-F]|C3[1-9A-F]|C30[1-9A-F])" > scratchpad/entry_how_20261214.out
# and Microsoft's COMMAND.COM alone (its own registration, the passing warm boot after TINY / DIR), three machines
python3 -u probes/dos/commandcom_probe.py --ret-in CF HB M2 2>&1 | grep -E "^=====|PHASE|IN (R?C300|R?0100)" >> scratchpad/entry_how_20261214.out
