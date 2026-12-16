#!/usr/bin/env bash
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
#
# M2 (2026-12-16): what slice 4's commands hand to the BDOS and the BIOS, on Microsoft's pair, before ours is coded:
#   - MODE: the width cells before and after (probes/dos/sv.asm: LINL40 LINL32 LINLEN CRTCNT SCRMOD) and the BIOS
#     calls it makes through page 0's CALSLT / CALLF (session_probe ZB_CALSLT: IX, IY; ruling 2026-12-03);
#   - VERIFY ON / OFF: E at function 2Eh; DATE and TIME with arguments: the registers at SDATE (2Bh) / STIME (2Dh)
#     (ZB_REGS: the crossing, rulings 2026-12-03 / 2026-12-14), including the format-1 machine's refused 2001-3-3
#     and the Enter after it (which calls GDATE and SDATE in cmd_open_date);
#   - the program search: its SFIRST's FCB (ZB_FCB, ruling 2026-12-16) for a name with only a .BAT, and the order
#     of a .BAT / .TXT before a .COM of the same name in the directory (XB: XB.BAT first; XT: XT.TXT first; XO:
#     XO.TXT only).
# Prediction: MODE n writes LINL40 and LINLEN and calls INITXT ($006C); SDATE gets HL = the year, D the month, E the
# day; the program search's FCB has the extension '???'.
# Result: MODE n <= 32 writes LINL32 and calls INIT32 ($006F), above 32 LINL40 and INITXT ($006C) -- the CF-3300
# runs DOS in SCREEN 1 at 29 (27 1D 1D 18 01); VERIFY: E = 1 / 0; SDATE: HL the year, D the month, E the day; STIME:
# H L D the hours, minutes, seconds, E = 0 (12a -> 0, 1:30p -> 13); the program search's FCB is NAME.??? and the
# first .COM or .BAT in the directory wins (XB.BAT ran before XB.COM; XT.TXT passed with an SNEXT); a batch file is
# FOPENed at $D62F for every line, read one byte at a time (DMA $D428). XO lost its O (a typing race): not measured.
# On the format-1 machine the Enter after a refused 2001-3-3 calls GDATE, then SDATE with DE = D30D: unexplained.
# Output: scratchpad/m2_slice4_20261216.out
#   bash probes/dos/runs/m2_slice4.sh [machines]          default CF HB
set -u
cd "$(dirname "$0")/../../.."
T=${ZEROBAS_DOS_TMP:-/tmp/zerobas-dos}/m2_slice4; rm -rf $T; mkdir -p $T
(cd probes/dos && pasmo sv.asm $T/SV.COM) || exit 1
SV=$(xxd -p $T/SV.COM | tr -d '\n')
for m in ${@:-CF HB}; do
  if [ $m = CF ]; then D1="85-02-03"; D2="2001-3-3"; D3="3-3-2001"; DB="85-2-30"
  else D1="2-3-85"; D2="3-3-2001"; D3="3-3-79"; DB="2001-3-3"; fi
  { echo "F:SV.COM=$SV"
    echo 'F:XB.BAT="REM XB.BAT RAN\r\n"'; echo "F:XB.COM=1E420E02CD0500C9"
    echo 'F:XT.TXT="XT\r\n\x1a"'; echo "F:XT.COM=1E540E02CD0500C9"; echo 'F:XO.TXT="XO\r\n\x1a"'
    for l in SV "MODE 32" SV "MODE 20" SV "MODE 40" SV "VERIFY ON" "VERIFY OFF" XB XT XO \
             "DATE $D1" "DATE $D2" "DATE $D3" "TIME 12:34:56" "TIME 7" "TIME 12:00a" "TIME 1:30p" "TIME 1:30a" \
             "TIME 13" "TIME 12p"; do echo "T:$l"; done
    echo "Q:DATE $DB"; echo 'K:\r'; echo "Q:DATE"; echo 'K:\r'
    echo "Q:TIME 7:60"; echo 'K:\r'; echo "Q:TIME 24"; echo 'K:\r'
  } > $T/$m.txt
  echo "######## $m"
  ZB_CALLS=1 ZB_REGS=1 ZB_FCB=1 ZB_CALSLT=1 python3 -u probes/dos/session_probe.py $m --rows 6 --script $T/$m.txt \
      > $T/$m.log 2>&1
  # per step: the calls that matter here (no console output, no prompt's), and the screen's last rows
  python3 - $T/$m.log <<'P'
import re, sys
step = None
for l in open(sys.argv[1]):
    if l.startswith("-- step"):
        step = l.strip(); print(step)
    elif l.startswith("CL ") and step:
        x = re.sub(r"^CL t=[0-9.]* ", "", l.strip())
        if re.search(r"C=(02|19|0A|0E|09|01) ", x) or "CHPUT" in x:
            continue
        print("   ", re.sub(r" (IY|SP|AF2|BC2|DE2|HL2)=\S+", "", x).replace(" FCB=", ""))
    elif l.startswith("   |") and step:
        print(l.rstrip())
P
done
