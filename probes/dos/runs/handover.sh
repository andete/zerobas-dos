#!/usr/bin/env bash
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
#
# contract B / D: which ROM entries Microsoft's COMMAND.COM calls for BASIC (and CALL SYSTEM back) and for FORMAT --
# call targets and registers only (ruling 2026-12-03: calls on an external interface), through commandcom_probe.
# Output as committed: scratchpad/handover_20261214.out
set -u
cd "$(dirname "$0")/../../.."
run() { name=$1; key=$2; shift 2; echo "######## $name ($key)"; python3 -u probes/dos/commandcom_probe.py $key "$@" 2>&1 | grep -E "^(-- PHASE|   (OUT|IN |BDOS|RET|\|))" | cut -c1-200; }
for k in CF HB M2; do
  run BASIC $k --cmd tiny=BASIC --cmd "dir=CALL SYSTEM" --cmd clobber=DIR
  run FORMAT $k --cmd tiny=FORMAT --cmd dir=A --cmd clobber=1 --cmd after=x
done
