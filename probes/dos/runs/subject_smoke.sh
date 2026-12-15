#!/usr/bin/env bash
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
#
# M0: the session probe's --subject on the CF-3300, both halves of the swap matrix with the stubs of `make dos`:
# Microsoft's MSXDOS.SYS with our COMMAND.COM stub (its line must show), then our MSXDOS.SYS stub with Microsoft's
# COMMAND.COM (the stub stops at once: nothing of DOS on the screen).
# Result: both as predicted; not predicted: the COMMAND.COM stub's line repeats about every 10 s with no key typed.
# (Explained 2026-12-15: the stub kept SP = $DC00 and its STROUT never returned; m2_stub.sh.)
# Output as committed: scratchpad/subject_smoke_20261214.out
set -u
cd "$(dirname "$0")/../../.."
make -s dos || exit 1
T="${ZEROBAS_DOS_TMP:-/tmp/zerobas-dos}/subject"; rm -rf $T; mkdir -p $T/cmd $T/sys
cp build/COMMAND.COM $T/cmd/; cp build/MSXDOS.SYS $T/sys/
o=scratchpad/subject_smoke_20261214.out; : > $o
for half in cmd sys; do
  echo "######## subject: $half" >> $o
  python3 -u probes/dos/session_probe.py CF --subject $T/$half --rows 12 --steps "W:8" "S:" >> $o 2>&1
done
cat $o
