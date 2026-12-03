#!/usr/bin/env python3
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
"""session_view -- read a session_probe.py output: per machine and step, only the screen lines that are new since the
step before (the longest overlap of the two screens is dropped), then the files of ours on the disk afterwards.

    python3 probes/dos/session_view.py scratchpad/cmd_copy_20261203.out [CF]
"""
import re
import sys


def new_lines(prev, cur):
    for k in range(min(len(prev), len(cur)), 0, -1):
        if prev[-k:] == cur[:k]:
            return cur[k:]
    return cur


def main():
    path = sys.argv[1]
    only = sys.argv[2] if len(sys.argv) > 2 else None
    text = open(path).read()
    for part in re.split(r"^===== ", text, flags=re.M)[1:]:
        key, body = part.split("\n", 1)
        if only and key.strip() != only:
            continue
        print(f"===== {key.strip()}")
        prev, step = [], None
        for line in body.splitlines():
            if line.startswith("-- step"):
                if step is not None:
                    print_step(step, prev_shown, cur)
                step, cur = line[8:], []
                prev_shown = prev
            elif line.startswith("   |"):
                cur.append(line[4:])
                prev = cur
            elif line.startswith("-- disk after"):
                if step is not None:
                    print_step(step, prev_shown, cur)
                    step = None
                print("   disk after (files with bytes shown are ours):")
            elif "bytes=" in line or re.match(r"\s+[CDR][0-9A-Z]*\.(TXT|DAT|BAK|TMP|OLD|NEW)\s", line):
                print(line)
    return 0


def print_step(step, prev, cur):
    print(f"  {step}")
    for l in new_lines(prev, cur):
        print(f"      {l}")


if __name__ == "__main__":
    sys.exit(main())
