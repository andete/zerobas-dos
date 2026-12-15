#!/usr/bin/env bash
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
#
# M1 slice 4 (room for the batch question): does $F36B (RAMP1, the disk ROM's RAM routine putting page 1 back to RAM)
# keep the registers? Our d_ret saved BC DE HL IX IY around it (then; no longer). Our own code traced: the registers at d_r1 (just
# before the call, after the pushes) and at d_r2 (just after), on every BDOS call of cmd_type and cmd_copy's first steps.
#   bash probes/dos/runs/m1_ramp1.sh [machines]       default CF HB M2 M5
# Output as committed: scratchpad/m1_ramp1_20261215.out
set -u
cd "$(dirname "$0")/../../.."
T="${ZEROBAS_DOS_TMP:-/tmp/zerobas-dos}/ramp1"; rm -rf $T; mkdir -p $T/s
make -s dos > /dev/null || exit 1
cp build/MSXDOS.SYS $T/s/
for m in ${@:-CF HB M2 M5}; do
  echo "===== $m"
  ZB_TRACE_EXTRA="d_r1 d_r2" python3 -u probes/dos/session_probe.py $m --subject $T/s --trace build/msxdos.sym \
      --script probes/dos/runs/cmd_type.txt > $T/$m.log 2>&1
  python3 - $T/$m.log <<'PY'
import sys, re
before = None; n = same = 0; diff = {}
for l in open(sys.argv[1]):
    m = re.match(r"TR (d_r[12]) SP=(\w+) AF=(\w+) BC=(\w+) DE=(\w+) HL=(\w+) IX=(\w+) IY=(\w+)", l)
    if not m: continue
    r = dict(zip("SP AF BC DE HL IX IY".split(), m.groups()[1:]))
    if m.group(1) == "d_r1": before = r; continue
    if before is None: continue
    n += 1
    d = [k for k in ("AF", "BC", "DE", "HL", "IX", "IY") if r[k] != before[k]]
    if not d: same += 1
    for k in d: diff[k] = diff.get(k, 0) + 1
    before = None
print(f"   calls {n}: all kept {same}; changed: {diff or 'none'}")
PY
done
