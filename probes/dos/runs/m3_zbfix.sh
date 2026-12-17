#!/usr/bin/env bash
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
#
# D-M3CBIOS: zerobas's fixes for the five scripts left on its side (device names in the FCB functions, the disk-error
# handler entered with page 1 on RAM, SFIRST's DTA drive byte), checked on a machine of our own built from the zerobas
# commit ZB_REV (zb_machine.py; never the machine zerobas reinstalls). Per script: Microsoft's pair recorded there
# (--base cb, as recorded_cb.sh), then both ours judged against that answer (as subject.sh SUBJECT_CB=1). The
# recordings stay in the temp root; tests/recorded_cb/ (C-BIOS 0.34) is untouched.
#   bash probes/dos/runs/m3_zbfix.sh [script ...]
# Output as committed: scratchpad/m3_zbfix_20261217.out
set -u
cd "$(dirname "$0")/../../.."
REV=${ZB_REV:-9bd48674c}
SUITES=${@:-session_errors cmd_open_wp cmd_progenv cmd_copy cmd_reload_drive}
T="${ZEROBAS_DOS_TMP:-/tmp/zerobas-dos}/m3_zbfix"
rm -rf $T; mkdir -p $T/files $T/ms $T/ours
make -s dos || exit 1
cp build/MSXDOS.SYS build/COMMAND.COM $T/files/
M=$(python3 -u probes/dos/zb_machine.py $REV | sed -n 's/^machine \([^:]*\):.*/\1/p')
[ -n "$M" ] || { echo "no machine built"; exit 1; }
echo "zerobas $REV: machine $M"
export CB_MACHINE=$M
for s in $SUITES; do
  python3 -u probes/dos/session_probe.py CB --base cb --script probes/dos/runs/$s.txt \
      --record $T/ms/$s.json > $T/ms/$s.log 2>&1
  python3 -u probes/dos/session_probe.py CB --base cb --subject $T/files --script probes/dos/runs/$s.txt \
      --record $T/ours/$s.json > $T/ours/$s.log 2>&1
  echo "######## $s"
  python3 tools/compare_recorded.py --wording src/wording.json $T/ms/$s.json $T/ours/$s.json CB 2>&1
done
