#!/usr/bin/env python3
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
"""check_doc_links -- every relative markdown link in the repo's .md files points at a file that exists.

    python3 tools/check_doc_links.py
"""
import os
import re
import subprocess
import sys

REPO = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
LINK = re.compile(r"\]\(([^)\s]+)\)")


def main():
    files = subprocess.run(["git", "ls-files", "-co", "--exclude-standard", "*.md"], cwd=REPO,
                           capture_output=True, text=True, check=True).stdout.split()
    bad = 0
    files = [f for f in files if os.path.exists(os.path.join(REPO, f))]     # a file moved but not yet committed
    for f in files:
        text = open(os.path.join(REPO, f)).read()
        text = re.sub(r"```.*?```", "", text, flags=re.S)          # code blocks hold no links
        for m in LINK.finditer(text):
            target = m.group(1).split("#")[0].split(":")[0] if "://" not in m.group(1) else None
            if not target:
                continue
            path = os.path.normpath(os.path.join(REPO, os.path.dirname(f), target))
            if not os.path.exists(path):
                bad += 1
                line = text[:m.start()].count("\n") + 1
                print(f"{f}:{line}: broken link {m.group(1)}")
    print(f"{'PASS' if not bad else 'FAIL'}  doc links: {len(files)} files, {bad} broken")
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
