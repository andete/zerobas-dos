#!/usr/bin/env bash
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
#
# M1 slice 1: our MSXDOS.SYS (build/, `make dos`) with Microsoft's COMMAND.COM -- the start, the BDOS dispatch, the
# load: does COMMAND.COM reach A>, and do DIR and TYPE work? A program's RET: the warm boot's passing check. Machines as arguments (default CF).
# Output as committed: scratchpad/m1_slice1_20261215.out
set -u
cd "$(dirname "$0")/../../.."
make -s dos || exit 1
T="${ZEROBAS_DOS_TMP:-/tmp/zerobas-dos}/m1"; rm -rf $T; mkdir -p $T; cp build/MSXDOS.SYS $T/
python3 -u probes/dos/session_probe.py ${@:-CF} --subject $T --rows 12 --steps 'F:HELLO.TXT="hello from a file of ours\r\n"' \
  "F:RET.COM=c9" "P:" "T:DIR" "T:TYPE HELLO.TXT" "T:RET" "T:TYPE HELLO.TXT"
