#!/usr/bin/env python3
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
"""toolfuzz_probe -- D-DOS2TOOLS: CHKDSK and UNDEL on disks made at random (our files, disk_damage.py), the original and ours.

chkdsk, for each seed a damaged disk: CHKDSK, CHKDSK /F and CHKDSK again, the answer always Y, under both: the same screens,
FATs, directories and files. Of ours also, judged here and not by the original:
  - without /F not one byte of the disk changes;
  - after /F: no invalid cell in a chain, every file's size fits its chain unless it shares a cluster, nothing is lost but
    where the root directory was full;
  - what a file holds is never touched.
undel: files deleted, new ones written, directories removed, then UNDEL everywhere. The same as the original; and no cluster is
in two files, and a file that is back under its name holds what it held.

On D20 the disk is drive B's, 720K; elsewhere drive A's, 360K.

    DOS2DISK=... DOS2SYS=... DOS2TOOLS=... python3 -u probes/dos/toolfuzz_probe.py chkdsk|undel [--on ST] [--seeds 1-24]
        [--ours-only]
"""
import os
import random
import struct
import sys

import disk_damage as DD
import dos2_lib as L
import session2_probe as S2

SAID = ["First cluster number is invalid", "Contains invalid cluster", "file size adjusted", "converted to file",
        "sub-directory corrected", "lost cluster", "Is cross linked"]
RUNS = ["T:CHKDSK <ANS.TXT", "T:CHKDSK /F <ANS.TXT", "T:CHKDSK <ANS.TXT"]


def damage(seed):
    r = random.Random(seed)
    files, out = [], ["file ANS.TXT=\"" + "Y\\r\\n" * 4 + "\""]
    dirs = [""]
    for i in range(r.randint(1, 4)):
        up = r.choice(dirs)
        d = (up + "\\" if up else "") + f"D{i}"
        out.append(f"dir {d}")
        dirs.append(d)
    for i in range(r.randint(4, 9)):
        up = r.choice(dirs)
        n = r.randint(1, 6)
        f = (up + "\\" if up else "") + f"F{i}.BIN"
        out.append(f"big {f} {n}")
        files.append((f, n))
    out += [f"lost {r.randint(1, 5)}" for _ in range(r.randint(0, 3))]
    top = {}
    for _ in range(r.randint(1, 7)):
        f, n = r.choice(files)
        if f in top:                                 # its chain is no longer what the +n below count on
            continue
        top[f] = 1
        g, m = r.choice(files)
        a, b = r.randrange(n), r.randrange(m)
        kind = r.randrange(9)
        if kind == 0:
            out.append(f"fat {f}+{a} {r.choice(['0', 'bad', '1', '900', '3000', 'end'])}")
        elif kind == 1 and g != f and g not in top:
            out.append(f"fat {f}+{a} {g}+{b}")
        elif kind == 2:
            out.append(f"size {f} {r.choice([0, 1, 1024, 1025, 5000, 200000, 70000000])}")
        elif kind == 3:
            out.append(f"start {f} {r.choice(['0', '1', '340', '900', '65535'])}")
        elif kind == 4:
            out.append(f"fat {f}+{a} {f}+0")
        elif kind == 5:
            out.append(f"fat free+{r.randint(5, 60)} {r.choice(['free+2', 'free+70', '900', 'bad', 'end', f + '+0'])}")
        elif kind == 6 and len(dirs) > 1:
            d = r.choice(dirs[1:])
            out.append(r.choice([f"data {d} 58 0700", f"data {d} 26 0700", f"data {d} 0 41", f"start {d} 900"]))
        elif kind == 7:
            out.append(f"fat2 {f}+{a} 0")
        elif kind == 8 and len(dirs) > 1:
            out.append(f"start {f} {r.choice(dirs[1:])}")
    order = {"start": 2, "fat": 1, "data": 1}        # what needs a path or a chain to be whole goes first
    img, use = bytearray(L.emptied(L.disk())), []
    for line in sorted(out, key=lambda x: order.get(x.split(" ")[0], 0)):
        try:                                         # a path or a chain that an earlier line broke: that line is left out
            DD.apply(img, [line])
            use.append(line)
        except (StopIteration, IndexError):
            pass
    return use


def sound(before, after):
    """what is wrong with a disk that CHKDSK /F has done, seen from here"""
    a, b, bad = DD.Disk(bytearray(before)), DD.Disk(bytearray(after)), []
    users, files, dirs = {}, [], set()

    def walk(slots, path, seen):
        for o in slots:
            e = b.b[o:o + 32]
            if e[0] == 0:
                break
            if e[0] in (0xE5, 0x2E) or e[11] & 8:
                continue
            name = path + e[0:11].decode("latin-1")
            c, size = struct.unpack_from("<H", e, 26)[0], struct.unpack_from("<I", e, 28)[0]
            if c and not 2 <= c <= b.max:
                bad.append(f"{name}: starts at {c}")
                continue
            ch = b.chain(c) if c else []
            if ch and b.get(ch[-1]) < 0xFF8 and not (b.get(ch[-1]) in ch):
                bad.append(f"{name}: its chain ends in {b.get(ch[-1]):03X}")
            for k in ch:
                users[k] = users.get(k, 0) + 1 + (b.get(ch[-1]) in ch)
            if e[11] & 0x10:
                dirs.update(ch)
                if c not in seen:
                    walk([b.at(k) + i for k in ch for i in range(0, b.clus, 32)], name + "\\", seen | {c})
            else:
                files.append((name, ch, size))

    walk(b.slots(""), "", set())
    for name, ch, size in files:
        if all(users[k] == 1 for k in ch) and -(-size // b.clus) != len(ch):
            bad.append(f"{name}: {size} bytes in {len(ch)} clusters")
    lost = [c for c in range(2, b.max + 1) if b.get(c) not in (0, 0xFF7) and c not in users]
    full = all(b.b[o] not in (0, 0xE5) for o in b.slots(""))
    if lost and not full:
        bad.append(f"lost clusters: {lost}")
    if any(b.get(c) != b.get(c, 1) for c in range(b.max + 1)):
        bad.append("the two FATs differ")
    changed = [c for c in range(2, b.max + 1) if a.b[a.at(c):a.at(c) + a.clus] != b.b[b.at(c):b.at(c) + b.clus]]
    was_dir = [c for c in changed if a.b[a.at(c)] != 0x2E and c not in dirs]
    if was_dir:
        bad.append(f"the contents of clusters {was_dir} changed")
    return bad


def deletes(seed):
    """UNDEL: a disk of our files, and commands that delete, write and remove at random; (damage lines, steps)"""
    r = random.Random(seed)
    lines = [l for l in damage(seed) if l.split(" ")[0] in ("dir", "big")]
    dirs = [l.split(" ")[1] for l in lines if l.startswith("dir")]
    files = [l.split(" ")[1] for l in lines if l.startswith("big")]
    if r.random() < 0.3:
        lines += [f"fat2 {r.choice(files)}+0 {r.choice(['0', 'bad', '900', 'end', files[0] + '+0'])}"]
    steps, gone = [], []
    for i in range(r.randint(3, 8)):
        k = r.randrange(6)
        if k <= 3 and files:
            f = files.pop(r.randrange(len(files)))
            gone.append(f)
            steps.append(f"T:DEL {f}")
        elif k == 4 and files:
            steps.append(f"T:COPY {r.choice(files)} {r.choice(gone + [f'N{i}.BIN'])}")
        elif k == 5:
            d = r.choice(dirs)
            steps += [f"T:DEL {d}\\*.BIN", f"T:RD {d}"]
            gone += [f for f in files if f.startswith(d + "\\")]
            files = [f for f in files if not f.startswith(d + "\\")]
    steps += ["T:UNDEL"] + [f"T:UNDEL {d}" for d in dirs] + ["T:UNDEL", "T:DIR"]
    return lines, steps


def restored(before, after):
    """what is wrong with a disk after UNDEL: a cluster in two files; a file from before with another size or contents"""
    a, b, bad = DD.Disk(bytearray(before)), DD.Disk(bytearray(after)), []

    def tree(d):
        out, todo, seen = {}, [("", d.slots(""))], set()
        while todo:
            path, slots = todo.pop()
            for o in slots:
                e = d.b[o:o + 32]
                if e[0] == 0:
                    break
                if e[0] in (0xE5, 0x2E) or e[11] & 8:
                    continue
                c, size = struct.unpack_from("<H", e, 26)[0], struct.unpack_from("<I", e, 28)[0]
                ch = d.chain(c) if c else []
                name = path + e[0:11].decode("latin-1")
                if e[11] & 0x10 and c not in seen:
                    seen.add(c)
                    todo.append((name + "\\", [d.at(k) + i for k in ch for i in range(0, d.clus, 32)]))
                out[name] = (e[11] & 0x10, ch, size, b"".join(bytes(d.b[d.at(k):d.at(k) + d.clus]) for k in ch)[:size])
        return out

    ta, tb = tree(a), tree(b)
    used = [c for _, ch, _, _ in tb.values() for c in ch]
    if len(used) != len(set(used)):
        bad.append(f"clusters in two files: {sorted({c for c in used if used.count(c) > 1})}")
    if any(b.get(c) == 0 for c in used):
        bad.append("a file has free clusters")
    whole = {(ch[0], len(ch)): (n, size, data) for n, (d, ch, size, data) in ta.items() if ch and not d}
    back = 0
    for n, (d, ch, size, data) in tb.items():
        if not d and ch and (ch[0], len(ch)) in whole and n == whole[ch[0], len(ch)][0]:
            back += 1
            if whole[ch[0], len(ch)][1:] != (size, data):
                bad.append(f"{n}: not what it was")
    return bad, back


def main():
    a = sys.argv[1:]
    undel = "undel" in a
    k = a[a.index("--on") + 1] if "--on" in a else "ST"
    lo, hi = map(int, (a[a.index("--seeds") + 1] if "--seeds" in a else "1-24").split("-"))
    onb = k in L.TWO_DRIVES
    tool = "UNDEL.COM" if undel else "CHKDSK.COM"
    sub = os.environ.pop("DOS2SUBJECT", None) or L.ours(tool)

    def job(s, t, upto=None):
        lines, steps = deletes(s) if undel else (damage(s), RUNS)
        if onb and undel:
            lines, steps = ["id 01020304"] + lines, [f"T:COPY A:{tool} B:", "T:B:"] + steps
        elif onb:                                    # the answers from A:, the damage on B:
            steps = [x.replace("CHKDSK", "CHKDSK B:") for x in steps]
        ans = ['file ANS.TXT="' + "Y\\r\\n" * 4 + '"']
        return {"name": f"fz{s}{t}", "lines": [], "files": [], "filesb": [], "tools": [tool], "other": [], "on": None,
                "damage": ans if onb else lines, "damageb": lines if onb else [], "steps": ["T:MODE 80"] + steps[:upto]}

    seeds = range(lo, hi + 1)

    def run(jobs):
        with L.ThreadPoolExecutor(8) as ex:
            return dict(zip([j["name"] for j in jobs], ex.map(lambda j: S2.session(j, k)[0], jobs)))

    def disk(s, t):
        return open(L.probe_tmp.tmp(f"s2_fz{s}{t}_{k}.dsk") + ("_b" if onb else ""), "rb").read()

    def fresh(s):
        if not onb:
            return open(L.probe_tmp.tmp(f"s2_fz{s}u_{k}.dsk.fresh"), "rb").read()
        img = S2.SP.empty_disk()
        DD.apply(img, job(s, "u")["damageb"])
        return bytes(img)

    ref = {} if "--ours-only" in a else run([job(s, "o") for s in seeds])
    os.environ["DOS2SUBJECT"] = sub
    our = run([job(s, "u") for s in seeds] + ([] if undel else [job(s, "n", 1) for s in seeds]))
    nbad = before = count = 0
    kinds = set()
    for s in seeds:
        new, mine = fresh(s), our[f"fz{s}u"]
        text = "".join(mine["stream"])
        lines = job(s, "u")["damageb" if onb else "damage"]
        if any(x["timeout"] for x in mine["steps"]):
            why = ["a step did not end"]
        elif undel:
            why, n = restored(new, disk(s, "u"))
            count += n
        else:
            why = sound(new, disk(s, "u"))
            before += bool(sound(new, new))
            kinds.update(w for w in SAID if w in text)
            if disk(s, "n") != new:
                why.append("CHKDSK without /F wrote")
        note = ""
        if ref:
            w = S2.difference(ref[f"fz{s}o"], mine)
            if w and any("70000000" in l for l in lines):
                note = " (other than the original, whose new size for a file of 64 MB or more is wrong)"
            elif w:
                why.append("not as the original: " + w)
        nbad += bool(why)
        print(f"seed {s} {k}: " + ("; ".join(why)[:700] + "\n     " + ", ".join(lines) if why else "good" + note))
    print(f"-- {len(seeds) - nbad} of {len(seeds)} good; " + (
        f"{count} files stand there as they were" if undel else
        f"the same check on the disks before CHKDSK finds {before} of them bad; {len(kinds)} of {len(SAID)} kinds of report came"))
    return nbad > 0


if __name__ == "__main__":
    sys.exit(main())
