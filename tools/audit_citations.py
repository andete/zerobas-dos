#!/usr/bin/env python3
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
"""make audit-citations: the clean-room audit's mechanical floor (docs/clean-room-audit.md), over every tracked text
file. Adapted from zerobas's tools/audit_citations.py: its three checks that hold in any tree, without its per-target
lists.

1. Forbidden sources: every mention of a disassembly, a byte-copy, reverse engineering or the Red Book must sit in a
   negation / attestation (the line or the two before it: "never", "not", "clean-room", ...).
2. Decoded listings: no run of 2 or more consecutive `<address> <mnemonic>` lines, the shape a decoded listing takes
   (check 1 is blind to it: a pasted listing carries no forbidden word).
3. Hex dumps: no row of two or more 8-digit hex groups, the shape a memory dump takes.

A hit that is legitimately ours goes in tools/citations-allow.txt (`check path digest reason`); every entry must
still match, or the run fails as stale. Each rule is pinned by a self-test on invented vectors (a real positive would
be the artifact itself).

Exit 0 clean; 1 the tree has a finding; 2 the instrument is broken (a self-test fails, too few files, a stale
allow entry): nothing was measured.
"""
import hashlib
import re
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
ALLOW = ROOT / "tools" / "citations-allow.txt"
EXTS = (".md", ".asm", ".inc", ".py", ".tcl", ".txt", ".sh", ".yml", ".json")
MIN_FILES = 200

FORBIDDEN = re.compile(r"disassembl|(?<![\w/-])byte[- ]?cop|reverse[- ]?engineer|red[- ]?book", re.I)
NEGATION = re.compile(r"\b(no|not|nothing|never|none|without|neither|nor|forbidden|instead|rather than|avoid|"
                      r"free of|clean[- ]?room)\b|n't|✗|✘", re.I)
MNEM = (r"ld|ldir|lddr|ldi|ldd|jp|jr|call|ret|reti|retn|push|pop|inc|dec|add|adc|sub|sbc|and|or|xor|cp|cpir|cpdr|"
        r"cpi|cpd|rst|ex|exx|out|in|bit|set|res|rlc|rrc|rla|rra|rlca|rrca|rl|rr|sla|sra|srl|neg|cpl|scf|ccf|daa|"
        r"djnz|im|rrd|rld|ini|ind|outi|otir|nop|halt|di|ei")
LISTING = re.compile(rf"^[\s>|*`;#/]*\$?[0-9A-Fa-f]{{4}}[:.]?\s+({MNEM})\b", re.I)
DUMP = re.compile(r"(?<![0-9A-Za-z])[0-9A-Fa-f]{8}(?:\s+[0-9A-Fa-f]{8})+(?![0-9A-Za-z])")


def forbidden(lines, i):
    m = FORBIDDEN.search(lines[i])
    if not m:
        return None
    return None if NEGATION.search(" ".join(lines[max(0, i - 2): i + 1])) else m.group(0)


def listing_runs(lines):
    runs, cur, first = [], [], 0
    for i, line in enumerate(lines + [""]):
        if LISTING.match(line):
            first = first if cur else i + 1
            cur.append(line)
        else:
            if len(cur) >= 2:
                runs.append((first, cur))
            cur = []
    return runs


def dumps(lines):
    return [(i + 1, m.group(0)) for i, line in enumerate(lines) for m in DUMP.finditer(line)
            if len({g.upper() for g in m.group(0).split()}) > 1]


def digest(text):
    return hashlib.sha256(text.encode()).hexdigest()[:12]


def selftest():
    """Invented vectors only; each is one line here, so this table is no listing run itself."""
    bad = []
    for line, want in [("derived from a disassembly of the ROM", True),
                       ("never from a disassembly", False),
                       ("not the Red Book", False),
                       ("we used reverse engineering", True)]:
        if bool(forbidden([line], 0)) != want:
            bad.append(f"check 1: {line!r}")
    if len(listing_runs(["  1234  ld a,(hl)", "  1235  inc hl"])) != 1:
        bad.append("check 2: a synthetic two-line run is missed")
    if listing_runs(["dir:    xor a", "        ld (dflags),a"]):
        bad.append("check 2: our own asm fires")
    if not dumps(["a1b2c3d4 e5f60718 293a4b5c"]) or dumps(["00000000 00000000"]):
        bad.append("check 3: the dump vector")
    return bad


def main():
    bad = selftest()
    if bad:
        print("audit-citations: SELF-TEST FAILS -- nothing measured:", *bad, sep="\n  ")
        return 2
    files = [f for f in subprocess.run(["git", "ls-files"], cwd=ROOT, capture_output=True, text=True,
                                       check=True).stdout.split() if f.endswith(EXTS)]
    if len(files) < MIN_FILES:
        print(f"audit-citations: only {len(files)} files to sweep (floor {MIN_FILES}) -- nothing measured")
        return 2
    allow = {}
    for line in ALLOW.read_text().splitlines() if ALLOW.exists() else []:
        if line.strip() and not line.startswith("#"):
            check, path, dg, *_ = line.split(None, 3)
            allow[(check, path, dg)] = False
    found = []
    for f in files:
        if f == "tools/audit_citations.py":
            continue                                 # its own vectors
        lines = (ROOT / f).read_text(errors="replace").splitlines()
        hits = [("forbidden", i + 1, t) for i in range(len(lines)) if (t := forbidden(lines, i))]
        hits += [("listing", n, "\n".join(r)) for n, r in listing_runs(lines)]
        hits += [("dump", n, t) for n, t in dumps(lines)]
        for check, n, text in hits:
            key = (check, f, digest(text))
            if key in allow:
                allow[key] = True
            else:
                found.append(f"{check:9} {f}:{n} {digest(text)}  {text.splitlines()[0][:90]!r}")
    stale = [" ".join(k) for k, used in allow.items() if not used]
    print(f"audit-citations: {len(files)} files swept, {len(allow) - len(stale)} allowed hit(s)")
    for line in found:
        print("  " + line)
    if stale:
        print("audit-citations: STALE allow entries -- nothing measured:", *stale, sep="\n  ")
        return 2
    return 1 if found else 0


if __name__ == "__main__":
    sys.exit(main())
