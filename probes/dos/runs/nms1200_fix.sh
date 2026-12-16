#!/usr/bin/env bash
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
#
# phase0-f37d rule 6 on the NMS 1200 again, on openMSX's corrected extension (openMSX 6f9fe7250, 2026-12-13: the
# WD2793's registers reachable in page 2 as well as page 1, `mem size 0x8000`). The installed openMSX still has the
# old file, so this runs on an overlay user share (OPENMSX_USER_DATA): links to every entry of the user's share, and
# an extensions/ holding the corrected Philips_NMS_1200.xml from the openMSX checkout (OPENMSX_SRC, default
# ../openmsx beside this repo). Nothing installed is changed.
#   bash probes/dos/runs/nms1200_fix.sh [f37d] [boot]      default: both
#   f37d  rule 6: f37d E3 on the VG-8020 + NMS 1200, without and with --sltsync   -> scratchpad/nms1200_fix_20261215.out
#   boot  rule 10 / X3: does the oracle disk now boot MSX-DOS there (bootwatch --oracle, then a session: P:, DIR)
#                                                                          -> scratchpad/nms1200_fix_boot_20261215.out
#   installed  after the installed app's file was corrected by hand (2026-12-15, the same one line; the original kept
#              outside the repo): the boot session with no overlay      -> scratchpad/nms1200_installed_20261215.out
set -u
cd "$(dirname "$0")/../../.."
SRC=${OPENMSX_SRC:-$(cd "$(dirname "$0")/../../../.." && pwd)/openmsx}
U=$HOME/.openMSX/share
O="${ZEROBAS_DOS_TMP:-/tmp/zerobas-dos}/nms1200_share"
rm -rf "$O"; mkdir -p "$O/extensions"
for e in "$U"/*; do [ "$(basename "$e")" = extensions ] || ln -s "$e" "$O/"; done
for e in "$U"/extensions/*; do ln -s "$e" "$O/extensions/"; done
git -C "$SRC" show 6f9fe7250:share/extensions/Philips_NMS_1200.xml > "$O/extensions/Philips_NMS_1200.xml" || exit 1
case " ${*:-} " in *" installed "*)
  I=$(python3 -c "import sys; sys.path.insert(0,'tools'); import openmsx_paths as P; print(P.first_existing(P.SHARE_CANDIDATES, 'share'))")
  o=scratchpad/nms1200_installed_20261215.out
  echo "installed extension: $(grep -o 'mem base="0x4000" size="0x[0-9]*"' "$I/extensions/Philips_NMS_1200.xml")" > $o
  python3 -u probes/dos/session_probe.py VG --rows 6 --steps "P:" "T:DIR SPLIT1.COM" >> $o 2>&1
  exit 0;;
esac
ext="extension in use: $(grep -o 'mem base="0x4000" size="0x[0-9]*"' "$O/extensions/Philips_NMS_1200.xml")"
export OPENMSX_USER_DATA="$O"
parts=${@:-f37d boot}
case " $parts " in *" f37d "*)
  o=scratchpad/nms1200_fix_20261215.out; echo "$ext" > $o
  echo "######## f37d, corrected extension" >> $o
  python3 -u probes/dos/f37d_probe.py VG >> $o 2>&1
  echo "######## f37d --sltsync, corrected extension" >> $o
  python3 -u probes/dos/f37d_probe.py VG --sltsync >> $o 2>&1;;
esac
case " $parts " in *" boot "*)
  o=scratchpad/nms1200_fix_boot_20261215.out; echo "$ext" > $o
  echo "######## bootwatch --oracle, corrected extension" >> $o
  python3 -u probes/dos/bootwatch_probe.py VG --oracle >> $o 2>&1
  echo "######## session, corrected extension" >> $o
  python3 -u probes/dos/session_probe.py VG --rows 12 --steps "P:" "T:DIR" >> $o 2>&1;;
esac
