#!/usr/bin/env python3
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
"""check_doc_links -- every relative markdown link in the repo's .md files points at a file that exists, and a
#section in it at a heading of that page (GitHub's anchors).

    python3 tools/check_doc_links.py
"""
import os
import re
import subprocess
import sys

REPO = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
LINK = re.compile(r"\]\(([^)\s]+)\)")


def anchors(text):
    """the anchors GitHub gives a page's headings"""
    seen, out = {}, set()
    for h in re.findall(r"^#{1,6} (.*)$", re.sub(r"```.*?```", "", text, flags=re.S), flags=re.M):
        h = re.sub(r"[`*]", "", re.sub(r"\[([^\]]*)\]\([^)]*\)", r"\1", h)).strip().lower()
        s = re.sub(r"[^\w\- ]", "", h).replace(" ", "-")
        n = seen.get(s, 0)
        seen[s] = n + 1
        out.add(f"{s}-{n}" if n else s)
    return out


def main():
    files = subprocess.run(["git", "ls-files", "-co", "--exclude-standard", "*.md"], cwd=REPO,
                           capture_output=True, text=True, check=True).stdout.split()
    bad = 0
    files = [f for f in files if os.path.exists(os.path.join(REPO, f))]     # a file moved but not yet committed
    for f in files:
        text = open(os.path.join(REPO, f)).read()
        text = re.sub(r"```.*?```", "", text, flags=re.S)          # code blocks hold no links
        for m in LINK.finditer(text):
            if "://" in m.group(1):
                continue
            target, _, anchor = m.group(1).partition("#")
            target = target.split(":")[0]
            path = os.path.normpath(os.path.join(REPO, os.path.dirname(f), target)) if target else os.path.join(REPO, f)
            if not os.path.exists(path) or (anchor and path.endswith(".md") and anchor not in anchors(open(path).read())):
                bad += 1
                line = text[:m.start()].count("\n") + 1
                print(f"{f}:{line}: broken link {m.group(1)}")
    print(f"{'PASS' if not bad else 'FAIL'}  doc links: {len(files)} files, {bad} broken")
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
