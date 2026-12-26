#!/bin/sh
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
# D-DOS2REC: every recorded MSX-DOS 2 session run again and compared (all must agree), then the control: three scripts
# with the older pair, MSXDOS2.SYS + COMMAND2.COM 2.20, from $DOS2DISK (these must differ).
#   DOS2DISK=(a 2.20 system disk) DOS231=(the 2.30 + 2.31 pair) DOS2TOOLS=(the tools' folder) sh probes/dos/runs/dos2rec.sh
cd "$(dirname "$0")/../../.."
: "${DOS2DISK:?}" "${DOS231:?}" "${DOS2TOOLS:?}"
P="python3 -u probes/dos/session2_probe.py verify"
DOS2SYS=$DOS231 $P all; a=$?
echo "== control: the 2.20 pair"
DOS2SYS=$DOS2DISK $P system edit shell; b=$?
[ $a = 0 ] && [ $b != 0 ]
