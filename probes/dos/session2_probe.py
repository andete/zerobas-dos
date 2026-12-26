#!/usr/bin/env python3
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
r"""session2_probe -- scripted MSX-DOS 2 sessions, recorded and verified: session_probe's steps, on the DOS 2 kernels.

    DOS2DISK=... DOS2SYS=... python3 -u probes/dos/session2_probe.py show|record|verify [--on C20,ST,GT] SCRIPT ...

SCRIPT is a name (probes/dos/runs/d2_NAME.txt; its answer: tests/recorded2/d2_NAME.json) or `all`. Every script and
kernel is a run of its own; several run side by side. `show` prints the screens and writes nothing. $DOS2SYS is the pair
under test (dos2_lib.system_files): the original MSXDOS2.SYS 2.30 + COMMAND2.COM 2.31 for the reference.

The disk is an emptied copy of $DOS2DISK with the pair and the script's own files. Lines besides session_probe's steps:
  F:NAME.EXT=...     a file of ours in the root (session_probe's form, @HH the attribute)
  O:NAME.COM         an original tool ($DOS2TOOLS, a folder), copied on as it is: hashed, never read or shown
  M:D20              the script runs on these machines only (D20: the two-drive one; B: steps and FB: files work there)
  #  ...             a comment

An answer: each step's whole screen, the console stream (CHPUT), and the disk afterwards with its subdirectories --
names, attributes, dates, sizes, hashes, free and lost clusters; the D:blank disk the same if the script formats it.
$DOS2SUBJECT, a folder with a system file of OURS (build/): it takes the original's place, for `verify` only. Three
things may then differ, and only these: the second line of the start banner, which is each one's own copyright, and
the file's hash on the disk (it is padded to the original's size), and a time stamp by at most 4 s.
The original files' own help texts are never put on a disk: d2_help uses help files of ours.
"""
import fnmatch
import json
import os
import re
import sys
from concurrent.futures import ThreadPoolExecutor

import dos2_lib as L
import session_probe as SP
from dos2_lib import DC

REPO = SP.REPO
RUNS = os.path.join(L.HERE, "runs")
ANSWERS = os.path.join(REPO, "tests", "recorded2")
WORKERS = 8
SHOWS = {"TYPE", "CONCAT", "COPY", "XCOPY", "MOVE", "REN", "RENAME"}


def guard(steps, tools):
    """Clean-room guard: no step may put a byte of an original file on the screen. The disk holds only our files and the
    originals, so a step is refused when it TYPEs or CONCATs, copies to a device, or reads by redirection a pattern
    that matches an original one; a name an original is copied or renamed to counts as one from then on."""
    orig = ["MSXDOS2.SYS", "COMMAND2.COM"] + tools
    typed = ""
    for st in steps:
        kind, _, arg = st.partition(":")
        if kind not in ("T", "Q", "K"):
            continue
        typed += arg + ("" if kind == "K" else "\\r")      # K: steps in a row type one line: judged as one
        lines = re.split(r"\\r|\|", typed)
        typed = "" if typed.endswith("\\r") else typed
        for line in (l.upper() for l in lines):
            words = [w for w in re.split(r"[\s+,;=<>]+", re.sub(r"/[A-Z]", " ", line)) if w]
            if not words:
                continue
            names = [re.split(r"[\\:]", w)[-1] or "*.*" for w in words[1:]]
            names = [n for w, n in zip(words[1:], names) if not re.fullmatch(r"[A-Z]:", w)]
            read = [re.split(r"[\\:]", w)[-1] or "*.*" for w in re.findall(r"<\s*([^\s<>]+)", line)]
            hits = lambda ns: [o for o in orig for n in ns for q in ([n] if "." in n else [n, n + ".*"])  # noqa: E731
                               if fnmatch.fnmatchcase(o, q) or n in (".", "..")]
            to_device = re.search(r"\b(CON|LST|PRN|AUX)\b", line)
            if hits(read) or (words[0] in ("TYPE", "CONCAT") or words[0] in SHOWS and to_device) and hits(names):
                raise SystemExit(f"clean-room guard: step {st!r} could show {hits(read + names)}")
            if words[0] in SHOWS and hits(names[:-1]):
                orig.append(names[-1])


def load(name):
    lines = [l.rstrip("\n") for l in open(os.path.join(RUNS, f"d2_{name}.txt")) if l.strip() and not l.startswith("#")]
    pick = lambda k: [l[len(k):] for l in lines if l.startswith(k)]  # noqa: E731
    steps = [l for l in lines if not re.match(r"(F|FB|O|M):", l)]
    guard(steps, [t.upper() for t in pick("O:")])
    return {"name": name, "lines": lines, "files": pick("F:"), "filesb": pick("FB:"), "tools": pick("O:"), "steps": steps,
            "on": pick("M:")[0].split(",") if pick("M:") else None}


def session(sc, kernel):
    """one script on one kernel: its answer, and what openMSX said"""
    args, segs = L.KERNELS[kernel]
    img = bytearray(L.make_disk(original=("MSXDOS2.SYS", "COMMAND2.COM")))
    for t in sc["tools"]:
        if t.upper() not in DC.DOS_FILES:
            raise SystemExit(f"O:{t}: not one of the original tools dos_capture protects")
        L.fat12_add(img, *t.split("."), open(os.path.join(os.environ["DOS2TOOLS"], t), "rb").read())
    SP.add_files(img, sc["files"])
    tag = f"s2_{sc['name']}_{kernel}"
    out, dsk, script = (L.probe_tmp.tmp(f"{tag}.{x}") for x in ("txt", "dsk", "tcl"))
    for path, data in ((dsk, img), (dsk + ".fresh", img), (dsk + ".blank", bytes(737280)), (dsk + ".ro", img)):
        if os.path.exists(path):
            os.chmod(path, 0o644)
        open(path, "wb").write(data)
    os.chmod(dsk + ".ro", 0o444)
    dskb = None
    if kernel in L.TWO_DRIVES:
        dskb, b = dsk + "_b", SP.empty_disk()
        SP.add_files(b, sc["filesb"])
        for path, data in ((dskb, b), (dskb + ".blank", bytes(737280))):
            open(path, "wb").write(data)
        args = args + ["-diskb", dskb]
    if os.path.exists(out):
        os.unlink(out)
    open(script, "w").write(SP.build(sc["steps"], out, dsk, clock=True, dskb=dskb, boot_wait=True, mapper=(L.TPA, segs)))
    said = L.boot(args, dsk, script, 240)
    ans = {"steps": [], "stream": []}
    text = []
    for l in open(out, encoding="latin-1").read().splitlines() if os.path.exists(out) else []:
        if l.startswith("CL "):
            c = SP.stream_char(l)
            if c:
                text.append(c)
        elif l.startswith("STEP"):
            head, scr = l.split(" SCREEN ", 1)
            head = head.split()
            ans["steps"].append({"step": sc["steps"][int(head[1])], "timeout": "TIMEOUT" in head,
                                 "screen": L.screen_text(scr)})
            ans["stream"].append("".join(text))
            text = []
    def tree(data):
        t = DC.disk_tree(L.as_original(data))
        for e in t["entries"]:
            if e.get("sha256") in L.STANDS_FOR:
                e["sha256"] = L.STANDS_FOR[e["sha256"]]
        return t

    ans["disk"] = tree(open(dsk, "rb").read())
    if dskb:
        ans["diskb"] = tree(open(dskb, "rb").read())
    if "D:blank" in sc["steps"] or "B:blank" in sc["steps"]:
        b = open((dsk if "D:blank" in sc["steps"] else dskb) + ".blank", "rb").read()
        ans["blank"] = "zero" if not any(b) else dict(tree(b), bpb={
            k: v for k, v in DC.bpb(b).items() if not k.endswith("_off")})
    return ans, said


THEIRS, OURS = "Copyright (1990) ASCII Corporation", "zerobas-dos, BSD-2-Clause"


def as_ours(want):
    """a recorded answer as it should read with our MSXDOS2.SYS in the original's place: our copyright line"""
    text = json.dumps(want)
    w = json.loads(text.replace("version 2.30{0D}{0A}" + THEIRS, "version 2.30{0D}{0A}" + OURS))
    for st in w["steps"]:                         # the start's screen, before anything clears it
        rows = st["screen"]
        for i in range(1, len(rows)):
            if rows[i - 1].strip() == "MSX-DOS version 2.30" and rows[i].strip() == THEIRS:
                rows[i] = rows[i].replace(THEIRS, OURS)
    return w


def difference(want, got):
    """None, or the first difference in one line: screens, stream and disk, all exact"""
    for i, (w, g) in enumerate(zip(want["steps"], got["steps"])):
        if w["timeout"] != g["timeout"]:
            return f"step {i} {w['step']!r}: timeout {g['timeout']}, recorded {w['timeout']}"
        for r, (a, b) in enumerate(zip(w["screen"] + [""] * 30, g["screen"] + [""] * 30)):
            if a != b:
                return f"step {i} {w['step']!r} row {r}: recorded {a!r}, now {b!r}"
        if want["stream"][i] != got["stream"][i]:
            a, b = want["stream"][i], got["stream"][i]
            n = next((n for n, (x, y) in enumerate(zip(a, b)) if x != y), min(len(a), len(b)))
            return f"step {i} {w['step']!r}: the console stream at {n}: recorded {a[max(0, n - 30):n + 50]!r}, now {b[max(0, n - 30):n + 50]!r}"
    if len(want["steps"]) != len(got["steps"]):
        return f"{len(got['steps'])} steps, recorded {len(want['steps'])}"
    for part in ("disk", "diskb", "blank"):
        w, g = want.get(part), got.get(part)
        if w != g and os.environ.get("DOS2SUBJECT") and isinstance(w, dict) and isinstance(g, dict):
            old = {e["path"]: e for e in w["entries"]}     # a stamp the run's clock made: ours may start 4 s apart
            g = dict(g, entries=[dict(e, time=old[e["path"]]["time"]) if e["path"] in old and e["date"] == old[e["path"]]["date"]
                                 and abs(e["time"] - old[e["path"]]["time"]) <= 2 else e for e in g["entries"]])
        if w != g:
            if isinstance(w, dict) and isinstance(g, dict):
                a, b = ({e["path"]: e for e in x["entries"]} for x in (w, g))
                bad = [n for n in sorted(set(a) | set(b)) if a.get(n) != b.get(n)]
                return f"{part}: " + ("; ".join(f"{n}: recorded {a.get(n)}, now {b.get(n)}" for n in bad[:3])
                                      or str([k for k in w if w.get(k) != g.get(k)]))
            return f"{part} differs"
    return None


def main():
    argv = sys.argv[1:]
    mode = argv.pop(0) if argv else ""
    if mode not in ("show", "record", "verify"):
        raise SystemExit(__doc__)
    on = None
    if "--on" in argv:
        i = argv.index("--on")
        on = argv[i + 1].split(",")
        del argv[i:i + 2]
    if os.environ.get("DOS2SUBJECT") and mode == "record":
        raise SystemExit("answers are recorded under the original files only: unset DOS2SUBJECT")
    if argv == ["all"]:
        argv = sorted(f[3:-4] for f in os.listdir(RUNS) if f.startswith("d2_") and f.endswith(".txt"))
    scripts = [load(n) for n in argv]
    jobs = [(sc, k) for sc in scripts for k in sc["on"] or L.REFERENCES if not on or k in on]
    bad = 0
    with ThreadPoolExecutor(WORKERS) as ex:
        results = list(ex.map(lambda j: session(*j), jobs))
    for sc in scripts:
        path = os.path.join(ANSWERS, f"d2_{sc['name']}.json")
        rec = json.load(open(path)) if os.path.exists(path) else {}
        if rec.get("script") != sc["lines"]:
            rec = {"format": 2, "script": sc["lines"], "machines": {}}
        for (s, k), (ans, said) in zip(jobs, results):
            if s is not sc:
                continue
            late = [st["step"] for st in ans["steps"] if st["timeout"]]
            short = len(ans["steps"]) != len(sc["steps"]) + 1      # and the closing picture (session_probe.build)
            note = (f"; TIMEOUT at {late}" if late else "") + (f"; only {len(ans['steps'])} of {len(sc['steps'])} steps: {said}"
                                                               if short else "")
            if mode == "show":
                print(f"\n===== {sc['name']} {k}{note}")
                for i, st in enumerate(ans["steps"]):
                    print(f"-- {st['step']}")
                    said_ = ans["stream"][i].replace("{0D}", "").replace("{0A}", "\n")
                    for row in said_.split("\n") if said_ else ["(screen) " + r for r in st["screen"][-6:]]:
                        print(f"   |{row}")
                for part in ("disk", "diskb", "blank"):
                    if part in ans:
                        d = ans[part]
                        print(f"-- {part}: " + (d if isinstance(d, str) else f"free {d['free']} lost {d['lost']}; " + "; ".join(
                            f"{e['path']} {e['attr']:02X} {e.get('size', '-')}" for e in d["entries"])))
                continue
            if mode == "record":
                rec["machines"][k] = ans
                bad += short
                print(f"{sc['name']} {k}: recorded, {len(ans['steps'])} steps{note}")
            else:
                want = rec["machines"].get(k)
                if want and os.environ.get("DOS2SUBJECT"):
                    want = as_ours(want)
                d = "NOT RECORDED" if want is None else difference(want, ans)
                bad += d is not None
                print(f"{sc['name']} {k}: " + ("AGREE" if d is None else f"DIFFERS: {d}"))
        if mode == "record":
            os.makedirs(ANSWERS, exist_ok=True)
            with open(path, "w") as fh:
                json.dump(rec, fh, indent=1, sort_keys=True)
                fh.write("\n")
    if mode == "verify":
        print(f"-- {len(jobs) - bad} of {len(jobs)} agree")
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
