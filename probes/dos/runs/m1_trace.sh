#!/usr/bin/env bash
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
#
# Debugging our MSXDOS.SYS: build/ as the subject with --trace (breakpoints on our own labels only), on one machine.
#   MACHINE=CF ZB_TRACE_EXTRA='label ...' bash probes/dos/runs/m1_trace.sh STEP ...     (default steps: P:)
# ZB_TRACE_EXTRA: more of our labels to report (SP, AF) besides the probe's own set; ZB_TRACE_MEM='label:addr:len ...'
# bytes of our own memory (addr a symbol of ours or hex) at a label
# Writes to stdout; a run worth keeping is redirected into scratchpad/ by the caller.
set -u
cd "$(dirname "$0")/../../.."
make -s dos || exit 1
T="${ZEROBAS_DOS_TMP:-/tmp/zerobas-dos}/m1trace"; rm -rf $T; mkdir -p $T; cp build/MSXDOS.SYS $T/
python3 -u probes/dos/session_probe.py ${MACHINE:-CF} --subject $T --rows 6 --trace build/resident.sym --steps "${@:-P:}" \
  2>&1 | grep -v "^WARNING"
