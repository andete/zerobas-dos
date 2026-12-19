#!/usr/bin/env bash
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
#
# D-CMD111 (Joost, 2026-12-19): how COMMAND.COM 1.11 -- the fixed build, Tim Paterson's (the MSX Wiki's SHA1
# af5f2ef3...; the one most MSX2 machines and drives shipped with) -- differs from the 1.08 our recorded answers
# come from. Each recorded script is run on the reference machines with Microsoft's MSXDOS.SYS 1.03 and COMMAND.COM
# 1.11 (session_probe's MS_COMMAND_IMAGE: the file copied image to image from CMD111_IMAGE, hashed, never read) and
# recorded into the temp root; then judged by tools/compare_recorded.py with the 1.08 answer (tests/recorded/) as
# the reference: every difference is 1.11's against 1.08's.
#   DOSDISK=... CMD111_IMAGE=<an image with COMMAND.COM 1.11> bash probes/dos/runs/cmd111.sh [script ...]
#   machines: CMD111_MACHINES (default CF HB M2 M5); cmd_copyab and cmd_twodrive as recorded.sh runs them
set -u
cd "$(dirname "$0")/../../.."
[ -f "${CMD111_IMAGE:-}" ] || { echo "set CMD111_IMAGE"; exit 1; }
T="$(python3 -c 'import sys; sys.path.insert(0, "probes/lib"); import probe_tmp; print(probe_tmp.ROOT)')/cmd111"
mkdir -p "$T"
cp "$CMD111_IMAGE" "$T/command111.dsk"                       # a copy: the download itself is never opened again
h=$(python3 -c 'import sys; sys.path.insert(0, "probes/lib"); import dos_capture as DC; e = {x["name"]: x for x in DC.disk_contents(open(sys.argv[1], "rb").read())["entries"]}; print(e["COMMAND.COM"]["sha1"])' "$T/command111.dsk")
echo "COMMAND.COM from the image: SHA1 $h"
[ "$h" = af5f2ef3eac4062638f5d8069515e6bcee788e7d ] || echo "(not the wiki's Tim Paterson 1.11)"
SUITES=${@:-$(ls tests/recorded/*.json | xargs -n1 basename | sed 's/\.json$//')}
for s in $SUITES; do
  machines=${CMD111_MACHINES:-CF HB M2 M5}
  if [ "$s" = cmd_twodrive ]; then machines=M5; fi
  if [ "$s" = cmd_copyab ]; then machines="CF HB M2"; fi
  MS_COMMAND_IMAGE="$T/command111.dsk" python3 -u probes/dos/session_probe.py $machines \
      --script probes/dos/runs/$s.txt --record $T/$s.json > $T/$s.log 2>&1
  echo "######## $s"
  for m in $machines; do
    python3 tools/compare_recorded.py --wording src/wording.json tests/recorded/$s.json $T/$s.json $m 2>&1
  done
done
