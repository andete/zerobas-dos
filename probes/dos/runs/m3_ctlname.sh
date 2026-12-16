#!/usr/bin/env bash
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
#
# A command line whose name starts with a control character (C-BIOS 0.34's BUFIN passes ^\ / ^_ on, cmd_edit on
# tests/recorded_cb/): what Microsoft's COMMAND.COM 1.08 does with it -- typed through the reference ROM's BUFIN (Ctrl-A,
# Ctrl-B: no editing key there) and from a batch file. Microsoft's two files on the references (ZB_NOCALLS off: the
# calls into $0005 printed per step). Our COMMAND.COM: SUBJECT=1 runs the same with ours.
# Output as committed: scratchpad/m3_ctlname_20261216.out
set -u
cd "$(dirname "$0")/../../.."
sub=""
if [ -n "${SUBJECT:-}" ]; then make -s dos || exit 1; mkdir -p /tmp/zerobas-dos/ctl_sub; cp build/COMMAND.COM /tmp/zerobas-dos/ctl_sub/; sub="--subject /tmp/zerobas-dos/ctl_sub"; fi
python3 -u probes/dos/session_probe.py ${@:-CF HB} $sub --rows 6 --record /tmp/zerobas-dos/ctlname.json --steps \
  'F:T1.TXT="HELLO\r\n\x1a"' 'F:C1.BAT="\x01\r\n\x01T1.TXT\r\nDIR\x01T1.TXT\r\nREM END\r\n"' "P:" \
  'K:\x01\r' "P:" 'K:\x01T1.TXT\r' "P:" 'K:\x02DIR\r' "P:" 'K:DIR\x01T1.TXT\r' "P:" 'K:\x01 DIR T1.TXT\r' "P:" "T:C1" \
  2>&1 | grep -v "^CL t="
