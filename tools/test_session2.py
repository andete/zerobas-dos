#!/usr/bin/env python3
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
"""session2_probe, with no emulator: its clean-room guard refuses every step that could show an original file, and
its comparison of a recorded answer finds one changed character, byte of the disk or timeout.

    python3 tools/test_session2.py
"""
import copy
import json
import os
import sys

REPO = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(REPO, "probes", "dos"))
sys.path.insert(0, os.path.join(REPO, "probes", "lib"))
import probe_tmp  # noqa: E402
import session2_probe as S  # noqa: E402

REFUSED = [["T:TYPE *.*"], ["T:TYPE COMMAND2"], ["T:COPY *.COM CON"], ["T:CONCAT *.SYS X"], ["T:FILT <MSXDOS2.SYS"],
           ["T:TYPE ONE.TXT + M*.*"], ["T:TYPE \\"], ["Q:TYPE XCOPY.COM/B"], ["K:TYPE A:\\COMMAND2.COM\\r"],
           ["K:TYPE COMM", "K:AND2.COM\\r"],
           ["T:REN COMMAND2.COM C2.COM", "T:TYPE C2.COM"], ["T:COPY MSXDOS2.SYS X.TXT", "T:TYPE X.TXT"]]
ALLOWED = [["T:TYPE ONE.TXT/B"], ["T:COPY *.TXT CON"], ["T:COPY COMMAND2.COM SH"], ["T:DIR *.COM"], ["T:FILT <ONE.TXT"]]


def refused(steps):
    try:
        S.guard(steps, ["XCOPY.COM"])
    except SystemExit:
        return True
    return False


def main():
    bad = [f"guard let through: {s}" for s in REFUSED if not refused(s)]
    bad += [f"guard refused: {s}" for s in ALLOWED if refused(s)]
    names = sorted(f for f in os.listdir(S.ANSWERS) if f.endswith(".json"))
    for f in names:
        rec = json.load(open(os.path.join(S.ANSWERS, f)))
        if rec["script"] != S.load(f[3:-5])["lines"]:
            bad.append(f"{f}: recorded from another text of its script")
        for k, a in rec["machines"].items():
            if S.difference(a, copy.deepcopy(a)) is not None:
                bad.append(f"{f} {k}: differs from itself")
            if any(st["timeout"] for st in a["steps"]):
                bad.append(f"{f} {k}: a step timed out")
    a = json.load(open(os.path.join(S.ANSWERS, "d2_copy.json")))["machines"]["ST"]
    for what, change in (("a character on the screen", lambda x: x["steps"][5]["screen"].__setitem__(0, "?")),
                         ("the console stream", lambda x: x["stream"].__setitem__(5, x["stream"][5] + "?")),
                         ("a file's hash", lambda x: x["disk"]["entries"][2].__setitem__("sha256", "0")),
                         ("a file missing", lambda x: x["disk"]["entries"].pop()),
                         ("the free space", lambda x: x["disk"].__setitem__("free", 1)),
                         ("a timeout", lambda x: x["steps"][5].__setitem__("timeout", True)),
                         ("a step missing", lambda x: (x["steps"].pop(), x["stream"].pop()))):
        b = copy.deepcopy(a)
        change(b)
        if S.difference(a, b) is None:
            bad.append(f"not seen: {what}")
    copyright = copy.deepcopy(a)                  # what ours may differ in ($DOS2SUBJECT), and nothing more
    copyright["stream"][0] = "MSX-DOS version 2.30{0D}{0A}" + S.THEIRS + "{0D}{0A}"
    ours = probe_tmp.tmp("ours")                  # a folder with both files of ours
    os.makedirs(ours, exist_ok=True)
    for n in ("MSXDOS2.SYS", "COMMAND2.COM"):
        open(os.path.join(ours, n), "w").close()
    if S.THEIRS in S.as_ours(copyright, ours)["stream"][0] or S.as_ours(a, ours)["steps"] != a["steps"]:
        bad.append("as_ours: not only the copyright line")
    stamped = next(i for i, e in enumerate(a["disk"]["entries"]) if e["time"])
    for late, subject, same in ((8, "x", True), (9, "x", False), (2, "", False)):
        b = copy.deepcopy(a)
        b["disk"]["entries"][stamped]["time"] += late
        os.environ["DOS2SUBJECT"] = subject
        if (S.difference(a, b) is None) != same:
            bad.append(f"a time {late * 2} s later, ours={bool(subject)}: judged wrongly")
    os.environ["DOS2SUBJECT"] = "x"
    for x, y, same in (("9 10:01a", "9 10:02a", True), ("9 10:01a", "9 10:03a", False), ("8 10:01a", "9 10:01a", False),
                       ("10:59a", "11:00a", True)):
        if S.near(x, y) != same:
            bad.append(f"near({x!r}, {y!r}): judged wrongly")
    del os.environ["DOS2SUBJECT"]
    if S.near("10:01a", "10:02a"):
        bad.append("near: a minute allowed without a file of ours")
    print("\n".join(bad) if bad else f"session2: guard and comparison OK, {len(names)} recordings match their scripts")
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
