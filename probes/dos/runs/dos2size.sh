#!/bin/sh
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
# D-DOS2SIZE: what MSXDOS2.SYS and a program find (dos2in), and a stand-in on published entries (dos2pub), each on the
# kernels 2.20, 2.30 and 2.31.
#   DOS2DISK=(a 2.20 system disk) DOS231=(the 2.30 + 2.31 pair: image or folder) sh probes/dos/runs/dos2size.sh OUTDIR
set -e
cd "$(dirname "$0")/../../.."
: "${DOS2DISK:?}" "${DOS231:?}"
o=${1:?an output directory}
P="python3 -u probes/dos"
$P/dos2in_probe.py > "$o/in.body"
$P/dos2in_probe.py --com > "$o/com220.body"
DOS2SYS=$DOS231 $P/dos2in_probe.py --com > "$o/com231.body"
DOS2SYS=$DOS231 $P/dos2pub_probe.py --original > "$o/orig.body" &
DOS2SYS=$DOS231 $P/dos2pub_probe.py > "$o/pub.body"
wait
