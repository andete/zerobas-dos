#!/usr/bin/env bash
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
#
# C-BIOS 0.35 (2026-12-20): its disk machine CBDOS_v0_35 and zerobas's machine at the disk-ROM tag it pins
# (cbios-disk-rom-7), built from the two repositories; the two disk ROMs compared by SHA-256, then the blank base disk
# zerobas's FORMAT writes there compared with tests/base/cb_formatted.dsk.gz (cb_base.sh's, made on 0.34).
# Output: evidence/cbios035_20261220.out
set -u
cd "$(dirname "$0")/../../.."
out=evidence/cbios035_20261220.out
{
  cb=$(python3 -u probes/dos/cbios_machine.py v0.35) || exit 1; echo "$cb"
  zb=$(python3 -u probes/dos/zb_machine.py cbios-disk-rom-7) || exit 1; echo "$zb"
  m=$(python3 - <<'PY'
import hashlib, glob, os, sys
sys.path.insert(0, "tools")
import openmsx_paths
md = os.path.join(openmsx_paths.find_user_share(), "machines")
a = open(os.path.join(md, "CBDOS_v0_35", "cbios_disk.rom"), "rb").read()
zs = sorted(glob.glob(os.path.join(md, "ZBDOS_dc659e84c*", "*disk*.rom")))
b = open(zs[0], "rb").read() if zs else b""
print("disk ROM: 0.35", hashlib.sha256(a).hexdigest()[:16], "| zerobas tag 7", hashlib.sha256(b).hexdigest()[:16] if b else "none",
      "->", "SAME" if a == b else "DIFFERENT")
PY
); echo "$m"
  img=/tmp/zerobas-dos/cb_formatted_035.dsk; rm -f $img
  python3 -u probes/dos/session_probe.py CB --keep-blank $img --script probes/dos/runs/cmd_zbformat.txt > /tmp/zerobas-dos/cbios035_base.log 2>&1 || { echo "FORMAT on 0.35 failed"; exit 1; }
  b=$(python3 - "$img" <<'PY'
import gzip, hashlib, sys
new = open(sys.argv[1], "rb").read(); old = gzip.decompress(open("tests/base/cb_formatted.dsk.gz", "rb").read())
print("base disk: 0.35", hashlib.sha256(new).hexdigest()[:16], "| committed (0.34)", hashlib.sha256(old).hexdigest()[:16],
      "->", "SAME" if new == old else f"DIFFERENT ({sum(x != y for x, y in zip(new, old))} bytes)")
PY
); echo "$b"
} > $out.body 2>&1
r="Result: $(grep -E '^disk ROM' $out.body | sed 's/.*-> //') disk ROM as zerobas tag 7; base disk $(grep -E '^base disk' $out.body | sed 's/.*-> //')"
{ echo "$r"; cat $out.body; } > $out; rm -f $out.body; cat $out
