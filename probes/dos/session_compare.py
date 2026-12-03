#!/usr/bin/env python3
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
"""session_compare -- compare one session_probe.py output across its machines, step by step.

Per machine and step it takes the screen lines that are new since the step before (as session_view.py), drops the
cursor mark and trailing spaces, and reports the steps whose new lines differ between machines; then the files of
ours on the disk afterwards (name, size, attribute, hash, date, time) where they differ.

    python3 probes/dos/session_compare.py scratchpad/cmd_copy_20261203.out [...]
"""
import re
import sys


def new_lines(prev, cur):
    """the lines of cur after the longest run it shares with prev's end; prev's last line (the prompt being typed
    into) and the cursor mark are left out of the match"""
    p = [l.rstrip(" .") for l in prev[:-1]]
    c = [l.rstrip(" .") for l in cur]
    for k in range(min(len(p), len(c)), 0, -1):
        if p[-k:] == c[:k]:
            return c[k:]
    return c


def parse(path):
    text = open(path).read()
    machines = {}
    for part in re.split(r"^===== ", text, flags=re.M)[1:]:
        key, body = part.split("\n", 1)
        steps, disk = [], {}
        prev, cur, name = [], None, None
        for line in body.splitlines() + ["-- end"]:
            if line.startswith("-- step") or line.startswith("-- disk") or line == "-- end":
                if cur is not None:
                    steps.append((name, new_lines(prev, cur)))
                    prev = cur
                cur = [] if line.startswith("-- step") else None
                name = line[8:] if line.startswith("-- step") else None
            elif line.startswith("   |") and cur is not None:
                cur.append(line[4:].rstrip())
            elif re.match(r"\s+\S+\s+\d+ date=", line):
                f = line.split()
                disk[f[0]] = " ".join(f[1:6])
        # drop the repeated final step the harness prints
        if len(steps) >= 2 and steps[-1][0] == steps[-2][0]:
            steps.pop()
        machines[key.strip()] = (steps, disk)
    return machines


def main():
    rc = 0
    for path in sys.argv[1:]:
        m = parse(path)
        keys = list(m)
        print(f"== {path}: machines {', '.join(keys)}")
        base = keys[0]
        n = max(len(m[k][0]) for k in keys)
        diffs = 0
        for i in range(n):
            rows = {k: (m[k][0][i] if i < len(m[k][0]) else ("(missing)", [])) for k in keys}
            texts = {k: tuple(rows[k][1]) for k in keys}
            if len(set(texts.values())) > 1:
                diffs += 1
                print(f"  step {rows[base][0]}")
                for k in keys:
                    print(f"    {k}: " + " | ".join(texts[k]))
        files = sorted(set().union(*(m[k][1] for k in keys)))
        for f in files:
            vals = {k: m[k][1].get(f, "(absent)") for k in keys}
            if len(set(vals.values())) > 1:
                diffs += 1
                print(f"  file {f}: " + "  ".join(f"{k}=[{v}]" for k, v in vals.items()))
        print(f"  {diffs} difference(s)")
        rc |= diffs > 0
    return 0


if __name__ == "__main__":
    sys.exit(main())
