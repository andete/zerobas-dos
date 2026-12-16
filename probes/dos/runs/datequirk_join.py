#!/usr/bin/env python3
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
"""m2_datequirk.sh's output, each case's calls joined into one line (a short key step lets calls slip into the next
step, so per case is what can be compared): python3 probes/dos/runs/datequirk_join.py OUTPUT"""
import re, sys
# join each case's calls (from a "Q:DATE ..." step to the next one) into one line
cur = None; seq = []
for l in open(sys.argv[1]):
    if l.startswith("########"):
        if cur: print("%-22s %s" % (cur, " ".join(seq)))
        cur = None; seq = []; print(l.strip()); continue
    m = re.match(r"\d+: '([^']*)'\s*(?:TIMEOUT)?\s*(?:\(t=[^)]*\))?\s*(.*)", l.strip())
    if not m: continue
    step, calls = m.groups()
    if step.startswith("Q:DATE"):
        if cur: print("%-22s %s" % (cur, " ".join(seq)))
        cur = step + ("" if step != "Q:DATE" else ""); seq = []
    elif step.startswith("K:") and step != "K:\\\\r" and cur == "Q:DATE":
        cur = "ans " + step[2:].replace("\\\\r", "")
    seq += [c.strip() for c in calls.split("|") if c.strip()]
if cur: print("%-22s %s" % (cur, " ".join(seq)))
