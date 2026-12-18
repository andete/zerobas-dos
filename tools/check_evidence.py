#!/usr/bin/env python3
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
"""Every tracked file under evidence/ is cited from outside it.

evidence/ keeps the runs that back a finding: a doc, a TODO item, a run script's header or a tool names each one.
A file is cited when its name appears in a tracked file outside evidence/ (a link, a path, or the bare name, as a run
script's "Output as committed" line gives it). A run nothing cites is not evidence: cite it where its finding is
written, or leave it out of the commit. evidence/README.md is exempt.

    python3 tools/check_evidence.py          exit 1 and the uncited names, or exit 0
"""
import os
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
EXEMPT = {"README.md"}


def tracked():
    out = subprocess.run(["git", "ls-files", "-z"], cwd=ROOT, capture_output=True, check=True).stdout
    return [p for p in out.decode().split("\0") if p]


def main():
    paths = tracked()
    ev = sorted(os.path.basename(p) for p in paths if p.startswith("evidence/"))
    text = []
    for p in paths:
        if p.startswith("evidence/"):
            continue
        try:
            with open(os.path.join(ROOT, p), encoding="utf-8", errors="replace") as f:
                text.append(f.read())
        except (IsADirectoryError, FileNotFoundError):
            continue
    blob = "\n".join(text)
    bad = [n for n in ev if n not in EXEMPT and n not in blob]
    if bad:
        print(f"evidence-check: {len(bad)} file(s) under evidence/ cited from nowhere:")
        for n in bad:
            print("   evidence/" + n)
        return 1
    print(f"evidence-check: {len(ev)} files, each cited")
    return 0


if __name__ == "__main__":
    sys.exit(main())
