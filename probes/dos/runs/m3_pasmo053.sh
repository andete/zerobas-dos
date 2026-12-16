#!/usr/bin/env bash
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
#
# Our two files under another pasmo: Ubuntu's 0.5.3 (Debian's pasmo_0.5.3.orig.tar.gz with 0.5.3-9's one patch,
# built by hand; pasmo.speccy.org no longer has it) against the 0.5.5 on PATH. The tree is a copy of the tracked
# files (git ls-files), so build/ is not touched. Prints both files' sizes and hashes under each, and how many
# bytes differ.
#   PASMO053=/path/to/pasmo-0.5.3/pasmo bash probes/dos/runs/m3_pasmo053.sh
# Output as committed: scratchpad/m3_pasmo053_20261216.out
set -u
cd "$(dirname "$0")/../../.."
: "${PASMO053:?set PASMO053 to the pasmo 0.5.3 binary}"
T="${ZEROBAS_DOS_TMP:-/tmp/zerobas-dos}/pasmo_cmp"
for v in 055 053; do
  rm -rf $T/$v; mkdir -p $T/$v; git ls-files | tar -cf - -T - | tar -x -C $T/$v
  p=pasmo; [ $v = 053 ] && p=$PASMO053
  make -s -C $T/$v dos PASMO=$p > /dev/null || exit 1
  echo "pasmo $v: $($p 2>&1 | head -1)"
  for f in MSXDOS.SYS COMMAND.COM; do
    echo "   $f $(wc -c < $T/$v/build/$f | tr -d ' ') bytes, sha256 $(shasum -a 256 $T/$v/build/$f | cut -c1-16)"
  done
done
for f in MSXDOS.SYS COMMAND.COM; do
  echo "$f: $(cmp -l $T/055/build/$f $T/053/build/$f | wc -l | tr -d ' ') bytes differ"
done
