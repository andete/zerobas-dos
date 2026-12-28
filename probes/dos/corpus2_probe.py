#!/usr/bin/env python3
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
"""corpus2_probe -- D-DOS2PROG: other people's programs under the original MSXDOS2.SYS + COMMAND2.COM and under ours.

The corpus is private (spec-plan.md, rulings 2026-12-03): its location comes only from $CORPUS_DIR; an image or a program is
named by an id (sha256 of its bytes, 10 digits), and no name, screen text or byte is printed.

    CORPUS_DIR=... python3 -u probes/dos/corpus2_probe.py count
        how many images and distinct .COM programs there are, subdirectories included, and on how many disks of MSX-DOS 2
    CORPUS_DIR=... DOS2DISK=... DOS2SYS=... python3 -u probes/dos/corpus2_probe.py sweep [--on ST] [--only 1-40] [--ids ID,ID]
        each program alone on a disk: started, Enter after 4 s, the prompt waited for. The original twice, then ours ($DOS2SUBJECT,
        default build/). A program for which ours differs from both
        is started again by a loader of ours that first fills the memory (evenram.asm), C9 (RET) under both and 00 under the original:
        many short ones run on into what a shell left behind them. --disk: each with a copy of the disk it came
        from in the drive, so that it finds its files, and COMMAND2.COM is there only if it was. --detail: the first step that differs, of a program's own text the shape only; --plain: of the runs as they are. DIFFERS: ours does not do what the original does both times
    CORPUS_DIR=... DOS2DISK=... DOS2SYS=... python3 -u probes/dos/corpus2_probe.py trace [--on ST] --ids ID,ID
        with the same memory: the system calls the program makes under both, functions and registers, where they part; and where it leaves its own memory. $DOS2FROM=xxxx: follow it only from its first call with DE = xxxx
        --ends: not stepped, to its end at full speed: how it ends and what it writes above its memory. $DOS2TAIL=s,n: its jumps
        from s seconds after its start, n seconds long
    ... sweep --vary --ids ID,ID
        each started at six moments under both, as trace --ends: how it ends. $DOS2UNHOOK=1: the timer hook is emptied then
    CORPUS_DIR=... DOS2DISK=... DOS2SYS=... python3 -u probes/dos/corpus2_probe.py disks [--on ST]
        its disks with MSX-DOS 2 on them, started whole with the pair under test: AUTOEXEC.BAT, two Enters, VER, SET, DIR
"""
import difflib
import glob
import hashlib
import os
import re
import struct
import sys

import disk_damage as DD
import dos2_lib as L
import session2_probe as S2
from dos2_lib import DC

REFUSE = ("my_disks", "martos_cas")         # not corpus (zerobas's answer, 2026-12-03): never read


def images(root):
    """(id, bytes, tree) of each disk image that has a directory we can read, each once"""
    seen = set()
    for p in sorted(glob.glob(os.path.join(root, "*"))):
        if not (os.path.isfile(p) and p.lower().endswith((".dsk", ".di2"))):
            continue
        img = open(p, "rb").read()
        i = hashlib.sha256(img).hexdigest()[:10]
        if i in seen:
            continue
        seen.add(i)
        try:
            yield i, img, DC.disk_tree(img)["entries"]
        except Exception:                                    # no file system
            yield i, img, None


def system(e):
    return e["path"].rsplit("\\", 1)[-1].upper() in DC.DOS_FILES


def programs(root):
    """{id: (name, bytes, the first image that has it, its path)}: every distinct .COM file, but the system's own"""
    out = {}
    for _, img, tree in images(root):
        for e in tree or []:
            up, _, name = e["path"].upper().rpartition("\\")
            if name.endswith(".COM") and e.get("sha256") and not system(e) and e["sha256"][:10] not in out:
                data = contents(img, e)
                if hashlib.sha256(data).hexdigest() == e["sha256"]:
                    out[e["sha256"][:10]] = (name, data, img, e["path"].upper())
    return out


def contents(img, e):
    """the bytes of a corpus file, by its path; never of a system file"""
    if system(e):
        raise SystemExit("a system file's bytes are not read")
    d = DD.Disk(bytearray(img))
    o = d.entry(e["path"].upper())
    ch = d.chain(struct.unpack_from("<H", d.b, o + 26)[0]) if e["size"] else []
    return b"".join(bytes(d.b[d.at(c):d.at(c) + d.clus]) for c in ch)[:e["size"]]


def kind(want, got):
    """where two answers first part, without a word of what they show"""
    for i, (w, g) in enumerate(zip(want["steps"], got["steps"])):
        if w["timeout"] != g["timeout"]:
            return f"step {i}: " + ("ended under the first only" if g["timeout"] else "ended under the second only")
        if any(not S2.near(a, b) for a, b in zip(w["screen"] + [""] * 30, g["screen"] + [""] * 30)):
            return f"step {i}: the screen"
        if not S2.near(want["stream"][i], got["stream"][i]):
            return f"step {i}: the console stream"
    if want.get("own") != got.get("own"):
        return "what is on its disk afterwards"
    return ("the disk" if S2.difference(want, got) else None) if len(want["steps"]) == len(got["steps"]) else "the number of steps"


KNOWN = re.compile(r"\*\*\* .*|MSX-DOS version .*|MSX-DOS kernel .*|COMMAND version .*|[A-H]:?[\\]?>\s*$|Disk operation aborted|"
                   r".*Terminate batch file.*|.*\(Y/N\)\?.*|MSX  ?BASIC version.*|Disk BASIC version.*|Copyright .*(Microsoft|ASCII).*|Ok")


def masked(row, name):
    """a row of the screen: the system's own texts as they are, anything of a program as x and 9 only"""
    t = row.rstrip()
    m = KNOWN.search(t)
    if m:
        t = "x" * min(m.start(), 3) + m.group(0)
        return t.replace(name, "NAME")
    return re.sub(r"[0-9]", "9", re.sub(r"[^0-9\s]", "x", t))


def detail(x, z, name):
    """the first step that differs, both sides"""
    for i, (w, g) in enumerate(zip(x["steps"], z["steps"])):
        if w["screen"] != g["screen"] or x["stream"][i] != z["stream"][i] or w["timeout"] != g["timeout"]:
            for who, s, o in (("original", w, x), ("ours", g, z)):
                rows = [masked(r, name) for r in s["screen"] if r.strip()]
                yield f"      {who}, step {i}{' TIMEOUT' if s['timeout'] else ''}: {len(rows)} rows, {len(o['stream'][i])} characters out"
                yield from (f"         |{r}" for r in rows[-7:])
            return
    yield f"      steps: {len(x['steps'])} and {len(z['steps'])}"


def calls_of(name, k):
    """the $0005 calls of a session from the program's start on: function and registers, runs of console output as one line"""
    out, by = [], {}
    for step in S2.CALLS.get((name, k), [])[2:]:
        by.update(step)
        for c in step.values():
            i, o = c[0], c[1] if len(c) > 1 else None
            fn = i["BC"][2:]
            if fn in S2.QUIET:
                if not out or out[-1] != "      (console)":
                    out.append("      (console)")
                continue
            out.append(f"      {fn} A={i['AF'][:2]} B={i['BC'][:2]} DE={i['DE']} HL={i['HL']} -> " + (
                f"A={o['AF'][:2]} BC={o['BC']} DE={o['DE']} HL={o['HL']}" if o else "no return"))
    # from our loader's read of the program on: what the shell asks before it spells the program's name in A
    start = next((n for n, c in enumerate(out) if c.startswith("      48 ") and " HL=C700 " in c), len(out))
    return out[start:]


def sweep(root, a, trace=False):
    opt = lambda n, d: a[a.index(n) + 1] if n in a else d  # noqa: E731
    k = opt("--on", "ST")
    disk = "--disk" in a
    lo, hi = map(int, opt("--only", "1-999").split("-"))
    progs = [(n, i, *v) for n, (i, v) in enumerate(sorted(programs(root).items()), 1)]
    ids = opt("--ids", "").split(",") if "--ids" in a else None
    progs = [p for p in progs if (p[1] in ids if ids else lo <= p[0] <= hi)]
    ours = os.environ.pop("DOS2SUBJECT", None) or "build"
    os.environ["ZB_WAITMAX"] = "60"
    os.environ["ZB_P3MAX"] = "5"                                                   # a program that switches page 3 away for good: a crash
    os.environ["ZB_WALL"] = "200" if trace else "600"                             # other work on this computer must not cut a session short

    def job(p, t):
        n, i, name, data, img, path = p
        stem, _, ext = name.partition(".")
        # the second run of the original starts later: a program that goes by the clock or by leftovers shows itself
        fill = EVEN.get(t[0])
        steps = ["T:MODE 80"] + ([f"W:{t[1:]}"] if t[1:] else ["W:3"] if t == "b" else ["W:1"]) + [f"Q:EVENRAM {name}" if fill else f"Q:{stem}", "W:4", "K:\\r", "P:"]
        own = None
        if disk:                                             # its own disk in the drive, a copy, with a volume id: the
            own = L.probe_tmp.tmp(f"own{n}{t}.dsk")          # original starts no program from one without (docs/command2)
            b = bytearray(img)
            b[0x20:0x26], b[0x26:0x2B] = b"VOL_ID", bytes([0, 1, 2, 3, 4])
            for f in ("MSXDOS2.SYS", "COMMAND2.COM"):        # a disk with system files: the pair under test on it, or the
                if any(e["path"].upper() == f for e in DC.disk_tree(bytes(b))["entries"]):      # original shell finds itself
                    S2.delete_file(b, f)
                    L.stand_in(b, f, L.system_files(), os.environ.get("DOS2SUBJECT"))
            open(own, "wb").write(b)
            run_it = f"Q:EVENRAM {path}" if fill else f"Q:{path.rsplit('.', 1)[0]}"
            steps = ["T:MODE 80", f"W:{t[1:]}" if t[1:] else "W:3" if t == "b" else "W:1"] + (["T:RAMDISK 32", "T:COPY EVENRAM.COM H:"] if fill else [])
            steps += [f"D:file={own}", run_it if not fill else "Q:H:" + run_it[2:], "W:4", "K:\\r", "P:"]
        ans = S2.session({"name": f"cp{n}{t}", "files": [], "filesb": [], "tools": [], "damage": [], "other": [], "on": None,
                           "raw": [(stem, ext, data)] + ([("EVENRAM", "COM", fill)] if fill else []), "steps": steps}, k)[0]
        if own:
            after = open(own, "rb").read()
            ans["own"] = "as it was" if after == bytes(b) else [(e["path"], e.get("size"), e.get("sha256")) for e in
                                                               DC.disk_tree(after)["entries"]]
        for st in ans["steps"]:                              # a program that starts MSX-DOS again: our line under the banner
            st["screen"] = plain(st["screen"])
        return ans

    def run(t, which=None):
        with L.ThreadPoolExecutor(8) as ex:
            return list(ex.map(lambda p: job(p, t), progs if which is None else which))

    EVEN = {t: L.assemble("evenram.asm", "--equ", f"FILL={b}")[0] for t, b in (("e", 0xC9), ("f", 0), ("v", 0xC9))}

    if "--vary" in a:                                         # the same program started at 6 other moments, each under both
        os.environ["DOS2MOVES"] = "ends"
        seen = {}
        for who, sub in (("the original", None), ("ours", ours)):
            os.environ.pop("DOS2SUBJECT", None)
            if sub:
                os.environ["DOS2SUBJECT"] = sub
            jobs = [(p, f"e{s}") for p in progs for s in range(1, 7)]
            with L.ThreadPoolExecutor(6) as ex:
                for (p, t), ans in zip(jobs, ex.map(lambda j: job(*j), jobs)):
                    m = S2.MOVES.get((f"cp{p[0]}{t}", k, "MOVE2"), [])
                    m = [re.sub(r"(\+[0-9]+)\.[0-9]+s", r"\1s", l.split(" SP=")[0]) for l in m if not l.startswith("top=")] or ["stays in its memory"]
                    last = ans["steps"][-1] if ans["steps"] else {"timeout": True, "screen": []}
                    end = "at the prompt" if not last["timeout"] else "no prompt, and page 3 switched away" if not any(
                        r.strip() for r in last["screen"]) else "no prompt"
                    seen.setdefault((p[1], who), []).append("; ".join(m) + " -> " + end)
        for (i, who), v in sorted(seen.items()):
            print(f"{i} {k}, {who}, started at {len(v)} moments:")
            print("\n".join(f"    {v.count(x)} x {x}" for x in sorted(set(v), key=lambda x: -v.count(x))))
        return 0
    if trace:
        os.environ["DOS2CALLS"] = "1"
        os.environ["DOS2MOVES"] = "far" if "--far" in a else "ends" if "--ends" in a else "1"
        run("e")
        os.environ["DOS2SUBJECT"] = ours
        run("v")
        for p in progs:
            w, g = calls_of(f"cp{p[0]}e", k), calls_of(f"cp{p[0]}v", k)
            print(f"== {p[0]} {p[1]} {k}: {len(w)} calls under the original (-), {len(g)} under ours (+)")
            print("\n".join(list(difflib.unified_diff(w, g, lineterm="", n=6))[2:70]) or "   the same calls")
            m = [S2.MOVES.get((f"cp{p[0]}{t}", k, "MOVE2"), []) or ["never"] for t in "ev"]
            print("   where it leaves its memory and comes back:")
            print("\n".join("    " + l for l in list(difflib.unified_diff(*m, lineterm="", n=99))[3:] or m[0]))
            for t, who in (("e", "original"), ("v", "ours")):
                print(f"   reads outside it, {who}: " + " ".join(S2.MOVES.get((f"cp{p[0]}{t}", k, "READ2"), []) or ["nothing"]))
                print(f"   writes outside it, {who}: " + " ".join(S2.MOVES.get((f"cp{p[0]}{t}", k, "WRITE2"), []) or ["nothing"]))
        return 0
    a1, a2 = run("a"), run("b")
    os.environ["DOS2SUBJECT"] = ours
    u = run("u")
    odd = [p for p, x, y, z in zip(progs, a1, a2, u) if kind(S2.as_ours(x, ours), z) and not kind(x, y)]
    ev = run("v", odd)                                         # those that differ: with the same memory under both
    os.environ.pop("DOS2SUBJECT")
    ee, ef = run("e", odd), run("f", odd)
    even = {p[1]: (e, f, v) for p, e, f, v in zip(odd, ee, ef, ev)}
    tally = {}
    for p, x, y, z in zip(progs, a1, a2, u):
        for s in (x, y, z):                                   # the W: step differs by design
            for st in s["steps"]:
                st["step"] = ""
        x0, z0 = x, z
        d, own = kind(S2.as_ours(x, ours), z), kind(x, y)
        back = not x["steps"][-1]["timeout"] if x["steps"] else False
        v = "agree" if not d else "varies by itself" if own else "DIFFERS"
        if v == "DIFFERS":
            e, f, z2 = even[p[1]]
            left = kind(e, f)
            if not kind(S2.as_ours(e, ours), z2):
                v = "agree with the same memory" + (", goes by leftovers" if left else "")
            else:
                x, z = e, z2
                v += " with the same memory too" + (", goes by leftovers" if left else "")
        tally[v] = tally.get(v, 0) + 1
        tally["back at the prompt"] = tally.get("back at the prompt", 0) + back
        print(f"{p[0]:3} {p[1]} {len(p[3]):6} {k}: {v}" + (f" ({d})" if d else "") + (f" [the original twice: {own}]" if own else "")
              + ("" if back else " [stays in the program]") + asking(x0, z0))
        if "--plain" in a and kind(S2.as_ours(x0, ours), z0):
            print("\n".join(detail(S2.as_ours(x0, ours), z0, p[2].partition(".")[0])))
        if "--detail" in a and "DIFFERS" in v:
            print("\n".join(detail(S2.as_ours(x, ours), z, p[2].partition(".")[0])))
        sys.stdout.flush()
    print("-- " + ", ".join(f"{n} {v}" for v, n in tally.items()))
    return any("DIFFERS" in v for v in tally)


def asking(x, z):
    """who asks for the disk with COMMAND2.COM at the end, if not both do the same"""
    w, g = ("Insert COMMAND2" in "\n".join(r for st in s["steps"] for r in st["screen"]) for s in (x, z))
    return "" if w == g else f" [asks for COMMAND2.COM: {'the original' if w else 'ours'} only]"


def plain(rows):
    """a screen without the lines under the banner's first (the copyright, ours or theirs, on one row or two) and without blanks"""
    out, skip = [], False
    for r in rows:
        skip = skip and bool(r.strip())
        if r.strip() and not skip:
            out.append(r)
        skip = skip or r.strip() == "MSX-DOS version 2.30"
    return out


def whole(root, a):
    """the corpus's own MSX-DOS 2 disks, started as they are but for the two system files: the pair under test on both sides"""
    k = a[a.index("--on") + 1] if "--on" in a else "ST"
    ids = a[a.index("--ids") + 1].split(",") if "--ids" in a else None
    two = [(i, img) for i, img, tree in images(root) if (not ids or i in ids) and tree and any(e["path"].upper() == "MSXDOS2.SYS" for e in tree)]
    ours = os.environ.pop("DOS2SUBJECT", None) or "build"
    os.environ.update(ZB_WAITMAX="60", ZB_WALL="600")

    def run(t):
        def job(p):
            wait = ["W:12" if t == "b" else "W:10"]
            return S2.session({"name": f"wd{p[0]}{t}", "files": [], "filesb": [], "tools": [], "damage": [], "other": [], "on": None, "image": p[1],
                               "steps": wait + ["K:\\r", "W:5", "K:\\r", "P:", "T:VER", "T:SET", "T:DIR"]}, k)[0]
        with L.ThreadPoolExecutor(4) as ex:
            return list(ex.map(job, two))

    x, y = run("a"), run("b")
    os.environ["DOS2SUBJECT"] = ours
    for (i, _), w, w2, g in zip(two, x, y, run("u")):
        for s in (w, w2, g):
            for st in s["steps"]:
                st["step"], st["screen"] = "", plain(st["screen"])
        # a picture instead of text: the original's own two screens differ. What is printed is still compared
        pic = [n for n, (p, q) in enumerate(zip(w["steps"], w2["steps"])) if p["screen"] != q["screen"]]
        for s in (w, w2, g):
            for n in pic:
                s["steps"][n]["screen"] = []
        d, own = kind(S2.as_ours(w, ours), g), kind(w, w2)
        if d:                                                 # all that was printed, from the start to the end, whenever it came
            j, m = ("".join(S2.as_ours(w, ours)["stream"]), "".join(g["stream"]))
            d += ", but all that is printed is the same" if j == m else f", printed: {len(j)} and {len(m)} characters, the same up to " + str(
                next((n for n, (p, q) in enumerate(zip(j, m)) if p != q), min(len(j), len(m))))
        print(f"disk {i} {k}: " + ("agree" if not d else f"differs ({d})") + (f" [the original twice: {own}]" if own else "")
              + (f" [a picture, not compared, at {len(pic)} of {len(w['steps'])} steps]" if pic else "")
              + f" [{sum(map(len, w['stream']))} characters printed]" + ("" if not w["steps"][-1]["timeout"] else " [does not get to a prompt]"))
        if d:
            for who, z in (("original", w), ("original again", w2), ("ours", g)):
                print(f"      {who}: characters printed per step {[len(t) for t in z['stream']]}, starts of MSX-DOS "
                      f"{''.join(z['stream']).count('MSX-DOS version 2.30')}")
        if d and "--printed" in a:                           # the lines that one side printed and the other did not, masked
            j, m = (re.split(r"(?:\{0D\}|\{0A\})+", "".join(s["stream"])) for s in (S2.as_ours(w, ours), g))
            for t, i1, i2, j1, j2 in difflib.SequenceMatcher(None, j, m, False).get_opcodes():
                if t != "equal":
                    print("\n".join([f"      -{i1 + n}: {masked(r, 'NAME')}" for n, r in enumerate(j[i1:i2])]
                                    + [f"      +{j1 + n}: {masked(r, 'NAME')}" for n, r in enumerate(m[j1:j2])]))
        elif d and "--detail" in a:
            print("\n".join(detail(S2.as_ours(w, ours), g, "NAME")))


def main():
    root = os.environ.get("CORPUS_DIR")
    if not (root and os.path.isdir(root)) or os.path.basename(os.path.normpath(root)) in REFUSE:
        raise SystemExit("set CORPUS_DIR to the corpus (never written into the repository)")
    if sys.argv[1:2] == ["disks"]:
        return whole(root, sys.argv[2:])
    if sys.argv[1:2] in (["sweep"], ["trace"]):
        return sweep(root, sys.argv[2:], sys.argv[1] == "trace")
    if sys.argv[1:] != ["count"]:
        raise SystemExit(__doc__)
    n = none = dos2 = sub = 0
    coms, on2 = set(), set()
    for i, img, tree in images(root):
        n += 1
        if tree is None:
            none += 1
            continue
        files = {e["path"].upper(): e for e in tree}
        c = {e["sha256"] for p, e in files.items() if p.endswith(".COM") and e.get("sha256") and not system(e)}
        two = any(p.endswith(("MSXDOS2.SYS", "COMMAND2.COM")) for p in files)
        sub += any("\\" in p for p in files)
        coms |= c
        if two:
            dos2 += 1
            on2 |= c
            print(f"disk {i}: {len(files)} files, {len(c)} programs, AUTOEXEC.BAT {'AUTOEXEC.BAT' in files}, "
                  f"kernel copy on it {any(p.endswith('NEXTOR.SYS') for p in files)}")
    print(f"{n} images, {none} without a file system, {sub} with subdirectories, {dos2} with MSX-DOS 2's system files; "
          f"{len(coms)} distinct .COM programs, {len(on2)} of them on disks of MSX-DOS 2")


if __name__ == "__main__":
    sys.exit(main())
