#!/usr/bin/env python3
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
"""test_comparator -- tools/compare_recorded.py judged on mutations of a recorded answer, no emulator.

Each case mutates the CF-3300's answer to cmd_copy (tests/recorded/cmd_copy.json) as a subject might differ, and
states what the comparator must say: AGREE where only presentation changed (wording mapped to its class, a line
split, DIR's time column, a file under test), DIFFER where information or an effect changed. Every case first checks
that its mutation really changed something, so a mutation that matches nothing cannot pass by accident.

    python3 tools/test_comparator.py
"""
import copy
import json
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, "tools"))
sys.path.insert(0, os.path.join(ROOT, "probes", "lib"))
import compare_recorded as C  # noqa: E402

REF = json.load(open(os.path.join(ROOT, "tests", "recorded", "cmd_copy.json")))["machines"]["CF"]
RELOAD = json.load(open(os.path.join(ROOT, "tests", "recorded", "session_reload.json")))["machines"]["CF"]


def rows_map(ans, fn):
    """apply fn to every screen (a list of rows) of an answer copy; returns (copy, changed?)"""
    sub = copy.deepcopy(ans)
    changed = False
    for st in sub["steps"]:
        new = fn(st["screen"])
        if new != st["screen"]:
            changed = True
            st["screen"] = new
    return sub, changed


def replace_rows(old, new):
    return lambda rows: [r.replace(old, new) for r in rows]


def join_count(rows):
    """DIR's count and free bytes on one line, as a wider screen shows them"""
    out, i = [], 0
    while i < len(rows):
        if re.fullmatch(r"\s*\d+ files?", rows[i]) and i + 1 < len(rows) and re.fullmatch(r"\s*\d+ bytes free\s*", rows[i + 1]):
            out.append(rows[i].rstrip() + "   " + rows[i + 1].strip())
            i += 2
        else:
            out.append(rows[i])
            i += 1
    return out


def add_time(rows):
    return [r + "  8:57p" if re.fullmatch(r"\s*[A-Z0-9]{1,8} +[A-Z0-9]{0,3} +\d+ \d\d-\d\d-\d\d", r) else r for r in rows]


def disk_map(ans, fn):
    sub = copy.deepcopy(ans)
    before = json.dumps(sub["disk"])
    sub["disk"] = [fn(dict(e)) for e in sub["disk"]]
    return sub, json.dumps(sub["disk"]) != before


def free_plus(n):
    return lambda rows: [re.sub(r"(\d+)( bytes free)", lambda m: str(int(m.group(1)) + n) + m.group(2), r) for r in rows]


def both(ans, fn):
    """a screen mutation on an answer that already has a disk mutation"""
    return rows_map(ans, fn)


def cut_last(garble):
    """the first step whose screen ends with a message row that the next screen still shows: that row cut short, as a
    capture mid-print (garble: replaced by text the next screen does not continue)"""
    sub = copy.deepcopy(RELOAD)
    for i, st in enumerate(sub["steps"][:-1]):
        rows = [r for r in st["screen"] if C.M.clean(r)]
        last = rows[-1] if rows else ""
        t = last.strip()
        if len(t) > 12 and not t.startswith("A>") and any(r.strip() == t for r in sub["steps"][i + 1]["screen"]):
            k = st["screen"].index(last)
            st["screen"][k] = "  " + ("Zq9 xx" if garble else t[:len(t) // 2])
            return sub, True
    return sub, False


def case_cases():
    w = {"FILE_NOT_FOUND": r"No such file"}
    yield "A1 the reference against itself", (copy.deepcopy(REF), True), None, True
    yield "A2 File not found reworded, the wording mapped to its class", rows_map(REF, replace_rows("File not found", "No such file")), w, True
    yield "A3 DIR's count and free bytes on one line", rows_map(REF, join_count), None, True
    yield "A4 a time column on DIR's rows", rows_map(REF, add_time), None, True
    yield "A5 MSXDOS.SYS's hash changed (a file under test)", disk_map(REF, lambda e: dict(e, sha256="0" * 64) if e["name"] == "MSXDOS.SYS" else e), None, True
    yield "D1 a size in a DIR listing changed", rows_map(REF, lambda rows: [re.sub(r"^(\s*C2\s+TXT\s+)(\d+)", lambda m: m.group(1) + str(int(m.group(2)) + 1), r) for r in rows]), None, False
    yield "D2 File not found turned into Bad command or file name", rows_map(REF, replace_rows("File not found", "Bad command or file name")), None, False
    yield "D3 a file's date on disk changed", disk_map(REF, lambda e: dict(e, date=e["date"] ^ 1) if e["name"] == "C1.TXT" else e), None, False
    yield "D4 a line of a file's contents shown changed", rows_map(REF, lambda rows: [("  HELL0" if r.strip() == "HELLO" else r) for r in rows]), None, False
    yield "D5 the reworded message without its wording table", rows_map(REF, replace_rows("File not found", "No such file")), None, False
    ours = {"BANNER_COPYRIGHT": "zerobas-dos, BSD-2-Clause"}
    yield "A6 our banner line through our wording table (its year is presentation)", rows_map(REF, replace_rows("Copyright 1984 by Microsoft", "zerobas-dos, BSD-2-Clause")), ours, True
    yield "D6 our banner line without the wording table", rows_map(REF, replace_rows("Copyright 1984 by Microsoft", "zerobas-dos, BSD-2-Clause")), None, False
    yield "A7 a smaller MSXDOS.SYS (one cluster less) and DIR's free bytes 1024 higher", both(
        disk_map(REF, lambda e: dict(e, size=e["size"] - 1024) if e["name"] == "MSXDOS.SYS" else e)[0], free_plus(1024)), None, True
    yield "D7 DIR's free bytes 1024 higher, the files under test unchanged", rows_map(REF, free_plus(1024)), None, False
    yield "A8 a screen caught mid-print (its last row cut short, the next screen continues it; session_reload)", cut_last(False), None, True, RELOAD
    yield "D9 a screen's last row replaced by text the next screen does not continue (session_reload)", cut_last(True), None, False, RELOAD
    yield "D8 a smaller MSXDOS.SYS and DIR's free bytes 2048 higher", both(
        disk_map(REF, lambda e: dict(e, size=e["size"] - 1024) if e["name"] == "MSXDOS.SYS" else e)[0], free_plus(2048)), None, False


def main():
    bad = 0
    for case in case_cases():
        name, (sub, changed), wording, agree = case[:4]
        base = case[4] if len(case) > 4 else REF
        if not changed:
            print(f"FAIL  {name}: the mutation changed nothing")
            bad += 1
            continue
        d = C.compare(base, sub, "CF", wording)
        ok = (not d) == agree
        bad += not ok
        print(f"{'PASS' if ok else 'FAIL'}  {name}: {'AGREE' if not d else f'{len(d)} difference(s), first: {d[0][0]} {d[0][2][:70]}'}")
    print(f"\n{'ALL PASS' if not bad else f'{bad} FAILED'}")
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
