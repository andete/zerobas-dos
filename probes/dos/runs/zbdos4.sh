#!/usr/bin/env bash
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
#
# zerobas's disk ROM at tag cbios-disk-rom-4 (= C-BIOS 0.34's cbios_disk.rom, byte for byte), on two pinned machines:
# ZB = zerobas's own machine at that tag (probes/dos/zb_machine.py), CB = C-BIOS 0.34's C-BIOS_MSX1_EU_DISK
# (probes/dos/cbios_machine.py). The start-call probe, the stand-in boot watch, a DOS session with DIR.
# Outputs as committed: scratchpad/{startcall,standin_watch,cmd_dir}_zbdos4_20261213.out
set -u
cd "$(dirname "$0")/../../.."
python3 -u probes/dos/zb_machine.py cbios-disk-rom-4 > /dev/null || exit 1
python3 -u probes/dos/cbios_machine.py v0.34 > /dev/null || exit 1
python3 -u probes/dos/startcall_probe.py ZB CB > scratchpad/startcall_zbdos4_20261213.out 2>&1
python3 -u probes/dos/bootwatch_probe.py ZB CB --standin 1500 > scratchpad/standin_watch_zbdos4_20261213.out 2>&1
python3 -u probes/dos/session_probe.py ZB CB --rows 10 --script probes/dos/runs/cmd_dir.txt > scratchpad/cmd_dir_zbdos4_20261213.out 2>&1
