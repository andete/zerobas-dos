#!/usr/bin/env python3
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
r"""session2_probe -- scripted MSX-DOS 2 sessions, recorded and verified: session_probe's steps, on the DOS 2 kernels.

    DOS2DISK=... DOS2SYS=... python3 -u probes/dos/session2_probe.py show|calls|record|verify [--on C20,ST,GT] SCRIPT ...

SCRIPT is a name (probes/dos/runs/d2_NAME.txt; its answer: tests/recorded2/d2_NAME.json) or `all`. Every script and
kernel is a run of its own; several run side by side. `show` prints the screens and writes nothing. `calls` prints per step
the system calls through $0005, COMMAND2.COM's and the programs' alike: the function and the registers, in and out (ruling of
2026-12-26, docs/spec-plan.md) -- never what they point at, never a PC; scripts with an O: line are left out; with --brief only the functions, in order. $DOS2SYS is the pair
under test (dos2_lib.system_files): the original MSXDOS2.SYS 2.30 + COMMAND2.COM 2.31 for the reference.

The disk is an emptied copy of $DOS2DISK with the pair and the script's own files. Lines besides session_probe's steps:
  F:NAME.EXT=...     a file of ours in the root (session_probe's form, @HH the attribute)
  O:NAME.COM         an original tool ($DOS2TOOLS, a folder), copied on as it is: hashed, never read or shown
  Z:WHAT ...         something changed on the disk before it starts (disk_damage.py); the answer then has its FATs too
  N:WHAT ...         the same on a second copy of the disk, which D:blank then inserts (`noid`: as MSX-DOS 1 leaves it)
  M:D20              the script runs on these machines only (D20: the two-drive one; B: steps and FB: files work there)
  #  ...             a comment; `# show only`: no recording, `all` leaves it out

An answer: each step's whole screen, the console stream (CHPUT), and the disk afterwards with its subdirectories --
names, attributes, dates, sizes, hashes, free and lost clusters; the D:blank disk the same if the script formats it.
$DOS2SUBJECT, a folder with system files of OURS (build/): they take the originals' place, for `verify` only. Five
things may then differ, and only these: the second line of the start banner and the last one of VER, which are each
one's own copyright, the file's
hash on the disk (it is padded to the original's size), a time stamp by at most 16 s (a long session's commands
add up), on the screen by a minute, and the name CONCAT makes from a target
with wildcards (d2_concat; docs/command2/files.md).
The original files' own help texts are never put on a disk: d2_help uses help files of ours.
"""
import fnmatch
import hashlib
import json
import os
import re
import sys
from concurrent.futures import ThreadPoolExecutor

import dos2_lib as L
import disk_damage as DD
import session_probe as SP
from bootin_probe import delete_file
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
    steps = [l for l in lines if not re.match(r"(F|FB|O|M|Z|N):", l)]
    guard(steps, [t.upper() for t in pick("O:")])
    return {"name": name, "lines": lines, "files": pick("F:"), "filesb": pick("FB:"), "damage": pick("Z:"), "other": pick("N:"), "tools": pick("O:"), "steps": steps,
            "on": pick("M:")[0].split(",") if pick("M:") else None}


def session(sc, kernel):
    """one script on one kernel: its answer, and what openMSX said"""
    for key in [m for m in MOVES if m[:2] == (sc["name"], kernel)]:     # the same script run before, under other files
        del MOVES[key]
    args, segs = L.KERNELS[kernel]
    img = bytearray(L.make_disk(original=("MSXDOS2.SYS", "COMMAND2.COM")))
    if sc.get("image"):                              # corpus2_probe: somebody's own disk, the pair under test on it
        img = bytearray(sc["image"])
        for n in ("MSXDOS2.SYS", "COMMAND2.COM"):
            delete_file(img, n)
            L.stand_in(img, n, L.system_files(), os.environ.get("DOS2SUBJECT"))
    for t in sc["tools"]:
        if t.upper() not in DC.DOS_FILES:
            raise SystemExit(f"O:{t}: not one of the original tools dos_capture protects")
        only = L.emptied(L.disk())                   # the original, alone on an emptied disk: from there as the system files
        L.fat12_add(only, *t.split("."), open(os.path.join(os.environ["DOS2TOOLS"], t), "rb").read())
        L.stand_in(img, t, only, os.environ.get("DOS2SUBJECT"))
    SP.add_files(img, sc["files"])
    for name, ext, data in sc.get("raw", []):        # corpus2_probe: a program not ours, never shown
        L.fat12_add(img, name, ext, data)
    other = bytearray(img)
    DD.apply(img, sc["damage"])
    DD.apply(other, sc["other"])
    other = other if sc["other"] else bytes(737280)
    tag = f"s2_{sc['name']}_{kernel}"
    out, dsk, script = (L.probe_tmp.tmp(f"{tag}.{x}") for x in ("txt", "dsk", "tcl"))
    for path, data in ((dsk, img), (dsk + ".fresh", img), (dsk + ".blank", other), (dsk + ".ro", img)):
        if os.path.exists(path):
            os.chmod(path, 0o644)
        open(path, "wb").write(data)
    os.chmod(dsk + ".ro", 0o444)
    dskb = None
    if kernel in L.TWO_DRIVES:
        dskb, b = dsk + "_b", SP.empty_disk()
        SP.add_files(b, sc["filesb"])
        DD.apply(b, sc.get("damageb", []))
        for path, data in ((dskb, b), (dskb + ".blank", other)):
            open(path, "wb").write(data)
        args = args + ["-diskb", dskb]
    if os.path.exists(out):
        os.unlink(out)
    open(script, "w").write(SP.build(sc["steps"], out, dsk, clock=True, dskb=dskb, boot_wait=True, mapper=(L.TPA, segs)))
    said = L.boot(args, dsk, script, int(os.environ.get("ZB_WALL", "240")))
    ans = {"steps": [], "stream": []}
    text, calls, ans_calls = [], {}, []
    for l in open(out, encoding="latin-1").read().splitlines() if os.path.exists(out) else []:
        if l.startswith("CL "):
            f = l.split()
            if f[2] in ("CALL2", "BACK2"):
                calls.setdefault(f[3], []).append(dict(x.split("=") for x in f[4:]))
                continue
            if f[2] in ("MOVE2", "READ2", "WRITE2"):
                MOVES.setdefault((sc["name"], kernel, f[2]), []).append(" ".join(f[3:]))
                continue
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
            ans_calls.append(calls)
            calls = {}
    if calls:                                        # after the last picture: a session that broke off
        ans_calls.append(calls)
    if ans_calls:
        CALLS[sc["name"], kernel] = ans_calls

    def tree(data):
        t = DC.disk_tree(L.as_original(data))
        for e in t["entries"]:
            if e.get("sha256") in L.STANDS_FOR:
                e["sha256"] = L.STANDS_FOR[e["sha256"]]
        return t

    ans["disk"] = tree(open(dsk, "rb").read())
    if sc["damage"] or sc["other"]:
        ans["facts"] = DD.facts(L.as_original(open(dsk, "rb").read()))
    if dskb:
        ans["diskb"] = tree(open(dskb, "rb").read())
        if sc.get("damageb"):
            ans["factsb"] = DD.facts(open(dskb, "rb").read())
        ids = [open(p, "rb").read()[0x27:0x2B] for p in (dsk, dskb, dskb + ".blank")]
        if sc["other"]:                              # DISKCOPY: whose volume id the target has (never which it is)
            ans["ids"] = "drive A's" if ids[2] == ids[0] else "its own" if ids[2] == bytes.fromhex("01020304") else "another"
    if "D:blank" in sc["steps"] or "B:blank" in sc["steps"]:
        b = open((dsk if "D:blank" in sc["steps"] else dskb) + ".blank", "rb").read()
        ans["blank"] = "zero" if not any(b) else dict(tree(b), bpb={
            k: v for k, v in DC.bpb(b).items() if not k.endswith("_off")})
        if sc["other"]:
            ans["blankfacts"] = DD.facts(L.as_original(b))
    return ans, said


CALLS, MOVES = {}, {}
QUIET = ("02", "06", "0B", "5D")                  # printed as a count


def show_calls(calls):
    """one step's calls: function, registers in -> out (those that changed); console output and polls counted only"""
    quiet = None
    for c in list(calls.values()) + [None]:
        fn = c and c[0]["BC"][2:]
        if fn in QUIET and (quiet is None or quiet[0] == fn):
            quiet = (fn, quiet[1] + 1 if quiet else 1)
            continue
        if quiet:
            print(f"      {quiet[0]} x{quiet[1]}")
            quiet = None
        if fn in QUIET:
            quiet = (fn, 1)
        elif c:
            i = c[0]
            o = c[1] if len(c) > 1 else None
            print(f"      {fn} A={i['AF'][:2]} B={i['BC'][:2]} DE={i['DE']} HL={i['HL']} IX={i['IX']} -> " + (
                f"A={o['AF'][:2]} " + " ".join(f"{r}={o[r]}" for r in ("BC", "DE", "HL", "IX") if o[r] != i[r]) if o else "no return"))


def brief_calls(calls):
    """one step's functions in order, one line: a run of the same one as xN; the console output and the polls left out"""
    out = []
    for c in calls.values():
        fn = c[0]["BC"][2:]
        if fn in QUIET:
            continue
        if out and out[-1][0] == fn:
            out[-1][1] += 1
        else:
            out.append([fn, 1])
    print("      " + " ".join(f if n == 1 else f"{f}x{n}" for f, n in out))


THEIRS, OURS = "Copyright (1990) ASCII Corporation", "zerobas-dos, BSD-2-Clause"
THEIRS_VER, OURS_VER = "Copyright 1991 ASCII Corporation", "Copyright 2026 zerobas-dos (BSD)"  # equally long, so that they wrap alike


NL, STEP = "{0D}{0A}", "\x01"                     # STEP: where one step's output ends and the next one's begins
PAUSE = rf"(?:Press any key to continue {STEP}+.{re.escape(NL)})?"


def help_lists():
    """HELP's list, line by line: [(the original's as recorded, ours from its source)]. Ours has its own words (Joost, 2026-12-27)
    and as many lines, so the pauses, the keys and all around the list are still compared"""
    rec = STEP.join(json.load(open(os.path.join(ANSWERS, "d2_help.json")))["machines"]["ST"]["stream"][1:4])
    theirs = re.sub(PAUSE, "", rec).split("{0D}{0D}{0A}", 1)[1].split(NL)
    ours = []
    for l in open(os.path.join(REPO, "src", "command2", "cmdhelp.asm")).read().split("\nt_list:\n")[1].splitlines():
        if l.strip() == "db 0":
            break
        part = re.findall(r'"([^"]*)"', l)
        ours.append(part[0].ljust(15) + part[1] if len(part) > 1 else "".join(part))
    if theirs[len(ours):len(ours) + 1] != [""] or not theirs[len(ours) - 1]:
        raise SystemExit("HELP's list: ours and the original's have not as many lines")
    return list(zip(theirs, ours))


def help_as_ours(w):
    pairs = help_lists()
    whole = re.compile("".join(re.escape(a + NL) + f"({PAUSE})" for a, _ in pairs))
    w["stream"] = whole.sub(lambda m: "".join(b + NL + p for (_, b), p in zip(pairs, m.groups())), STEP.join(w["stream"])).split(STEP)
    line = {a: n for n, (a, _) in enumerate(pairs) if a}
    for st in w["steps"]:                          # a recorded screen has no blank rows: the stretch of the list on it, as one
        rows = st["screen"]
        on = [i for i, r in enumerate(rows) if r.rstrip() in line]
        if len(on) < 3:
            continue
        a, b = line[rows[on[0]].rstrip()], line[rows[on[-1]].rstrip()]
        last = b == len(pairs) - 1
        height = len(rows) + sum(not t for t, _ in pairs[a:b]) + last
        if a and not pairs[a - 1][0] and on[0] == 0 and height < 24:      # a blank one is the top row
            a -= 1
        if not last and not pairs[b + 1][0] and height < 24:
            b += 1
        after, k = {}, a                           # an earlier pause among them, by the line it stands behind
        for r in rows[on[0]:on[-1] + 1]:
            if r.rstrip() in line:
                k = line[r.rstrip()]
            else:
                after[k] = r
        rows[on[0]:on[-1] + 1] = [x for k in range(a, b + 1) for x in (pairs[k][1], after.get(k)) if x]


def as_ours(want, folder):
    """a recorded answer as it should read with the files of FOLDER in the originals' place: our copyright lines, in
    the banner (MSXDOS2.SYS) and under VER (COMMAND2.COM)"""
    text = json.dumps(want)
    sys2, com2 = (os.path.exists(os.path.join(folder, n)) for n in ("MSXDOS2.SYS", "COMMAND2.COM"))
    if sys2:
        text = text.replace("version 2.30{0D}{0A}" + THEIRS, "version 2.30{0D}{0A}" + OURS)
    if com2:
        text = text.replace("{0D}{0A}" + THEIRS_VER, "{0D}{0A}" + OURS_VER)
        if "T:CONCAT *.DOC *.OUT" in [st["step"] for st in want["steps"]]:     # theirs: a name left from the command before
            text = text.replace("ALL3     OUT", "A1       OUT").replace("ALL3.OUT", "A1.OUT")
    w = json.loads(text)
    if com2:
        help_as_ours(w)
    for st in w["steps"]:                         # the start's screen, before anything clears it
        rows = st["screen"]
        for i in range(1, len(rows)):
            if sys2 and rows[i - 1].strip() == "MSX-DOS version 2.30" and rows[i].strip() == THEIRS:
                rows[i] = rows[i].replace(THEIRS, OURS)
        if com2:                                  # VER's last line may have become the top one
            for i, r in enumerate(rows):
                t = r.strip()
                if len(t) > 20 and THEIRS_VER.startswith(t):
                    rows[i] = r.replace(t, OURS_VER[:len(t)])
                    rest = THEIRS_VER[len(t):]
                    if rest and i + 1 < len(rows) and rows[i + 1].strip() == rest:
                        rows[i + 1] = rows[i + 1].replace(rest, OURS_VER[len(t):])
    return w


CLOCK = re.compile(r"\b(\d\d):(\d\d)([ap]?)\b")


def near(a, b):
    """equal, or only by times of day that are a minute apart: a file's stamp near the end of a minute, when a session with
    a file of ours runs a few seconds ahead of the recorded one or behind it"""
    if a == b or not os.environ.get("DOS2SUBJECT") or CLOCK.sub("#", a) != CLOCK.sub("#", b):
        return a == b
    return all(p[2] == q[2] and abs(int(p[0]) * 60 + int(p[1]) - int(q[0]) * 60 - int(q[1])) <= 1
               for p, q in zip(CLOCK.findall(a), CLOCK.findall(b)))


def difference(want, got):
    """None, or the first difference in one line: screens, stream and disk, all exact"""
    for i, (w, g) in enumerate(zip(want["steps"], got["steps"])):
        if w["timeout"] != g["timeout"]:
            return f"step {i} {w['step']!r}: timeout {g['timeout']}, recorded {w['timeout']}"
        for r, (a, b) in enumerate(zip(w["screen"] + [""] * 30, g["screen"] + [""] * 30)):
            if not near(a, b):
                return f"step {i} {w['step']!r} row {r}: recorded {a!r}, now {b!r}"
        if not near(want["stream"][i], got["stream"][i]):
            a, b = want["stream"][i], got["stream"][i]
            n = next((n for n, (x, y) in enumerate(zip(a, b)) if x != y), min(len(a), len(b)))
            return f"step {i} {w['step']!r}: the console stream at {n}: recorded {a[max(0, n - 30):n + 50]!r}, now {b[max(0, n - 30):n + 50]!r}"
    if len(want["steps"]) != len(got["steps"]):
        return f"{len(got['steps'])} steps, recorded {len(want['steps'])}"
    for part in ("disk", "diskb", "blank", "facts", "factsb", "blankfacts", "ids"):
        w, g = want.get(part), got.get(part)
        if w != g and os.environ.get("DOS2SUBJECT") and all(isinstance(x, dict) and "entries" in x for x in (w, g)):
            old = {e["path"]: e for e in w["entries"]}     # a stamp the run's clock made: ours may run apart from it
            g = dict(g, entries=[dict(e, time=old[e["path"]]["time"]) if e["path"] in old and e["date"] == old[e["path"]]["date"]
                                 and abs(e["time"] - old[e["path"]]["time"]) <= 8 else e for e in g["entries"]])
        if w != g:
            if "facts" in part:
                return "; ".join(f"{k}: recorded {w.get(k)}, now {g.get(k)}" for k in w if not g or w[k] != g[k])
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
    if mode not in ("show", "calls", "record", "verify"):
        raise SystemExit(__doc__)
    brief = "--brief" in argv
    argv = [a for a in argv if a != "--brief"]
    if mode == "calls":
        os.environ["DOS2CALLS"] = "1"
    on = None
    if "--on" in argv:
        i = argv.index("--on")
        on = argv[i + 1].split(",")
        del argv[i:i + 2]
    if os.environ.get("DOS2SUBJECT") and mode == "record":
        raise SystemExit("answers are recorded under the original files only: unset DOS2SUBJECT")
    if argv == ["all"]:
        argv = sorted(f[3:-4] for f in os.listdir(RUNS) if f.startswith("d2_") and f.endswith(".txt")
                      and "# show only" not in open(os.path.join(RUNS, f)).read())
    scripts = [load(n) for n in argv]
    if os.environ.get("DOS2SUBJECT"):
        sub = os.environ["DOS2SUBJECT"]
        print("ours: " + " ".join(f"{n} {hashlib.sha256(open(os.path.join(sub, n), 'rb').read()).hexdigest()[:8]}"
                                  for n in sorted(os.listdir(sub)) if n.upper() in DC.DOS_FILES))
    if mode == "calls" and any(sc["tools"] for sc in scripts):      # the ruling covers COMMAND2.COM's calls, not the tools'
        print("left out, they start a separate tool: " + " ".join(sc["name"] for sc in scripts if sc["tools"]))
        scripts = [sc for sc in scripts if not sc["tools"]]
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
            if mode == "calls":
                print(f"\n===== {sc['name']} {k}{note}")
                for i, st in enumerate(ans["steps"]):
                    print(f"-- {st['step']}")
                    (brief_calls if brief else show_calls)(CALLS[sc["name"], k][i])
                continue
            if mode == "show":
                print(f"\n===== {sc['name']} {k}{note}")
                for i, st in enumerate(ans["steps"]):
                    print(f"-- {st['step']}")
                    said_ = ans["stream"][i].replace("{0D}", "").replace("{0A}", "\n")
                    for row in said_.split("\n") if said_ else ["(screen) " + r for r in st["screen"][-6:]]:
                        print(f"   |{row}")
                if "ids" in ans:
                    print(f"-- the volume id of the disk copied to: {ans['ids']}")
                for part in ("facts", "blankfacts"):
                    print("\n".join(f"-- {part} {k}: {v}" for k, v in ans.get(part, {}).items() if k != "bpb"))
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
                    want = as_ours(want, os.environ["DOS2SUBJECT"])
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
