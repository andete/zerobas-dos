#!/usr/bin/env python3
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
"""help_files -- the help files for HELP of MSX-DOS 2, from src/help/*.HLP (the rules: src/help/README.md).

    python3 tools/help_files.py      # (make help-check) exit 1 if a file breaks a rule or a command has none

load() gives make_release.py and the probes the files as they go on the disk: CR LF, and one for each name of a command.
"""
import glob
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, "src", "help")
WIDTH = 38
LINES = 21       # one more and HELP waits for a key on a screen of 24 rows (dos2help_probe.py)
SAME = {"ERA": "DEL", "ERASE": "DEL", "RENAME": "REN", "CHDIR": "CD", "MKDIR": "MD", "RMDIR": "RD"}     # other names of a command


def texts():
    return {os.path.basename(p)[:-4]: open(p, encoding="ascii").read() for p in sorted(glob.glob(os.path.join(SRC, "*.HLP")))}


def load():
    t = texts()
    t.update({a: t[b] for a, b in SAME.items()})
    return {n + ".HLP": t[n].replace("\n", "\r\n").encode("ascii") for n in sorted(t)}


def table():
    """the commands in COMMAND2.COM's own table: name -> its routine"""
    src = open(os.path.join(ROOT, "src", "command2", "cmdmisc.asm"), encoding="utf-8").read()
    return dict(re.findall(r'^(?:cmdtab:)?\s+cmd \d+,"(\w+)",(\w+)', src, flags=re.M))


def check(programs):
    bad, t, cmds = [], texts(), table()
    names = set(t) | set(SAME)
    for n, s in t.items():
        lines = s.split("\n")
        if not lines[0].startswith(n + " - "):
            bad.append(f"{n}: the first line is not `{n} - ...`")
        if not s.endswith("\n") or s.endswith("\n\n"):
            bad.append(f"{n}: does not end with one line end")
        if len(lines) - 1 > LINES:
            bad.append(f"{n}: {len(lines) - 1} lines, at most {LINES}")
        bad += [f"{n}:{i}: {len(l)} characters, at most {WIDTH}" for i, l in enumerate(lines, 1) if len(l) > WIDTH]
        bad += [f"{n}:{i}: a character that is not plain text, or a blank at the end" for i, l in enumerate(lines, 1)
                if re.search(r"[^ -~]| $", l)]
        bad += [f"{n}: HELP {r} has no file" for r in re.findall(r"\bHELP ([A-Z][A-Z0-9]+)\b", s) if r not in names]
    bad += [f"no help file for {c}" for c in sorted(set(cmds) | {p[:-4] for p in programs}) if c not in names]
    bad += [f"{a} is not another name of {b} in COMMAND2.COM" for a, b in SAME.items() if cmds.get(a) != cmds.get(b) or a not in cmds]
    if len(cmds) < 39:
        bad.append(f"only {len(cmds)} commands found in cmdmisc.asm")
    return bad


def main():
    from make_release import FILES2
    bad = check([f for f in FILES2 if f.endswith(".COM")])
    print("\n".join("  " + b for b in bad))
    print(f"{'FAIL' if bad else 'PASS'}  help files: {len(texts())} texts, {len(load())} files, {len(bad)} problem(s)")
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
