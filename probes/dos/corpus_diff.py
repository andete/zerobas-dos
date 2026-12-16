#!/usr/bin/env python3
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
"""corpus_diff -- M4, the corpus differential test (spec-plan.md, rulings 2026-12-03): the hand-picked corpus programs
of D-P0CORPUS run under Microsoft's MSXDOS.SYS / COMMAND.COM and under both of ours, the two answers judged against
each other by tools/compare_recorded.py (Microsoft's as the reference).

The programs are the ones scratchpad/corpus_pick_20261203.out names by id (sha256 of the program's bytes, first 10
hex digits): each is found again by hashing the .COM files on the corpus's images (CORPUS_DIR, never written into the
repository), and put on the session's disk copy with session_probe's --corpus (not ours: no step may show it).
Every session: the program's name typed (Q:), 4 s, a bare Enter, a still screen, then the A> prompt waited for.

Printed: per program its id, and per machine the comparator's verdict reduced to the kind of each difference and its
step number, and what each of Microsoft's steps showed as the comparator's item kinds with counts -- no screen text, no file name, no byte (zerobas's corpus rules: outcomes only). Logs and answers stay
in the temporary folder and are not read here beyond the comparator's verdict.

    CORPUS_DIR=... python3 -u probes/dos/corpus_diff.py [MACHINE ...]      (default CF)
    CORPUS_IDS=id,id,...  only those programs;  CORPUS_DETAIL=1  the comparator's rows, every text blanked
"""
import glob
import hashlib
import os
import re
import shutil
import subprocess
import sys

REPO = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(REPO, "probes", "lib"))
sys.path.insert(0, HERE)
sys.path.insert(0, os.path.join(REPO, "tools"))
import compare_recorded as CR  # noqa: E402
import json  # noqa: E402
import probe_tmp  # noqa: E402
import dos_capture as DC  # noqa: E402

PICK = os.path.join(REPO, "scratchpad", "corpus_pick_20261203.out")


def picked():
    out = []
    for line in open(PICK):
        m = re.match(r"## program (\d+): id ([0-9a-f]{10}), (\d+) bytes", line)
        if m and m.group(2) not in [x[1] for x in out]:
            out.append((int(m.group(1)), m.group(2), int(m.group(3))))
    return out


def corpus_programs(root, want):
    """{id: (name, bytes)} for the .COM files whose id is wanted, first image first"""
    found = {}
    for p in sorted(glob.glob(os.path.join(root, "*"))):
        if not (os.path.isfile(p) and p.lower().endswith((".dsk", ".di2"))):
            continue
        img = open(p, "rb").read()
        try:
            names = [e["name"] for e in DC.disk_contents(img, own_files=())["entries"] if e["name"].endswith(".COM")]
            ents = {e["name"]: e for e in DC.disk_contents(img, own_files=tuple(names))["entries"]}
        except Exception:
            continue
        for n in names:
            data = ents.get(n, {}).get("bytes")
            if data is None:
                continue
            pid = hashlib.sha256(data).hexdigest()[:10]
            if pid in want and pid not in found:
                found[pid] = (n, data)
    return found


def blank_texts(line):
    """a comparator row with every quoted text, and the step's own text, replaced by ...: kinds, numbers, calls"""
    line = re.sub(r"step (\d+) '[^']*'", r"step \1", line)
    line = re.sub(r"\('([A-Za-z_-]+)',", r"(\1,", line)       # an item's kind, the first of its pair, is kept
    line = re.sub(r"'(?:[^'\\]|\\.)*'", "...", line)
    return re.sub(r'"(?:[^"\\]|\\.)*"', "...", line)


def verdict(cmp_text):
    """the comparator's output reduced to kinds and step numbers (CORPUS_DETAIL=1: the rows, texts blanked)"""
    lines = cmp_text.splitlines()
    if os.environ.get("CORPUS_DETAIL"):
        return (lines[0].split(";")[0] if lines else "no verdict"), [blank_texts(l.strip()) for l in lines[1:]]
    head = lines[0].split(";")[0] if lines else "no verdict"
    rows = []
    for l in lines[1:]:
        m = re.match(r"\s+(\w+)\s+(?:step (\d+)|(.*?):)", l)
        if m:
            rows.append(f"{m.group(1)} step {m.group(2)}" if m.group(2) else f"{m.group(1)}")
    return head, sorted(set(rows), key=lambda r: (r.split()[0], int(r.split()[-1]) if r[-1].isdigit() else -1))


def shown_kinds(answer, key, wording):
    """per judged step of an answer: what its screen added, as the comparator's item kinds and counts only"""
    steps = json.load(open(answer))["machines"][key]["steps"]
    out = []
    for i, _step, new, _cut, _ctrl in CR.groups(steps, key, wording):
        kinds = [x[0] for x in new]
        out.append(f"{i}: " + (", ".join(f"{k} x{kinds.count(k)}" for k in dict.fromkeys(kinds)) or "nothing new"))
    return out


def main():
    root = os.environ.get("CORPUS_DIR")
    if not (root and os.path.isdir(root)):
        raise SystemExit("set CORPUS_DIR (never written into the repository)")
    keys = sys.argv[1:] or ["CF"]
    progs = picked()
    if os.environ.get("CORPUS_IDS"):
        progs = [p for p in progs if p[1] in os.environ["CORPUS_IDS"].split(",")]
    found = corpus_programs(root, {p[1] for p in progs})
    T = probe_tmp.tmp("corpus_diff")
    shutil.rmtree(T, ignore_errors=True)
    os.makedirs(os.path.join(T, "ours"))
    subprocess.run(["make", "-s", "-C", REPO, "dos"], check=True, stdout=subprocess.DEVNULL)
    for f in ("MSXDOS.SYS", "COMMAND.COM"):
        shutil.copy(os.path.join(REPO, "build", f), os.path.join(T, "ours", f))
    print(f"{len(progs)} programs (corpus_pick_20261203.out); machines {' '.join(keys)}; Microsoft's pair the reference")
    for n, pid, size in progs:
        if pid not in found:
            print(f"\n## program {n}: id {pid} -- not found in the corpus")
            continue
        name, data = found[pid]
        pf = os.path.join(T, f"p{n}.bin")
        open(pf, "wb").write(data)
        script = os.path.join(T, f"p{n}.txt")
        open(script, "w").write(f"Q:{name.rsplit('.', 1)[0]}\nW:4\nK:\\r\nS:\nP:\n")
        print(f"\n## program {n}: id {pid}, {size} bytes")
        for key in keys:
            ans = {}
            for who in ("microsoft", "ours"):
                ans[who] = os.path.join(T, f"p{n}_{key}_{who}.json")
                cmd = [sys.executable, "-u", os.path.join(HERE, "session_probe.py"), key,
                       "--corpus", f"{name}={pf}", "--script", script, "--record", ans[who]]
                if who == "ours":
                    cmd[4:4] = ["--subject", os.path.join(T, "ours")]
                with open(os.path.join(T, f"p{n}_{key}_{who}.log"), "w") as log:
                    rc = subprocess.run(cmd, stdout=log, stderr=subprocess.STDOUT, timeout=1800).returncode
                if rc or not os.path.exists(ans[who]):
                    print(f"   {key}: the {who} session failed (rc {rc})")
                    break
            else:
                c = subprocess.run([sys.executable, os.path.join(REPO, "tools", "compare_recorded.py"), "--wording",
                                    os.path.join(REPO, "src", "wording.json"), ans["microsoft"], ans["ours"], key],
                                   capture_output=True, text=True)
                head, rows = verdict(c.stdout + c.stderr)
                print(f"   {head}")
                print("      Microsoft's steps showed -- " + "; ".join(shown_kinds(ans["microsoft"], key, None)))
                if os.environ.get("CORPUS_DETAIL") and rows:       # the calls into $0005 per step, both pairs
                    for who in ("microsoft", "ours"):
                        cl = json.load(open(ans[who]))["machines"][key]["calls"]
                        print(f"      calls, {who}: " + " | ".join(f"{i}: {' '.join(c)}" for i, c in enumerate(cl)))
                for r in rows:
                    print(f"      {r}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
