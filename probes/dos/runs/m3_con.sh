#!/usr/bin/env bash
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
#
# D-M3CBIOS, cmd_copy on C-BIOS: COPY CON reads no key there under either pair. CN.COM (m3_con.asm) under
# Microsoft's pair on the CF-3300 and CB: the CON device's FOPEN fields and a 3-byte RDBLK from it.
#   bash probes/dos/runs/m3_con.sh
# Output as committed: scratchpad/m3_con_20261216.out
set -u
cd "$(dirname "$0")/../../.."
T="${ZEROBAS_DOS_TMP:-/tmp/zerobas-dos}/m3_con"; mkdir -p $T
pasmo probes/dos/runs/m3_con.asm $T/cn.com || exit 1
[ "$(xxd -p $T/cn.com | tr -d '\n')" = "$(sed -n 's/^F:CN.COM=//p' probes/dos/runs/m3_con.txt)" ] || { echo "m3_con.asm and m3_con.txt differ"; exit 1; }
for m in ${M3_MACHINES:-CF CB}; do
  python3 -u probes/dos/session_probe.py $m --rows 6 --script probes/dos/runs/m3_con.txt > $T/$m.log 2>&1
  echo "######## CN.COM on $m"
  awk '/^-- step/{print} /^   \|/{print}' $T/$m.log | grep -v "^   |\s*$" | sed -n '/step 0/,$p' | sed -n '/A>CN$/,$p;/^-- step/p' | uniq
done
