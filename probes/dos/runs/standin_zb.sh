#!/usr/bin/env bash
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
#
# zerobas's ask (2026-12-03): our stand-in MSXDOS.SYS on a zerobas machine built from a PUSHED commit
# (probes/dos/zb_machine.py) and on the CF-3300, the same program on both, in two test orders; then the 60 s watch of
# arrivals at our entry. Outputs as committed: scratchpad/standin_zb_<what>_20261203.out
set -u
cd "$(dirname "$0")/../../.."
ZB=${ZB:-ZBDOS_91afb407d}
python3 -u probes/dos/zb_machine.py "${ZB#ZBDOS_}" > scratchpad/standin_zb_machine_20261203.out 2>&1 || exit 1
for o in 231 321; do
  python3 -u probes/dos/bootin_probe.py ZB CF --zb "$ZB" --order $o > scratchpad/standin_zb_order${o}_20261203.out 2>&1
done
python3 -u probes/dos/bootwatch_probe.py ZB CF --standin 1500 --zb "$ZB" > scratchpad/standin_zb_watch_20261203.out 2>&1
for o in 123 321; do
  python3 -u probes/dos/bootwatch_probe.py ZB CF --standin 1500 --zb "$ZB" --order $o > scratchpad/standin_zb_watch${o}_20261203.out 2>&1
done
