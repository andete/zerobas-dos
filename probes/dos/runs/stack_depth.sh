#!/usr/bin/env bash
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
#
# How deep our stack goes (build-design 3.1: $DB00-$DBFF left to it). A measuring build of our MSXDOS.SYS (STKPAINT:
# its start paints our free memory from the code's end to $DBDF with E5h) runs a busy session with --trace, which
# reports at every warm boot the lowest address no longer E5h (an address of ours, never a value), and SP where the
# ROM calls our disk-error handler. It also paints $DC80-$DCFF (above our part, below every floor measured) and
# keeps $4030's floor: "slack first written" is the lowest of those addresses no longer E5h (DD00: none). The session: internal commands, a program's RET, Not ready (our handler: abort,
# a warm boot), Ctrl-C during DIR, Not ready again answered R twice (the disk out, then back: the ROM retries).
#   bash probes/dos/runs/stack_depth.sh [machines]      default CF HB M2 M5
# Output as committed: scratchpad/stack_depth_20261215.out
#                      scratchpad/stack_depth_s4_20261215.out (slice 4: the code from $D6D5, the new dispatcher)
#                      scratchpad/stack_depth_wp_20261215.out (slice 4: $50A9 at every warm boot)
#                      scratchpad/stack_depth_more_20261215.out (slice 4: the Ctrl-C handler waits for CTRL+STOP's release)
set -u
cd "$(dirname "$0")/../../.."
make -s dos || exit 1
T="${ZEROBAS_DOS_TMP:-/tmp/zerobas-dos}/stack"; rm -rf $T; mkdir -p $T/f
(cd src/msxdos && pasmo --equ STKPAINT=1 msxdos.asm $T/f/MSXDOS.SYS > /dev/null 2>&1) || exit 1
L='LINE 0001 OF THE LONG FILE\r\nLINE 0002 OF THE LONG FILE\r\nLINE 0003 OF THE LONG FILE\r\n\x1a'
python3 -u probes/dos/session_probe.py ${@:-CF HB M2 M5} --subject $T/f --rows 4 --trace build/resident.sym --steps \
  "F:RET.COM=C9" "F:LONG.TXT=\"$L\"" "P:" "T:DIR LONG.TXT" "T:TYPE LONG.TXT" "T:COPY LONG.TXT L2.TXT" "T:DEL L2.TXT" \
  "T:RET" "D:eject" "Q:DIR" "D:main" "P:" "K:DIR\r" "W:0.5" "K:\x03" "P:" "T:RET" \
  "D:eject" "K:DIR\r" "U:Ignore?" "K:R" "U:Ignore?" "D:main" "K:R" "P:" "T:RET" \
  2>&1 | grep -E "^=====|^-- step|TR (STK|DSKERR|WBOOT)"
