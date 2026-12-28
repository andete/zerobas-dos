#!/usr/bin/env bash
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
#
# M3 (build-design.md 5): the reference answers on C-BIOS 0.35's disk machine (0.34 until 2026-12-20) (CB: zerobas's disk ROM, all open
# source), recorded into tests/recorded_cb/<script>.json from Microsoft's MSXDOS.SYS 1.03 / COMMAND.COM 1.11 (DOSCMD; 1.08 until
# 2026-12-19, D-CMD111) copied
# onto the blank disk zerobas's FORMAT wrote there (session_probe --base cb, cb_base.sh). Recorded locally, where
# Microsoft's files may run; CI replays our files against them (SUBJECT_CB=1 subject.sh).
#   bash probes/dos/runs/recorded_cb.sh record [script ...]
#   bash probes/dos/runs/recorded_cb.sh verify [script ...]   run live, compare
# Not here: cmd_twodrive (two drives: the NMS 8255 only) and cmd_basic (C-BIOS has no BASIC to hand over to).
set -u
cd "$(dirname "$0")/../../.."
mode=${1:-verify}; shift || true
SUITES=${@:-cmd_dir cmd_type cmd_copy cmd_delren cmd_misc cmd_batch cmd_format cmd_format2 cmd_open_date cmd_open_misc cmd_open_files cmd_open_wp cmd_copy2 cmd_reload_drive cmd_progenv cmd_datewidth cmd_edit cmd_more session_ctrl session_reload session_errors cmd_drive cmd_copyab cmd_attrs cmd_wpdel cmd_wplower cmd_fmtctlc cmd_mode2 cmd_docs cmd_autoexec}
mkdir -p tests/recorded_cb /tmp/zerobas-dos
for s in $SUITES; do
  t0=$(date +%s)
  python3 -u probes/dos/session_probe.py CB --base cb --script probes/dos/runs/$s.txt \
      --$mode tests/recorded_cb/$s.json > /tmp/zerobas-dos/recorded_cb_$s.log 2>&1
  rc=$?
  echo "$s ($(( $(date +%s) - t0 )) s, rc $rc): $(grep -E -- '-- (verify|recorded|calls)' /tmp/zerobas-dos/recorded_cb_$s.log | sed 's/-- //' | tr '\n' ';' | cut -c1-300)"
done
