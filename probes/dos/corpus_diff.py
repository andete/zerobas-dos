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
    CORPUS_ALL=1  every .COM program of the corpus instead (the sweep, 2026-12-17, Joost: "Sweep, then pick"): each
                  distinct program once (by id), numbered in id order; CORPUS_FROM=N starts at number N (to resume).
                  Ends with a summary: how many agree, differ, or could not be judged, and the differing ids;
                  "differ, first move into COMMAND.COM / page 0" (a subset of differ): our side's first move out
                  of the program (session_probe ZB_FIRSTMOVE, ours only) went into COMMAND.COM's part of the TPA or
                  page 0 outside its published entries, where the program had put nothing itself; "MSX2 used"
                  (2026-12-18, Joost: flag MSX2-only programs): our side's session saw the program use what only an
                  MSX2 has (session_probe ZB_MSX2: SUB SCREEN VDP; VER / EXB, looking for it, printed but not counted)
                  -- such a program differing on the CF-3300 alone is judged on the NMS 8250
    CORPUS_FILL=AA,BB  before the program, a program of ours (FILL.COM) fills $0200-$BFFF with byte AA in the
                  reference's session and BB in the other's (with CORPUS_SELF: does the program depend on memory it
                  did not load -- leftovers, as COPY's stale Write error? COPY.md)
    CORPUS_SUBJECT=DIR  our MSXDOS.SYS and COMMAND.COM from DIR instead of build/ (an older commit's build, to bisect);
                  CORPUS_MSX2=0  without session_probe's ZB_MSX2 flag
    CORPUS_SELF=1  Microsoft's pair against itself: the "ours" session runs Microsoft's files again, so a difference
                  is the program's own variation from run to run (timing, a random seed), not ours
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
    """{id: (name, bytes)} for the .COM files whose id is wanted (None: every one), first image first"""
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
            if n == "COMMAND.COM":                      # a file under test, Microsoft's or another's: not a program
                continue
            data = ents.get(n, {}).get("bytes")
            if data is None:
                continue
            pid = hashlib.sha256(data).hexdigest()[:10]
            if (want is None or pid in want) and pid not in found:
                found[pid] = (n, data)
    return found


def blank_texts(line):
    """a comparator row with every quoted text, and the step's own text, replaced by ...: kinds, numbers, calls"""
    line = re.sub(r"step (\d+) '[^']*'", r"step \1", line)
    line = re.sub(r"\('([A-Za-z_-]+)',", r"(\1,", line)       # an item's kind, the first of its pair, is kept
    line = re.sub(r"'(?:[^'\\]|\\.)*'", "...", line)
    return re.sub(r'"(?:[^"\\]|\\.)*"', "...", line)


# A program whose control first leaves its own code for COMMAND.COM's part of the TPA, or for page 0 outside the
# published entries, without having put code there itself, relies on what lies there -- Microsoft's code or ours: a
# piece a loader puts beside another, a BASIC binary, a utility written against COMMAND.COM 1.08's insides
# (2026-12-17, Joost: flag them; m4_c500_20261217.out)
FOREIGN = ("TPATOP", "P0")
FOREIGN_KEY = "differ, first move into COMMAND.COM / page 0"


MSX2_USED = ("SUB", "SCREEN", "VDP")         # session_probe ZB_MSX2: what only an MSX2 answers (VER, EXB: looked for)


def msx2_kinds(log):
    """the MSX2 kinds our side's session said (session_probe ZB_MSX2), in the order seen"""
    kinds = []
    try:
        for line in open(log):
            i = line.find(" MSX2 ")
            if line.startswith("CL ") and i > 0:
                kinds.append(line[i + 6:].strip())
    except OSError:
        pass
    return kinds


def first_move(log):
    """the FM line our side's session said (session_probe ZB_FIRSTMOVE): '<class> <address>', or None"""
    try:
        for line in open(log):
            i = line.find(" FM ")
            if line.startswith("CL ") and i > 0:
                return line[i + 4:].split(" AF=")[0].strip()      # "<class> <address>"
    except OSError:
        pass
    return None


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
    sweep = bool(os.environ.get("CORPUS_ALL"))
    if sweep:
        found = corpus_programs(root, None)
        progs = [(i + 1, pid, len(found[pid][1])) for i, pid in enumerate(sorted(found))]
        progs = [p for p in progs if p[0] >= int(os.environ.get("CORPUS_FROM", "1"))]
    else:
        progs = picked()
    if os.environ.get("CORPUS_IDS"):
        progs = [p for p in progs if p[1] in os.environ["CORPUS_IDS"].split(",")]
    if not sweep:
        found = corpus_programs(root, {p[1] for p in progs})
    T = probe_tmp.tmp("corpus_diff")
    shutil.rmtree(T, ignore_errors=True)
    os.makedirs(os.path.join(T, "ours"))
    subprocess.run(["make", "-s", "-C", REPO, "dos"], check=True, stdout=subprocess.DEVNULL)
    for f in ("MSXDOS.SYS", "COMMAND.COM"):        # CORPUS_SUBJECT=DIR: our two files from DIR (another build of ours)
        shutil.copy(os.path.join(os.environ.get("CORPUS_SUBJECT", os.path.join(REPO, "build")), f), os.path.join(T, "ours", f))
    src = "every distinct .COM of the corpus" if sweep else "corpus_pick_20261203.out"
    if os.environ.get("CORPUS_SELF"):
        src += "; CORPUS_SELF: Microsoft's pair against itself"
    if os.environ.get("CORPUS_FILL"):
        src += f"; CORPUS_FILL {os.environ['CORPUS_FILL']}: memory filled first"
    print(f"{len(progs)} programs ({src}); machines {' '.join(keys)}; Microsoft's pair the reference", flush=True)
    tally = {"AGREE": [], "differ": [], "not judged": [], FOREIGN_KEY: [], "MSX2 used": []}
    for n, pid, size in progs:
        if pid not in found:
            print(f"\n## program {n}: id {pid} -- not found in the corpus")
            continue
        name, data = found[pid]
        pf = os.path.join(T, f"p{n}.bin")
        open(pf, "wb").write(data)
        scripts, fills = {}, {}
        fill = os.environ.get("CORPUS_FILL", "").split(",")
        for who, fb in zip(("microsoft", "ours"), fill if len(fill) == 2 else ["", ""]):
            pre = "Q:FILL\nW:1\n" if fb else ""      # the same script both sides: only FILL.COM's byte differs
            if fb:
                fills[who] = os.path.join(T, f"fill_{who}.com")
                open(fills[who], "wb").write(bytes.fromhex(f"21000211010201FFBD36{fb}EDB0C9"))
            scripts[who] = os.path.join(T, f"p{n}_{who}.txt")
            open(scripts[who], "w").write(pre + f"Q:{name.rsplit('.', 1)[0]}\nW:4\nK:\\r\nS:\nP:\n")
        print(f"\n## program {n}: id {pid}, {size} bytes")
        for key in keys:
            ans = {}
            for who in ("microsoft", "ours"):
                ans[who] = os.path.join(T, f"p{n}_{key}_{who}.json")
                cmd = [sys.executable, "-u", os.path.join(HERE, "session_probe.py"), key,
                       "--corpus", f"{name}={pf}", "--script", scripts[who], "--record", ans[who]]
                if who in fills:                                 # ours, but kept off the screen like the program
                    cmd += ["--corpus", f"FILL.COM={fills[who]}"]
                if who == "ours" and not os.environ.get("CORPUS_SELF"):
                    cmd[4:4] = ["--subject", os.path.join(T, "ours")]
                env = dict(os.environ)
                env.pop("ZB_FIRSTMOVE", None)
                env.pop("ZB_MSX2", None)
                if who == "ours" and not os.environ.get("CORPUS_SELF"):
                    env["ZB_FIRSTMOVE"] = "1"                    # where the program first goes (ours only)
                    if os.environ.get("CORPUS_MSX2", "1") != "0":   # CORPUS_MSX2=0: without (a check of the flag)
                        env["ZB_MSX2"] = "1"                     # what only an MSX2 has, used or looked for
                logf = os.path.join(T, f"p{n}_{key}_{who}.log")
                with open(logf, "w") as log:
                    try:
                        rc = subprocess.run(cmd, stdout=log, stderr=subprocess.STDOUT, timeout=300, env=env).returncode
                    except subprocess.TimeoutExpired:     # the session itself hung: not judged, the sweep goes on
                        rc = "timeout"
                if rc or not os.path.exists(ans[who]):
                    print(f"   {key}: the {who} session failed (rc {rc})")
                    tally["not judged"].append(f"{n}:{pid}:{key}")
                    break
            else:
                c = subprocess.run([sys.executable, os.path.join(REPO, "tools", "compare_recorded.py"), "--wording",
                                    os.path.join(REPO, "src", "wording.json"), ans["microsoft"], ans["ours"], key],
                                   capture_output=True, text=True)
                head, rows = verdict(c.stdout + c.stderr)
                fm = first_move(os.path.join(T, f"p{n}_{key}_ours.log"))
                m2 = msx2_kinds(os.path.join(T, f"p{n}_{key}_ours.log"))
                print(f"   {head}" + (f"   [first move: {fm}]" if fm else "") + (f"   [msx2: {' '.join(m2)}]" if m2 else ""))
                if set(m2) & set(MSX2_USED):
                    tally["MSX2 used"].append(f"{n}:{pid}:{key}")
                tally["AGREE" if head.endswith("AGREE") else "differ"].append(f"{n}:{pid}:{key}")
                if not head.endswith("AGREE") and fm and fm.split()[0] in FOREIGN:
                    tally[FOREIGN_KEY].append(f"{n}:{pid}:{key}")
                print("      Microsoft's steps showed -- " + "; ".join(shown_kinds(ans["microsoft"], key, None)))
                if os.environ.get("CORPUS_DETAIL") and rows:       # the calls into $0005 per step, both pairs
                    for who in ("microsoft", "ours"):
                        cl = json.load(open(ans[who]))["machines"][key]["calls"]
                        print(f"      calls, {who}: " + " | ".join(f"{i}: {' '.join(c)}" for i, c in enumerate(cl)))
                for r in rows:
                    print(f"      {r}")
            sys.stdout.flush()
    print("\n## summary")
    for k, v in tally.items():
        print(f"{k}: {len(v)}" + (" -- " + " ".join(v) if v and k != "AGREE" else ""))
    return 0


if __name__ == "__main__":
    sys.exit(main())
