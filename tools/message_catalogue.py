#!/usr/bin/env python3
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
"""message_catalogue -- check the message catalogue (probes/lib/messages.py) against every recorded reference answer
(tests/recorded/*.json), and write its page.

Every row of every recorded screen must be a message class or a named non-message kind; a row that is neither is
printed and the check fails -- so a message the references show cannot be missing from the catalogue. A message the
CF-3300 wraps at its 29-column width is matched on the row joined with the next one.

    python3 tools/message_catalogue.py            # the check (make check), a summary per class
    python3 tools/message_catalogue.py --page     # also writes docs/command/messages.md (its user part: tools/messages_user.txt)
"""
import glob
import json
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, "probes", "lib"))
import messages as M  # noqa: E402

MACHINES = {"CF": "CF-3300", "HB": "VG-8020 + HBD-F1", "M2": "NMS 8250", "M5": "NMS 8255"}


SNAP = ("K:", "W:", "D:", "B:", "X:")   # steps that take their picture at a moment, not at a marker


def midprint(t, st, nxt):
    """a snapshot step (K: W: D: B: X:) caught a row while it was printed: the row is the start of a row on the next
    step's screen, the cell under the cursor (shown as '.') standing for any one character (wait_audit_20261218.out)"""
    if not t or st["step"][:2] not in SNAP or not nxt:
        return False
    pat = "^" + "".join("." if ch == "." else re.escape(ch) for ch in t)
    return any(re.match(pat, M.clean(r)) and (len(M.clean(r)) > len(t) or "." in t) for r in nxt[0]["screen"])


def scrolltear(rows, i):
    """a row caught half-moved by a scroll: the row below up to some column, the row above from there on (as
    compare_recorded.untorn's half(); session_ctrl on C-BIOS 0.35: "Current version 1.11" between "COMMAND version
    1.11" and "Current date is ...")"""
    if not 0 < i < len(rows) - 1:
        return False
    a, b, o = rows[i].rstrip(), rows[i + 1].rstrip(), rows[i - 1].rstrip()
    w = max(len(a), len(b), len(o))
    a, b, o = a.ljust(w), b.ljust(w), o.ljust(w)
    return a.strip() and a not in (b, o) and any(a[:c] == b[:c] and a[c:] == o[c:] for c in range(1, w))


def scan(rec_dir=None):
    seen = {}              # class -> {"rows": {machine: set(wording)}, "scripts": set()}
    other = {}             # kind -> count
    bad = {}               # unclassified row -> set((script, machine))
    tails, top = set(), {}  # wrap tails confirmed (a row joined with them made a message), rows still unclassified
    for f in sorted(glob.glob(os.path.join(rec_dir or os.path.join(ROOT, "tests", "recorded"), "*.json"))):
        script = os.path.basename(f)[:-5]
        d = json.load(open(f))
        for key, m in d["machines"].items():
            for si, st in enumerate(m["steps"]):
                rows = st["screen"]
                skip = False
                for i, r in enumerate(rows):
                    if skip:
                        skip = False
                        continue
                    c = M.classify(r)
                    if c is None and i + 1 < len(rows):          # a wrapped message: this row and the next
                        for joined in (M.clean(r) + M.clean(rows[i + 1]), M.clean(r) + " " + M.clean(rows[i + 1])):
                            c2 = M.classify(joined)
                            if c2 and c2[0] == "message":
                                c, skip = c2, True
                                tails.add(M.clean(rows[i + 1]))      # the next row is that message's tail
                                break
                    if c is None and i > 0:                     # the second half of a wrapped message
                        for joined in (M.clean(rows[i - 1]) + M.clean(r), M.clean(rows[i - 1]) + " " + M.clean(r)):
                            c2 = M.classify(joined)
                            if c2 and c2[0] == "message":
                                c = ("other", "wrap-tail", None)
                                break
                    if c is not None and c[1] == "wrap-tail":
                        tails.add(M.clean(r))
                    if c is None and midprint(M.clean(r), st, m["steps"][si + 1:si + 2]):
                        c = ("other", "mid-print", None)
                    if c is None and scrolltear(rows, i):
                        c = ("other", "scroll-tear", None)
                    if c is None:                               # decided after the scan: a confirmed tail, or not
                        top.setdefault(M.clean(r), set()).add((script, key))
                        continue
                    elif c[0] == "message":
                        e = seen.setdefault(c[1], {"rows": {}, "scripts": set()})
                        e["rows"].setdefault(key, set()).add(re.sub(r"\d", "#", M.clean(r) if not skip else c[2].group(0)))
                        e["scripts"].add(script)
                    else:
                        other[c[1]] = other.get(c[1], 0) + 1
    for t, src in top.items():   # passes only as a confirmed tail: a top row whose first half scrolled off, a repeat
        if t in tails:
            other["wrap-tail"] = other.get("wrap-tail", 0) + 1
        else:
            bad.setdefault(t, set()).update(src)
    return seen, other, bad


def page(seen):
    user = open(os.path.join(ROOT, "tools", "messages_user.txt")).read().split("-->", 1)[1].strip()
    out = ["<!--", "Copyright (c) 2026 Joost Yervante Damad", "SPDX-License-Identifier: BSD-2-Clause", "-->", "",
           user, "", "## For implementers", "",
           "Every message MSX-DOS 1.03 prints at the command line: when it appears, and which keys it then takes. The "
           "wording column is what Microsoft's files print (digits as `#`). zerobas-dos prints the same words, except "
           "the copyright line under MSXDOS.SYS's banner, which is its own ([src/wording.json](../../src/wording.json)). "
           "The tests check the situation, the moment and the keys exactly; the words are checked only as far as the "
           "comparator's accepted own wording allows, so a message of our own would still pass.", "",
           "### Every message", "",
           "| message | printed by | when | keys it takes | Microsoft's wording | seen in |",
           "| --- | --- | --- | --- | --- | --- |"]
    for n, o, p, k, w in M.CLASSES:
        e = seen.get(n)
        if e:
            words = sorted({x for v in e["rows"].values() for x in v})
            wording = "<br>".join(f"`{x}`" for x in words[:4]) + (" ..." if len(words) > 4 else "")
            mach = ", ".join(MACHINES[m] for m in MACHINES if m in e["rows"])
            where = ", ".join(sorted(e["scripts"])[:4]) + (" ..." if len(e["scripts"]) > 4 else "") + f" ({mach})"
        else:
            wording, where = "-", M.NOT_RECORDED.get(n, "not seen")
        o, w = (re.sub(r"\$[0-9A-F]{4}\b", r"`\g<0>`", x) for x in (o, w))      # an address is code, not a formula
        out.append(f"| {n} | {o} | {w} | {k or '-'} | {wording} | {where} |")
    out += ["", "### Not messages", "",
            "Rows the checker accepts as not messages: the prompt with what was typed after it, DIR's rows, our own "
            "files' contents, our own programs' output, BASIC's screen (after the BASIC command), and typed text that "
            "stands alone (template-editing echoes, MODE 1's one-column text). See NON_MESSAGES in "
            "[messages.py](../../probes/lib/messages.py).", "",
            "### Open", "",
            "- Messages no recorded session reaches yet (a full disk, a FAT error, a missing batch disk at the prompt "
            "beyond BATCH_DISK) `[A]`.", "",
            "Generated by [message_catalogue.py](../../tools/message_catalogue.py) from the classes in "
            "[messages.py](../../probes/lib/messages.py) and every recorded answer of Microsoft's MSXDOS.SYS 1.03 / "
            "COMMAND.COM 1.11 in [tests/recorded/](../../tests/recorded/) (the CF-3300, the VG-8020 + HBD-F1, the NMS "
            "8250 and the NMS 8255); `make check` fails when a recorded screen shows a row that is neither a message here "
            "nor a named non-message.", ""]
    open(os.path.join(ROOT, "docs", "command", "messages.md"), "w").write("\n".join(out))


def control():
    """the check must fail on a recording with one invented message row in it"""
    import shutil
    import probe_tmp
    d = probe_tmp.tmp("msgcat_control")
    os.makedirs(d, exist_ok=True)
    src = os.path.join(ROOT, "tests", "recorded", "cmd_type.json")
    rec = json.load(open(src))
    rec["machines"]["CF"]["steps"][0]["screen"].append("  Bad FAT")
    json.dump(rec, open(os.path.join(d, "cmd_type.json"), "w"))
    _, _, bad = scan(d)
    shutil.rmtree(d)
    return "Bad FAT" in bad


def main():
    if not control():
        print("FAIL  control: an invented message row was not caught -- the check cannot fail")
        return 1
    print("PASS  control: an invented message row (\"Bad FAT\") is caught")
    seen, other, bad = scan()
    print(f"message classes seen: {len(seen)} of {len(M.CLASSES)}; non-message rows: "
          + ", ".join(f"{k} {n}" for k, n in sorted(other.items())))
    for n, *_ in M.CLASSES:
        if n not in seen:
            print(f"   not seen: {n}")
    if "--page" in sys.argv:
        page(seen)
        print("wrote docs/command/messages.md")
    cb = os.path.join(ROOT, "tests", "recorded_cb")     # M3: the answers on C-BIOS 0.35's disk machine, the same rule
    if os.path.isdir(cb):
        for r, src in scan(cb)[2].items():
            bad.setdefault(r, set()).update(src)
    if bad:
        print(f"FAIL  {len(bad)} unclassified row(s):")
        for r, src in sorted(bad.items())[:60]:
            print(f"   {r[:70]!r}  ({sorted(src)[0][0]} {sorted(src)[0][1]}, {len(src)} place(s))")
        return 1
    print("PASS  every recorded screen row is a message class or a named non-message")
    return 0


if __name__ == "__main__":
    sys.exit(main())
