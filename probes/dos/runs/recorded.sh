#!/usr/bin/env bash
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
#
# D-P0BASELINE: the reference answers, recorded into tests/recorded/<script>.json from Microsoft's MSXDOS.SYS 1.03 /
# COMMAND.COM 1.08 on the three reference machines, and verified (each answer run again and compared).
#   bash probes/dos/runs/recorded.sh record [script ...]     record (overwrites those machines' entries)
#   bash probes/dos/runs/recorded.sh verify [script ...]     run live, compare; a summary line per script and machine
#   bash probes/dos/runs/recorded.sh record-calls [script ...]  record again with every $0005 call and the console stream
# Machines: RECORDED_MACHINES (default "CF HB M2 M5"); cmd_copyab on the one-drive three (two diskettes swapped);
# cmd_twodrive runs on the two-drive NMS 8255 (M5) only, as on a
# one-drive machine its DIR B: stops at a swap prompt.
set -u
cd "$(dirname "$0")/../../.."
mode=${1:-verify}; shift || true
SUITES=${@:-cmd_dir cmd_type cmd_copy cmd_delren cmd_misc cmd_batch cmd_format cmd_format2 cmd_basic cmd_open_date cmd_open_misc cmd_open_files cmd_open_wp cmd_copy2 cmd_reload_drive cmd_progenv cmd_datewidth cmd_edit cmd_more cmd_twodrive session_ctrl session_reload session_errors cmd_drive cmd_copyab cmd_attrs cmd_wpdel cmd_wplower cmd_fmtctlc cmd_mode2 cmd_docs cmd_autoexec}
for s in $SUITES; do
  t0=$(date +%s)
  machines=${RECORDED_MACHINES:-CF HB M2 M5}
  if [ "$s" = cmd_twodrive ]; then machines=M5; fi
  if [ "$s" = cmd_copyab ]; then machines="CF HB M2"; fi     # one drive: two diskettes swapped
  python3 -u probes/dos/session_probe.py $machines --script probes/dos/runs/$s.txt \
      --$mode tests/recorded/$s.json > /tmp/zerobas-dos/recorded_$s.log 2>&1
  rc=$?
  echo "$s ($(( $(date +%s) - t0 )) s, rc $rc): $(grep -E -- '-- (verify|recorded|calls)' /tmp/zerobas-dos/recorded_$s.log | sed 's/-- //' | tr '\n' ';' | cut -c1-300)"
done
