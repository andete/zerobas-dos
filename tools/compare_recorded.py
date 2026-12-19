#!/usr/bin/env python3
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
"""compare_recorded -- judge a subject's answer to a session script against the recorded reference answer, by the
exactness levels of docs/spec-plan.md, not by equal screens.

    effects       exact: the disk afterwards -- every file's name, size, attribute, date, time, and hash (MSXDOS.SYS and
                  COMMAND.COM excepted: they are the files under test); drive B's disk the same
    information   exact in content: per step, the items it put on the screen -- message classes with their arguments
                  (probes/lib/messages.py), DIR's files / order / sizes / dates / count / free bytes, file contents
                  shown, our programs' output, BASIC's screen, the current drive in the prompt
    presentation  free: wording (through the catalogue), layout, line splits, wrapping, DIR's time column, how much
                  scrollback a screen holds
    calls         exact in order (2026-12-15, Joost: "calls in references"): per command line -- the calls into $0005
                  from one BUFIN to the next -- the same functions in the same order, SELDSK's drive too; console
                  output (02h, 09h) counts as one run, however many calls; CONST polls (0Bh) are left out; DE not compared
                  (each side's own addresses); a command line with Ctrl-C / Ctrl-S / CTRL+STOP not judged (timing).
                  Only answers that record calls ("calls", session_probe.py) are judged
    stream        exact (2026-12-15, Joost: "the most honest test"): per command line, every character printed through
                  the BIOS's CHPUT -- text, line breaks, empty rows, ESC sequences. The only exceptions, each counted
                  and reported by its reason (stream_diffs): a file under test's row in a DIR listing and the free
                  bytes it frees; a line our files word their own way (src/wording.json); in a line with Ctrl-C /
                  Ctrl-S / CTRL+STOP, how much was printed before the key took (one place, printed text: cut_short)

COPY's stale "Write error" (COPY.md: Microsoft's first COPY after its load meeting a drive not there, acting on what
the load left at $0100) is accepted at every level as a known difference, counted by its reason (2026-12-17, Joost).

Snapshot steps (K: W: D: B:, which wait a set time) are judged together with the marker step (T: P: Q: S: U:)
that ends them: what a snapshot caught is timing. In a group that types Ctrl-C or Ctrl-S, how far a listing (DIR's
rows, a file's lines) got before the key took is timing too, there and in the group just before it (a U: step that
waits for the listing to start, then the key: session_ctrl); the rest of the group (BREAK, the prompt, DIR's count)
is not. A screen's last row caught while it was still being printed (the next screen continues it) is dropped, and that step
is judged together with the next: which side of the step boundary the message fell on is timing.
A group's items are what its last screen shows after the longest run of the previous group's last items, so a
different layout or scroll position cannot shift what a group is taken to have shown. The reference and the subject must come from the same machine.

    python3 tools/compare_recorded.py [--wording src/wording.json] REF.json SUBJECT.json [MACHINE ...]
                                                                              exit 1 on any difference
DIR's free bytes may differ by exactly the clusters the files under test take less (or more) on the subject's disk.
(the disk afterwards, drive B's, or the disk before boot when the answers record it: a script may delete them).
"""
import json
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, "probes", "lib"))
import messages as M  # noqa: E402

UNDER_TEST = {"MSXDOS.SYS", "COMMAND.COM"}
NO_ARGS = {"BANNER_COPYRIGHT"}                  # the banner's copyright line is each file's own (decision 7d): its
                                                # year is presentation, the line's presence is information
CLUSTER = 1024                                  # every recorded disk is 720 KB: 2 sectors of 512 bytes per cluster
YMD = {"CF"}                                      # date format 0 ($F30E); the others measured are format 1 (MDY)


def norm_date(s, machine):
    """a shown date as (y, m, d), whatever its separators and digit counts (presentation)"""
    p = [int(x) for x in re.findall(r"\d+", s)]
    if len(p) != 3:
        return s
    y, m, d = (p[0], p[1], p[2]) if machine in YMD else (p[2], p[0], p[1])
    if y < 100:
        y += 1900 if y >= 80 else 2000
    return (y, m, d)


def is_message(text, wording=None):
    c = M.classify(text, wording) if wording else M.classify(text)
    return bool(c) and c[0] == "message"


def items(rows, machine, wording=None):
    """a screen's rows as information items, in order; presentation dropped"""
    out = []
    i, n = 0, len(rows)
    while i < n:
        r = rows[i]
        c = M.classify(r, wording) if wording else M.classify(r)
        if c is None and i + 1 < n:                           # a wrapped message: this row and the next
            for joined in (M.clean(r) + M.clean(rows[i + 1]), M.clean(r) + " " + M.clean(rows[i + 1])):
                c2 = M.classify(joined, wording) if wording else M.classify(joined)
                if c2 and c2[0] == "message":
                    c = c2
                    i += 1
                    break
        i += 1
        if M.clean(r).startswith("^C") and len(M.clean(r)) > 2 and not (c and c[0] == "message"):
            out.append(("BREAK", ()))                          # ^C printed after a carriage return, over that row
            continue
        if c is None:
            if i == 1:                                         # the top row: its first half has scrolled off
                continue
            prev = M.clean(rows[i - 2])
            if M.clean(r) == prev:                             # a repeat of the row above (an overwritten screen)
                continue
            if any(is_message(j, wording) for j in (prev + M.clean(r), prev + " " + M.clean(r))):
                continue                                       # the tail of the row above's message
            out.append(("unclassified", M.clean(r)))
            continue
        kind, name, m = c
        if kind == "message":
            g = {k: v for k, v in (m.groupdict() if m else {}).items() if v is not None}
            if name == "DATE_CURRENT":
                g["date"] = norm_date(g.get("date", ""), machine)
            if name in ("DIR_COUNT", "DIR_FREE"):              # one line or two: presentation
                if "n" in g:
                    out.append(("DIR_COUNT", (("n", g["n"]),)))
                if "free" in g:
                    out.append(("DIR_FREE", (("free", g["free"]),)))
                continue
            if name in NO_ARGS:
                g = {}
            for k in ("key", "typed", "before"):              # echoes of keys: input, judged by what follows
                g.pop(k, None)
            out.append((name, tuple(sorted(g.items()))))
        elif name == "prompt-echo":
            out.append(("PROMPT", M.clean(r)[0]))             # the current drive is state; the echo is input
        elif name in ("dir-row", "dir-fragment"):
            f = M.clean(r).split()
            if len(f) >= 3 and f[2].isdigit():                # NAME EXT size [date [time]]: the time is presentation
                date = norm_date(f[3], machine) if len(f) >= 4 and "-" in f[3] else None
                out.append(("DIR_FILE", (f[0], f[1], f[2], date)))
            elif len(f) >= 2 and f[1].isdigit():              # NAME size (no extension)
                out.append(("DIR_FILE", (f[0], "", f[1], None)))
            else:
                out.append(("DIR_NAMES", tuple(f)))
        elif name == "dir-wide-row":
            f = M.clean(r).split()
            for k in range(0, len(f), 2):                     # DIR /W: names per row are layout
                out.append(("DIR_NAME", tuple(f[k:k + 2])))
        elif name in ("own-file-content", "own-program-output", "basic-screen"):
            out.append((name, M.clean(r)))
        # blank, typed-text, overwritten, wrap-tail: presentation or input
    return out


def mid_print(screen, nxt):
    """the screen's last row was still being printed: the next screen has a longer row that starts with it (timing:
    presentation)"""
    rows = [M.clean(r) for r in screen if M.clean(r)]
    if not rows or nxt is None:
        return None
    t = rows[-1]
    return t if any(M.clean(r).startswith(t) and len(M.clean(r)) > len(t) for r in nxt) else None


LISTING = {"DIR_FILE", "DIR_NAME", "DIR_NAMES", "own-file-content"}    # rows of a listing or of a file shown


def listing(x):
    """a row of a listing, of a file shown, or of a program's stream of one repeated character (cmd_progenv's dots)"""
    return x[0] in LISTING or (x[0] == "own-program-output" and len(set(x[1])) == 1)
SYNC = set("TPQSUE")                       # steps that wait for a marker; K: W: D: B: are snapshots at a moment
CTRL = ("\\x03", "\\x13", "\x03", "\x13")  # Ctrl-C / Ctrl-S typed (as the script writes them, or raw)


def ctrl_key(step):
    return step.startswith("K:") and any(c in step for c in CTRL)


def new_items(before, cur):
    """what cur shows that before did not: everything after the longest run of before's last items found in cur (its
    first place); all of cur when none is -- the screen has scrolled past everything before showed"""
    for j in range(min(len(before), len(cur)), 0, -1):
        tail = before[-j:]
        for p in range(len(cur) - j + 1):
            if cur[p:p + j] == tail:
                return cur[p + j:]
    return cur


def untorn(screen, nxt):
    """a screen without its scroll tears: a row caught half-moved shows the start of the row below it (cmd_progenv on
    the CF-3300: "A>P" over "A>PROGENV 9", or the whole row twice), or the row below up to some column and the row
    above from there on -- the row the scroll is copying over the one that was there, which has already moved up
    (cmd_more on the NMS 8255: "A>TYPE NUL und" between "File not found" and "A>TYPE NUL"); the next screen no
    longer shows it above that row (timing: presentation)"""
    if nxt is None:
        return screen
    rows, later = [M.clean(r) for r in screen], [M.clean(r) for r in nxt]
    def half(k):
        if k == 0:
            return False
        a, b, o = screen[k].rstrip(), screen[k + 1].rstrip(), screen[k - 1].rstrip()
        w = max(len(a), len(b), len(o))
        a, b, o = a.ljust(w), b.ljust(w), o.ljust(w)
        return a not in (b, o) and any(a[:c] == b[:c] and a[c:] == o[c:] for c in range(1, w))
    def torn(k):
        a, b = rows[k], rows[k + 1]
        below = [j for j in range(1, len(later)) if later[j] == b]   # b in the next screen, with a row above it
        return a and (b.startswith(a) or half(k)) and below and all(later[j - 1] != a for j in below)
    return [r for k, r in enumerate(screen) if not (k + 1 < len(rows) and torn(k))]


def groups(steps, machine, wording=None):
    """the steps judged together: snapshot steps with the marker step that ends them, by that step's screen against
    the screen before the group; per group (its last step's index and text, its items, whether its screen was caught
    mid-print, whether it types Ctrl-C / Ctrl-S)"""
    out, before, ctrl = [], [], False
    for i, st in enumerate(steps):
        ctrl = ctrl or ctrl_key(st["step"])
        if st["step"].partition(":")[0] not in SYNC and i < len(steps) - 1:
            continue
        cur = items(untorn(st["screen"], steps[i + 1]["screen"] if i + 1 < len(steps) else None), machine, wording)
        cut = mid_print(st["screen"], steps[i + 1]["screen"] if i + 1 < len(steps) else None)
        if cut is not None and cur and (cur[-1] == ("unclassified", cut) or listing(cur[-1])):
            cur = cur[:-1]
        out.append((i, st["step"], new_items(before, cur), cut is not None, ctrl))
        before, ctrl = cur, False
    return out


def disk_view(entries):
    return {e["name"]: (e["size"], e["attr"], e["date"], e["time"], e["sha256"]) for e in entries
            if e["name"] not in UNDER_TEST}


def under_test_delta(ref, sub, key):
    """the bytes more free on the subject's disk because its files under test take fewer clusters (or less)"""
    def used(ans):
        return sum(-(-e["size"] // CLUSTER) * CLUSTER for e in ans.get(key, []) if e["name"] in UNDER_TEST)
    return used(ref) - used(sub)


def same_item(x, y, deltas):
    """equal, or DIR's free bytes off by exactly what the files under test free on one of the disks"""
    if x == y:
        return True
    if x[0] == y[0] == "DIR_FREE":
        return int(y[1][0][1]) - int(x[1][0][1]) in deltas
    if x[0] == y[0] == "DIR_FILE" and x[1][:2] == y[1][:2] and ".".join(x[1][:2]) in UNDER_TEST:
        return True                                 # a file under test in a listing: its size and date are its own
    return False


STAMP_SLACK = 4     # seconds: a file stamped with the clock as it was written, ours reaching that step sooner or later
                    # (cmd_copy on the NMS 8250 / 8255: 1.2-1.5 s sooner, the stamp one 2-s unit early; m1_copytime.sh)


def secs(t):
    """a directory entry's time field in seconds of the day"""
    return (t >> 11) * 3600 + ((t >> 5) & 63) * 60 + (t & 31) * 2


def same_file(x, y):
    """the same directory entry, or one whose time stamp alone is off by at most STAMP_SLACK seconds (timing)"""
    if x is None or y is None:
        return x == y
    return x[:3] == y[:3] and x[4:] == y[4:] and abs(secs(x[3]) - secs(y[3])) <= STAMP_SLACK


CALL_OUT = {"02", "09"}       # console output: one STROUT or several CONOUTs is presentation (the screens judge it)
CALL_POLL = {"0B"}            # CONST polls: whether and how many is timing -- left out


def call_segments(ans):
    """the answer's calls ("calls", per step) cut at each BUFIN (0Ah): per command line the steps its calls fall in
    (named by the last: a step that only types keys records none) and
    its calls, console output runs as 'out' (their counts not kept), CONST polls left out, other repeats kept"""
    segs, cur, first = [], [], 0
    for i, toks in enumerate(ans.get("calls", [])):
        for t in toks:
            name, _, n = t.partition("*")
            for _ in range(int(n or 1)):
                if name == "0A":
                    segs.append((first, i, cur))
                    cur, first = [], i
                    continue
                if name in CALL_POLL:
                    continue
                k = "out" if name in CALL_OUT else name
                if k == "out" and cur and cur[-1] == k:
                    continue
                cur.append(k)
    segs.append((first, len(ans.get("calls", [])) - 1, cur))
    return segs


def no_dirio(c):
    """the calls without DIRIO (06h), console output runs joined again"""
    out = []
    for k in c:
        if k != "06" and not (k == "out" and out and out[-1] == "out"):
            out.append(k)
    return out


def calls_diffs(ref, sub, accepted=None):
    """the calls into $0005, command line by command line: the same functions in the same order (DE not compared:
    addresses are each program's own; SELDSK's drive is). A command line during which Ctrl-C / Ctrl-S was typed or
    CTRL+STOP pressed is not judged: how far it got is timing. Answers recorded before calls were: nothing to judge"""
    if "calls" not in ref or "calls" not in sub:
        return []
    rs, ss = call_segments(ref), call_segments(sub)
    steps = ref["steps"]
    if len(rs) != len(ss):
        return [("calls", "command lines", f"{len(ss)} BUFIN calls against {len(rs)}")]
    out = []
    texts = [x[2] for x in stream_segments(ref)] if "stream" in ref else []
    for n, ((a, b, rc), (_, _, sc)) in enumerate(zip(rs, ss)):
        if any(ctrl_key(steps[j]["step"]) or steps[j]["step"] == "X:stop" for j in range(a, min(b, len(steps) - 1) + 1)):
            continue
        if rc != sc and "0F" in rc and n < len(texts) and STALE_TEXT in texts[n]:
            k = rc.index("0F")                      # COPY's stale Write error: its FOPEN, between two console runs
            rc2 = rc[:k] + rc[k + 1:]
            if k > 0 and k < len(rc2) and rc2[k - 1] == rc2[k] == "out":
                del rc2[k]
            if rc2 == sc:
                if accepted is not None:
                    accepted.append(STALE)
                continue
        if rc != sc and n < len(texts) and UNDER_TEST_ROW.search(texts[n]) and no_dirio(rc) == no_dirio(sc):
            if accepted is not None:                # DIR's ESC A (06h twice) after a row that wrapped: where it
                accepted.append("a file under test in a listing")   # falls hangs on the files under test's rows
            continue
        if rc != sc:
            k = next((j for j in range(min(len(rc), len(sc))) if rc[j] != sc[j]), min(len(rc), len(sc)))
            out.append(("calls", f"step {min(b, len(steps) - 1)} {steps[min(b, len(steps) - 1)]['step']!r}",
                        f"after {' '.join(rc[max(0, k - 4):k]) or '(start)'}: reference {' '.join(rc[k:k + 6]) or '(end)'}"
                        f" / subject {' '.join(sc[k:k + 6]) or '(end)'}"))
    return out


CRLF = "{0D}{0A}"
STALE = "COPY's stale Write error (Microsoft's leftover memory: COPY.md)"
STALE_TEXT = "Invalid drive specificationWrite error" + CRLF   # the reference's; ours never says it (2026-12-17, Joost:
                                                            # accepted as a known difference)


def stream_segments(ans):
    """the answer's console stream ("stream", per step) cut at each BUFIN call: per command line (first step, last
    step, its text)"""
    segs, cur, first = [], [], 0
    for i, t in enumerate(ans.get("stream", [])):
        parts = t.split("{BUFIN}")
        cur.append(parts[0])
        for p in parts[1:]:
            segs.append((first, i, "".join(cur)))
            cur, first = [p], i
    segs.append((first, len(ans.get("stream", [])) - 1, "".join(cur)))
    return segs


def show(t, n=60):
    return repr(t[:n] + ("..." if len(t) > n else ""))


UNDER_TEST_ROW = re.compile(r"(?:MSXDOS   SYS|COMMAND  COM) +\d+(?: \d\d-\d\d-\d\d(?: +\d+:\d\d[ap])?)?"
                            r"(?:{1B}A)?(?:{0D}{0A})?")   # (1.11: ESC A after a row that wrapped by itself)
FREE = re.compile(r"(\d+)( bytes free)")


def own_file_rows(rt, st):
    """a file under test in a DIR listing: its row (size, date, time, and so where the row ends) is each side's own"""
    return UNDER_TEST_ROW.sub("<file under test>", rt), UNDER_TEST_ROW.sub("<file under test>", st)


def free_bytes(rt, st, deltas):
    """DIR's free bytes off by exactly what the files under test take less (or more): the reference's number"""
    rn = [m.group(1) for m in FREE.finditer(rt)]
    k = iter(range(len(rn)))
    def fix(m):
        i = next(k, None)
        if i is not None and int(m.group(1)) - int(rn[i]) in deltas:
            return rn[i] + m.group(2)
        return m.group(0)
    return rt, FREE.sub(fix, st)


DIR_TIMED = re.compile(r"(?<![A-Z0-9])([A-Z0-9$&#@!%'()`~_^-]{1,8}) +([A-Z0-9$&#@!%'()`~_^-]{0,3}) +\d+ +[\d-]+ +(\d+:\d\d[ap])")


def stamp_slack(rt, st, ref, sub):
    """a file whose time stamp both disks afterwards hold within STAMP_SLACK (same_file: written a moment sooner or
    later): its time in a DIR row is the reference's"""
    rtimes = {(m.group(1), m.group(2)): m.group(3) for m in DIR_TIMED.finditer(rt)}
    rd, sd = disk_view(ref.get("disk", [])), disk_view(sub.get("disk", []))
    def fix(m):
        key = (m.group(1), m.group(2))
        name = m.group(1) + ("." + m.group(2) if m.group(2) else "")
        t = rtimes.get(key)
        if t is None or t == m.group(3) or name not in rd or not same_file(rd[name], sd.get(name)) or \
                rd[name][3] == sd[name][3]:
            return m.group(0)
        return m.group(0)[:m.start(3) - m.start(0)] + t
    return rt, DIR_TIMED.sub(fix, st)


def own_wording(rt, st, wording):
    """a line our files word their own way (src/wording.json): the same message class and arguments"""
    if not wording:
        return rt, st
    rl, sl = rt.split(CRLF), st.split(CRLF)
    if len(rl) != len(sl):
        return rt, st
    for j, (x, y) in enumerate(zip(rl, sl)):
        if x == y:
            continue
        cy = M.classify(y, wording)
        cx = M.classify(x)
        if cy and cx and cy[0] == cx[0] == "message" and cy[1] in wording and cx[1] == cy[1] and \
                (cy[1] in NO_ARGS or cx[2].groupdict() == cy[2].groupdict()):
            sl[j] = x
    return rt, CRLF.join(sl)


def cut_short(rt, st):
    """a line with Ctrl-C / Ctrl-S / CTRL+STOP: the two differ in one place only, and there in printed text (how far a
    listing got before the key took) -- not in line breaks alone, which are no timing, but for a ^C printed between a
    line's CR and its LF (where in the line the break took: both ways round in session_ctrl, command_slim_20261218.out)"""
    rt, st = TOKEN.findall(rt), TOKEN.findall(st)     # whole characters: {0D} is one, never split
    p = 0
    while p < min(len(rt), len(st)) and rt[p] == st[p]:
        p += 1
    q = 0
    while q < min(len(rt), len(st)) - p and rt[-1 - q] == st[-1 - q]:
        q += 1
    mid = rt[p:len(rt) - q] + st[p:len(st) - q]
    longer = rt[p:] if len(rt) > len(st) else st[p:]
    if mid == ["{0A}"] and longer[:2] == ["{0A}", "^"]:
        return True                     # the break took between a line's CR and its LF: timing too
    return any(t not in ("{0D}", "{0A}") for t in mid)


TOKEN = re.compile(r"\{[0-9A-F]{2}\}|\{[A-Z]+\}|.", re.S)


def stream_diffs(ref, sub, machine, wording=None, accepted=None):
    """the console stream, command line by command line (BUFIN to BUFIN), exact: every character, control characters
    and line breaks included. Exceptions, each counted into `accepted` by its reason: in a command line during which
    Ctrl-C / Ctrl-S / CTRL+STOP was typed, how much was printed before the key took (cut_short: timing); a line our
    files word their own way (src/wording.json, the same class and arguments); a file under test in a DIR listing,
    and the free bytes it frees; DIR's time for a file whose stamp the disks afterwards hold within STAMP_SLACK. Answers recorded before the
    stream was: nothing to judge"""
    if "stream" not in ref or "stream" not in sub:
        return []
    accepted = [] if accepted is None else accepted
    deltas = {under_test_delta(ref, sub, k) for k in ("disk", "diskb", "disk0")}
    rs, ss = stream_segments(ref), stream_segments(sub)
    steps = ref["steps"]
    if len(rs) != len(ss):
        return [("stream", "command lines", f"{len(ss)} BUFIN calls against {len(rs)}")]
    out = []
    for (a, b, rt), (_, _, st) in zip(rs, ss):
        b = min(b, len(steps) - 1)
        if rt == st:
            continue
        why = []
        if STALE_TEXT in rt and STALE_TEXT not in st:
            rt = rt.replace(STALE_TEXT, "Invalid drive specification")
            why.append(STALE)
        for reason, fn in (("a file under test in a listing", own_file_rows),
                           ("free bytes: the files under test", lambda x, y: free_bytes(x, y, deltas)),
                           ("own wording", lambda x, y: own_wording(x, y, wording)),
                           ("a time stamp within STAMP_SLACK (the disk's rule): DIR's time column",
                            lambda x, y: stamp_slack(x, y, ref, sub))):
            nr, ns = fn(rt, st)
            if (nr, ns) != (rt, st):
                why.append(reason)
            rt, st = nr, ns
        if rt == st:
            accepted.extend(why)
            continue
        if any(ctrl_key(steps[j]["step"]) or steps[j]["step"] == "X:stop" for j in range(a, b + 1)) and \
                cut_short(rt, st):
            accepted.extend(why + ["timing: how much printed before Ctrl-C / Ctrl-S / CTRL+STOP took"])
            continue
        k = next(j for j in range(len(rt) + 1) if j >= len(st) or j >= len(rt) or rt[j] != st[j])
        line = rt[:k].count(CRLF)
        c0 = max(rt.rfind(CRLF, 0, k) + len(CRLF) if CRLF in rt[:k] else 0, k - 30)
        out.append(("stream", f"step {b} {steps[b]['step']!r}",
                    f"line {line}: reference {show(rt[c0:])} / subject {show(st[c0:])}"))
    return out


def copy_count(xs, stale):
    """COPY's "Invalid drive specification" with its count on the same row or the next: one form (presentation);
    with stale, the reference's stale "Write error" dropped too. Returns the items and how many were dropped"""
    out, n = [], 0
    for x in xs:
        if x[0] == "INVALID_DRIVE" and x[1]:
            g = dict(x[1])
            if "werr" in g and stale:
                n += 1
                del g["werr"]
            out.append(("INVALID_DRIVE", tuple(sorted((k, v) for k, v in g.items() if k != "n"))))
            if "n" in g:
                out.append(("FILES_COPIED", (("n", g["n"]),)))
            continue
        out.append(x)
    return out, n


def compare(ref, sub, machine, wording=None, accepted=None):
    """the differences between a reference answer and a subject's, as (level, where, what); the exceptions the
    stream accepted, by reason, into `accepted`"""
    diffs = []
    deltas = {under_test_delta(ref, sub, k) for k in ("disk", "diskb", "disk0")}   # disk0: before boot
    if len(ref["steps"]) != len(sub["steps"]):
        diffs.append(("information", "steps", f"{len(sub['steps'])} steps against {len(ref['steps'])}"))
    rs, ss = groups(ref["steps"], machine), groups(sub["steps"], machine, wording)
    def same(a, b):
        return len(a) == len(b) and all(same_item(x, y, deltas) for x, y in zip(a, b))
    skip = False
    for g, ((i, st, a, ca, ctl), (_, _, b, cb, _)) in enumerate(zip(rs, ss)):
        if skip:
            skip = False
            continue
        if ctl or (g + 1 < len(rs) and rs[g + 1][4]):   # how far a listing got before Ctrl-C / Ctrl-S took: timing,
                                                        # in that group and in the one before it (a U: picture)
            a = [x for x in a if not listing(x)]
            b = [x for x in b if not listing(x)]
        b, _ = copy_count(b, False)
        a, stale = copy_count(a, not any(x[0] == "INVALID_DRIVE" and "werr" in dict(x[1]) for x in b))
        if stale and accepted is not None and same(a, b):
            accepted.extend([STALE] * stale)
        if not same(a, b) and (ca or cb) and g + 1 < min(len(rs), len(ss)) and same(a + copy_count(rs[g + 1][2], True)[0], b + copy_count(ss[g + 1][2], False)[0]):
            skip = True                     # a screen caught mid-print: this group and the next judged together
            continue
        if not same(a, b):
            k = next((j for j in range(min(len(a), len(b))) if not same_item(a[j], b[j], deltas)), min(len(a), len(b)))
            diffs.append(("information", f"step {i} {st!r}",
                          f"reference {a[k] if k < len(a) else '(nothing)'} / subject {b[k] if k < len(b) else '(nothing)'}"))
    for label, key in (("drive A's disk", "disk"), ("drive B's disk (one drive: the second diskette)", "diskb")):
        if key not in ref and key not in sub:
            continue
        ra, sa = disk_view(ref.get(key, [])), disk_view(sub.get(key, []))
        for name in sorted(set(ra) | set(sa)):
            if not same_file(ra.get(name), sa.get(name)):
                diffs.append(("effect", label, f"{name}: reference {ra.get(name)} / subject {sa.get(name)}"))
    return diffs + calls_diffs(ref, sub, accepted) + stream_diffs(ref, sub, machine, wording, accepted)


def main():
    args = sys.argv[1:]
    wording = None
    if "--wording" in args:                         # the subject's own wording, {class: pattern} (src/wording.json)
        i = args.index("--wording")
        wording = {k: v for k, v in json.load(open(args[i + 1])).items() if not k.startswith("_")}
        del args[i:i + 2]
    if len(args) < 2:
        raise SystemExit(__doc__)
    ref, sub = json.load(open(args[0])), json.load(open(args[1]))
    if ref["script"] != sub["script"]:
        raise SystemExit("the two answers come from different scripts")
    keys = args[2:] or sorted(set(ref["machines"]) & set(sub["machines"]))
    bad = 0
    for k in keys:
        acc = []
        d = compare(ref["machines"][k], sub["machines"][k], k, wording, acc)
        print(f"{k}: " + ("AGREE" if not d else f"{len(d)} difference(s)")
              + "".join(f"; accepted {acc.count(r)} x {r}" for r in sorted(set(acc))))
        for level, where, what in d[:20]:
            print(f"   {level:11s} {where}: {what}")
        bad += bool(d)
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
