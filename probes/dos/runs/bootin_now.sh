#!/usr/bin/env bash
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
#
# boot-in review pass 2: the current bootin.asm / bootin_probe.py on Microsoft's disk (a copy) and the three
# references, in two test orders (231: RDSLT last; 321: $0005 first), so boot-in.md's main table cites output the
# kept source makes (bootin_20261203.out came from an earlier build).
# Output as committed: scratchpad/bootin_now_20261214.out
set -u
cd "$(dirname "$0")/../../.."
out=scratchpad/bootin_now_20261214.out
python3 -u probes/dos/bootin_probe.py CF HB M2 > $out 2>&1
echo >> $out
python3 -u probes/dos/bootin_probe.py --order 321 CF HB M2 >> $out 2>&1
