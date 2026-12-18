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


def calls_map(ans, fn, steps=None):
    """the answer's recorded calls, each step's list through fn (only the given steps, when named)"""
    sub = copy.deepcopy(ans)
    before = json.dumps(sub.get("calls"))
    sub["calls"] = [fn(list(c)) if steps is None or i in steps else c for i, c in enumerate(sub.get("calls", []))]
    return sub, json.dumps(sub["calls"]) != before


def stream_sub(ans, step, old, new):
    """the answer's console stream, in one step, with the first `old` replaced by `new`"""
    sub = copy.deepcopy(ans)
    t = sub["stream"][step]
    sub["stream"][step] = t.replace(old, new, 1)
    return sub, sub["stream"][step] != t


def first_only(old, new):
    """the first token equal to old replaced by new (None: removed)"""
    def fn(toks):
        if old in toks:
            k = toks.index(old)
            toks[k:k + 1] = [] if new is None else new
        return toks
    return fn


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


CTRL = json.load(open(os.path.join(ROOT, "tests", "recorded", "session_ctrl.json")))["machines"]["CF"]


def ctrl_c(how):
    """session_ctrl (CF-3300): the first "^C" row, from the step that shows it on -- 'over': printed over the
    start of the row above (a carriage return before it, no line feed); 'gone': removed"""
    sub = copy.deepcopy(CTRL)
    changed = False
    for st in sub["steps"]:
        rows = st["screen"]
        k = next((j for j, r in enumerate(rows) if r.strip() == "^C"), None)
        if k is None or k == 0:
            continue
        if how == "over":
            above = rows[k - 1]
            rows[k - 1] = "  ^C" + above.strip()[2:]
            del rows[k]
            rows.append("")
        else:
            del rows[k]
            rows.append("")
        changed = True
    return sub, changed


def later_ctrl_c():
    """session_ctrl (CF-3300): Ctrl-C taking one TYPE row later -- an extra LONG.TXT row before the "^C" row"""
    sub = copy.deepcopy(CTRL)
    changed = False
    for st in sub["steps"]:
        rows = st["screen"]
        k = next((j for j, r in enumerate(rows) if r.strip() == "^C"), None)
        m = re.match(r"\s*LINE (\d{4}) OF THE LONG FILE$", rows[k - 1]) if k else None
        if m is None:
            continue
        rows.insert(k, "  LINE %04d OF THE LONG FILE" % (int(m.group(1)) + 1))
        del rows[0]
        changed = True
    return sub, changed


def snapshot_late():
    """cmd_copy (CF-3300): every snapshot step (K: W: D: B:) shows the screen of the marker step that follows it --
    the same run, caught later"""
    sub = copy.deepcopy(REF)
    steps = sub["steps"]
    changed = False
    for i, st in enumerate(steps):
        if st["step"][:2] in ("K:", "W:", "D:", "B:"):
            nxt = next((s for s in steps[i + 1:] if s["step"][:1] in "TPQSU"), None)
            if nxt is not None and nxt["screen"] != st["screen"]:
                st["screen"] = list(nxt["screen"])
                changed = True
    return sub, changed


def ctrl_prompt_drive():
    """session_ctrl (CF-3300): the prompt after the Ctrl-C shows drive B, not A -- a non-listing item in a group that
    types a control key"""
    sub = copy.deepcopy(CTRL)
    changed = False
    for st in sub["steps"]:
        rows = st["screen"]
        k = next((j for j, r in enumerate(rows) if r.strip() == "^C"), None)
        if k is not None and k + 1 < len(rows) and rows[k + 1].strip().startswith("A>"):
            rows[k + 1] = rows[k + 1].replace("A>", "B>", 1)
            changed = True
    return sub, changed


PROGENV = json.load(open(os.path.join(ROOT, "tests", "recorded", "cmd_progenv.json")))["machines"]["CF"]


def progenv_rows(fn):
    """cmd_progenv (CF-3300): every screen's rows through fn"""
    sub = copy.deepcopy(PROGENV)
    changed = False
    for st in sub["steps"]:
        new = [fn(r) for r in st["screen"]]
        changed = changed or new != st["screen"]
        st["screen"] = new
    return sub, changed


def tear(part):
    """cmd_progenv (CF-3300): the first U:E screen that shows "A>PROGENV B" shows its start (part) above it, once"""
    sub = copy.deepcopy(PROGENV)
    for st in sub["steps"]:
        rows = st["screen"]
        k = next((j for j, r in enumerate(rows) if r.strip() == "A>PROGENV B"), None)
        if k is not None and st["step"] == "U:E":
            rows.insert(k, "  " + part)
            del rows[0]
            return sub, True
    return sub, False


MOREM5 = json.load(open(os.path.join(ROOT, "tests", "recorded", "cmd_more.json")))["machines"]["M5"]


def half_tear():
    """cmd_more (NMS 8255), the U: screen as ours once showed it: above "A>TYPE NUL", a row caught half-copied -- that
    row up to column 13, then the row above it ("File not found") from there: "A>TYPE NUL und" """
    sub = copy.deepcopy(MOREM5)
    for st in sub["steps"]:
        rows = st["screen"]
        k = next((j for j, r in enumerate(rows) if r.strip() == "A>TYPE NUL"), None)
        if k is not None and k > 0 and st["step"].startswith("U:") and rows[k - 1].strip() == "File not found":
            w = max(len(rows[k]), len(rows[k - 1]))
            rows.insert(k, rows[k].ljust(w)[:13] + rows[k - 1].ljust(w)[13:])
            del rows[0]
            return sub, True
    return sub, False


def extra_prompt():
    """cmd_progenv (CF-3300): "A>PROGENV 9" twice in every screen that shows it"""
    sub = copy.deepcopy(PROGENV)
    changed = False
    for st in sub["steps"]:
        rows = st["screen"]
        k = next((j for j, r in enumerate(rows) if r.strip() == "A>PROGENV 9"), None)
        if k is not None:
            rows.insert(k, rows[k])
            del rows[0]
            changed = True
    return sub, changed


COPYM2 = json.load(open(os.path.join(ROOT, "tests", "recorded", "cmd_copy.json")))["machines"]["M2"]
SCTRL = json.load(open(os.path.join(ROOT, "tests", "recorded", "session_ctrl.json")))["machines"]["CF"]
DIRREC = json.load(open(os.path.join(ROOT, "tests", "recorded", "cmd_dir.json")))["machines"]["CF"]


def dir_row(name, ext):
    """cmd_dir (CF-3300): every DIR row of MSXDOS.SYS (name, ext SYS) or COMMAND.COM (ext other than COM: renamed)
    changed -- MSXDOS.SYS's size and date, COMMAND.COM's extension"""
    sub = copy.deepcopy(DIRREC)
    changed = False
    for st in sub["steps"]:
        new = []
        for r in st["screen"]:
            if name == "MSXDOS" and re.match(r"\s*MSXDOS\s+SYS\s+\d+", r):
                r = re.sub(r"(MSXDOS\s+SYS\s+)\d+(\s+)\S+", lambda m: m.group(1) + "1717" + m.group(2) + "12-15-26", r)
            elif name == "COMMAND" and re.match(r"\s*COMMAND\s+COM\s+\d+", r):
                r = r.replace("COMMAND  COM", "COMMAND  " + ext)
            changed = changed or r != st["screen"][len(new)]
            new.append(r)
        st["screen"] = new
    return sub, changed


DRIVE = json.load(open(os.path.join(ROOT, "tests", "recorded", "cmd_drive.json")))["machines"]["CF"]


def no_stale(count=None):
    """cmd_drive's first COPY C:X Y without Microsoft's stale "Write error" (COPY.md), as ours answers it: the
    screens' two rows joined, the FOPEN and the text gone; with count, also another number of files copied"""
    def rows(rs):
        out, i = [], 0
        while i < len(rs):
            if rs[i].endswith("Invalid drive specificationWr") and i + 1 < len(rs) and rs[i + 1].strip() == "ite error":
                out.append(rs[i][:-2])
                i += 2
                continue
            out.append(rs[i])
            i += 1
        return [r.replace("         0 files copied", f"         {count} files copied") for r in out] if count else out
    sub, a = rows_map(DRIVE, rows)
    sub, b = calls_map(sub, first_only("0F", None), {9})
    sub, c = stream_sub(sub, 9, "Write error{0D}{0A}", "")
    return sub, a and b and c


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
    yield "A9 Ctrl-C's ^C printed over the start of the row above (session_ctrl)", ctrl_c("over"), None, True, CTRL
    yield "D10 Ctrl-C's ^C missing (session_ctrl)", ctrl_c("gone"), None, False, CTRL
    yield "A10 Ctrl-C taking one TYPE row later (session_ctrl)", later_ctrl_c(), None, True, CTRL
    yield "A11 every snapshot step caught later, showing the next marker step's screen (cmd_copy)", snapshot_late(), None, True
    yield "D11 the prompt after Ctrl-C on drive B (session_ctrl)", ctrl_prompt_drive(), None, False, CTRL
    yield "A12 more dots before Ctrl-C took (PROGENV 7's output, cmd_progenv)", progenv_rows(
        lambda r: r + "....." if len(r.strip()) > 2 and set(r.strip()) == {"."} else r), None, True, PROGENV
    yield "D12 a program's answer after Ctrl-C changed (R=03 to R=04, cmd_progenv)", progenv_rows(
        lambda r: r.replace("R=03", "R=04")), None, False, PROGENV
    yield "A13 a scroll tear: a prompt row's start above it, once (cmd_progenv)", tear("A>PRO"), None, True, PROGENV
    yield "A14 a scroll tear: a prompt row twice, once (cmd_progenv)", tear("A>PROGENV B"), None, True, PROGENV
    yield "A22 a scroll tear: a row half-copied over the row that moved up, once (cmd_more, NMS 8255)", half_tear(), None, True, MOREM5
    yield "D13 a prompt row twice in every screen from there on (an extra prompt, cmd_progenv)", extra_prompt(), None, False, PROGENV
    yield "A15 a file's time stamp 2 s later (written later: cmd_copy)", disk_map(REF, lambda e: dict(e, time=e["time"] + 1) if e["name"] == "C2.TXT" else e), None, True
    yield "D14 a file's time stamp 10 s later", disk_map(REF, lambda e: dict(e, time=e["time"] + 5) if e["name"] == "C2.TXT" else e), None, False
    yield "A16 MSXDOS.SYS's size and date in a DIR listing changed (the file under test, cmd_dir)", dir_row("MSXDOS", "SYS"), None, True, DIRREC
    yield "D15 COMMAND.COM's row in a DIR listing renamed (cmd_dir)", dir_row("COMMAND", "COX"), None, False, DIRREC
    yield "A17 a STROUT done as 20 CONOUTs (console output is one run)", calls_map(REF, first_only("09", ["02*20"])), None, True
    yield "A18 CONST polled 3 times more (timing)", calls_map(REF, first_only("1A", ["0B*3", "1A"])), None, True
    yield "D16 a SETDTA left out before a search (another call sequence)", calls_map(REF, first_only("1A", None), {1}), None, False
    yield "D17 SELDSK with another drive (E = 00h, not FFh)", calls_map(REF, first_only("0E:FF", ["0E:00"]), {1}), None, False
    yield "D18 one more FOPEN in a command line", calls_map(REF, first_only("16", ["0F", "16"]), {1}), None, False
    yield "D19 one more empty row before the prompt (the stream)", stream_sub(REF, 1, "copied{0D}{0A}A>", "copied{0D}{0A}{0D}{0A}A>"), None, False
    yield "D20 the cursor not turned off before a command (no ESC x5)", stream_sub(REF, 1, "{1B}x5{0D}", ""), None, False
    yield "D21 a message ending in CR LF of its own (two line breaks)", stream_sub(REF, 9, "File not found{0D}{0A}", "File not found{0D}{0A}{0D}{0A}"), None, False
    yield "A19 COMMAND.COM's own row in DIR's stream (the file under test)", stream_sub(REF, 17, "COMMAND  COM    6528 02-10-16", "COMMAND  COM    6600"), None, True
    yield "A20 a file shown one line shorter before Ctrl-C took (timing, session_ctrl)", stream_sub(SCTRL, 9, "LINE 0004 OF THE LONG FILE{0D}{0A}", ""), None, True, SCTRL
    yield "A23 Ctrl-C's ^C between a line's CR and its LF (timing, session_ctrl)", stream_sub(SCTRL, 9, "FILE{0D}{0A}^C", "FILE{0D}^C"), None, True, SCTRL
    yield "D22 an extra line break in a line with Ctrl-C (no timing)", stream_sub(DIRREC, 12, "^C{0D}{0A}A>", "^C{0D}{0A}{0D}{0A}A>"), None, False, DIRREC
    yield "D23 DIR's time for a file whose stamps are the same on both disks (NMS 8250, cmd_copy)", stream_sub(COPYM2, 17, "10:00a", "10:02a"), None, False, COPYM2
    yield "A21 COPY's stale Write error not said, no FOPEN (cmd_drive: accepted, COPY.md)", no_stale(), None, True, DRIVE
    yield "D24 the same, and another count of files copied (cmd_drive)", no_stale(1), None, False, DRIVE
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
