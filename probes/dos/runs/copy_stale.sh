#!/usr/bin/env bash
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
#
# D-M3CBIOS, cmd_drive: Microsoft's `COPY C:X Y` (a drive that is not there) said "Write error" after "Invalid drive
# specification" the first time (an FOPEN with the buffer at $0100), not later (COPY.md: read as acting on what the
# buffer held). What decides it? Before each `COPY C:X Y`, programs of ours leave known bytes at $0100: P0 37 zeros,
# PX drive 1 + "X       TXT" (no such file), PT drive 1 + "T1      TXT" (a file there), SD (cmd_drive's own program).
# Each program jumps over its data: at $0100 `JP 0140h`; at $0140 LDIR 37 bytes from $0160 to $0100, RET. Then
# what the first COPY after the start needs: after PT, after a COPY to a drive not there, after a good COPY, after
# DIR / TYPE, and after BASIC and CALL SYSTEM (COMMAND.COM loaded again); then, each from the start, one program
# before the first COPY: P0 PX PT as above, PD drive byte 1Eh + T1.TXT, PF T1.TXT with the rest FFh, PB drive B. On the CF-3300 under Microsoft's two files: the screens and
# the calls (FOPEN's DE). No Microsoft byte is read: $0100 holds our program's bytes when each COPY starts.
#   DOSDISK=... bash probes/dos/runs/copy_stale.sh
# Output as committed: scratchpad/copy_stale_20261217.out
set -u
cd "$(dirname "$0")/../../.."
T="${ZEROBAS_DOS_TMP:-/tmp/zerobas-dos}/copy_stale"
mkdir -p "$T"
prog() {  # $1: 37 bytes of data (hex) -> the program's hex
  python3 -c '
import sys
d = bytes.fromhex(sys.argv[1]); assert len(d) == 37
p = bytearray(0x60 + 37)
p[0:3] = bytes([0xC3, 0x40, 0x01])
p[0x40:0x4C] = bytes([0x21, 0x60, 0x01, 0x11, 0x00, 0x01, 0x01, 0x25, 0x00, 0xED, 0xB0, 0xC9])
p[0x60:] = d
print(p.hex().upper())' "$1"
}
Z=$(python3 -c 'print("00"*37)')
X=$(python3 -c 'print(("01" + b"X       TXT".hex() + "00"*25).upper())')
TT=$(python3 -c 'print(("01" + b"T1      TXT".hex() + "00"*25).upper())')
D=$(python3 -c 'print(("1E" + b"T1      TXT".hex() + "00"*25).upper())')   # drive byte 1Eh (as SD's first byte)
FF=$(python3 -c 'print(("01" + b"T1      TXT".hex() + "FF"*25).upper())')  # the rest FFh
B=$(python3 -c 'print(("02" + b"T1      TXT".hex() + "00"*25).upper())')   # drive B
files() {
  echo "F:SD.COM=1EFF0E0ECD0500C6305F0E02CD05000E19CD0500C6305F0E02CD0500C9"
  echo "F:P0.COM=$(prog $Z)"
  echo "F:PX.COM=$(prog $X)"
  echo "F:PT.COM=$(prog $TT)"
  echo "F:PD.COM=$(prog $D)"
  echo "F:PF.COM=$(prog $FF)"
  echo "F:PB.COM=$(prog $B)"
  echo 'F:T1.TXT="HELLO\r\n\x1a"'
  printf 'S:\nK:\\r\nP:\n'
}
# 1: straight after boot, again, then after each program; 2-6: what the first COPY after the start needs
run() {  # $1 name, $2 steps (printf format)
  { files; printf "$2"; } > $T/$1.txt
  python3 -u probes/dos/session_probe.py CF --script $T/$1.txt > $T/$1.log 2>&1
  echo "######## $1"
  awk '/^-- disk/{f=1} !f' $T/$1.log | grep -E "^-- step|TIMEOUT|^   \||^CL .*0005 C=(0F|10|16|0E|11|1A|27|26|15)" |
    grep -v "^   |\s*$" | grep -v -E 'MSXDOS +SYS|COMMAND +COM|Copyright' |
    awk '/^-- step/{sub(/\(t=.*/,""); print; n=0; next} /^CL/{s="     "; for (i=4;i<=NF;i++) if ($i ~ /^(C|DE)=/) s=s" "$i; print s; next} {n++; if (n<=3) print}'
}
run s1 'T:COPY C:X Y\nT:COPY C:X Y\nT:SD\nT:COPY C:X Y\nT:P0\nT:COPY C:X Y\nT:PX\nT:COPY C:X Y\nT:PT\nT:COPY C:X Y\n'
run s2 'T:PT\nT:COPY C:X Y\nT:COPY C:X Y\n'
run s3 'T:COPY T1.TXT C:\nT:COPY C:X Y\n'
run s4 'T:COPY T1.TXT Z.TXT\nT:COPY C:X Y\n'
run s5 'T:DIR\nT:TYPE T1.TXT\nT:COPY C:X Y\n'
run s6 'T:COPY C:X Y\nQ:BASIC\nQ:CALL SYSTEM\nP:\nT:COPY C:X Y\n'
# 7-12: from the start, one program of ours, then the first COPY: which bytes at $0100 decide the FOPEN
for v in P0 PX PT PD PF PB; do run s_$v "T:$v\nT:COPY C:X Y\n"; done
