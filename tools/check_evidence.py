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
# 2026-12-18: older runs nothing cites, kept until Joost decides (delete, or cite where their finding is written);
# this list only shrinks
PENDING = {
    "absbuf_VG_20261203.out", "bootin_128_20261203.out", "bootin_2432_20261203.out", "bootin_inplace_20261203.out",
    "bootin_small_20261203.out", "dossession_capture_20261203.out", "f37d_CF_refactor.out", "f37d_HBCF_20261203.out",
    "f37d_HB_20261203.out", "m1_calls_judge_20261215.out", "m1_handlers_20261215.out", "m1_stream_judge_20261215.out",
    "m2_calls_judge_20261215.out", "m2_stream_judge_20261215.out", "recorded_record_20261213.out",
    "recorded_verify3_20261213.out", "recorded_verify_fix_20261213.out", "recorded_verify_m5_20261213.out",
    "recorded_verify_stream_20261215.out",
}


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
    bad = [n for n in ev if n not in EXEMPT | PENDING and n not in blob]
    if bad:
        print(f"evidence-check: {len(bad)} file(s) under evidence/ cited from nowhere:")
        for n in bad:
            print("   evidence/" + n)
        return 1
    print(f"evidence-check: {len(ev)} files, each cited" + (f" ({len(PENDING)} pending a decision)" if PENDING else ""))
    return 0


if __name__ == "__main__":
    sys.exit(main())
