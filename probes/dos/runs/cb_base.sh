#!/usr/bin/env bash
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
#
# M3's boot disk (build-design.md 5): a blank 720 KB disk formatted by zerobas's disk ROM on C-BIOS 0.34's disk machine
# (0.35 writes the same bytes: evidence/cbios035_20261220.out, cbios035.sh)
# (CB: Microsoft's COMMAND.COM hands FORMAT to the ROM's $4025, cmd_zbformat.txt), kept gzipped as
# tests/base/cb_formatted.dsk.gz. Its sector 0 is zerobas's boot code, the rest FATs, an empty root and FORMAT's fill:
# no byte of Microsoft's. session_probe --base cb boots from it -- with Microsoft's two files copied on to record the
# reference answers, with ours alone in CI.
set -u
cd "$(dirname "$0")/../../.."
img=/tmp/zerobas-dos/cb_formatted.dsk
rm -f $img
python3 -u probes/dos/session_probe.py CB --keep-blank $img --script probes/dos/runs/cmd_zbformat.txt > /tmp/zerobas-dos/cb_base.log 2>&1 || exit 1
python3 - "$img" <<'PY'
import gzip, hashlib, sys
d = open(sys.argv[1], "rb").read()
assert len(d) == 737280 and d[512:515] == b"\xF9\xFF\xFF" and not any(d[7 * 512:14 * 512:32]), "not a blank 720 KB disk"
open("tests/base/cb_formatted.dsk.gz", "wb").write(gzip.compress(d, mtime=0))
print("Result: tests/base/cb_formatted.dsk.gz, sha256", hashlib.sha256(d).hexdigest()[:16])
PY
