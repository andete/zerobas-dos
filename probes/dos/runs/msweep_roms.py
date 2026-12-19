#!/usr/bin/env python3
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
"""D-MSWEEP, step 1: which openMSX machines with a disk drive can run here.

For every machine config with a disk drive (a <drives> element) among openMSX's bundled machines (the user's share
holds zerobas's and C-BIOS's development builds: not real machines), turbo R, non-MSX machines, openMSX's test and
"Boosted" configs and the generic names that are links to another config (msx1, msx2, ...) left out: its type, the
FDC element holding the drives and their count, whether it has a clock chip (<RTC>), a memory mapper, whether
openMSX starts it (system ROMs present), and every ROM it names that is not in the system-ROM folders (matched by
the sha1s or the file names the config lists, as openMSX finds them: the files are hashed, never read as code). The start: `-machine X`, renderer none, exit
after 1 emulated second; a refusal names the missing file on stderr. Nothing is booted from a disk; no ROM byte is
read by us (openMSX resolves its own ROM files by name and sha1).

    python3 -u probes/dos/runs/msweep_roms.py            # table on stdout; machines.json for the next step
Output as committed: evidence/msweep_roms_20261219.out
"""
import gzip
import hashlib
import json
import os
import re
import subprocess
import sys

REPO = os.path.dirname(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))))
sys.path.insert(0, os.path.join(REPO, "probes", "lib"))
sys.path.insert(0, os.path.join(REPO, "probes", "dos"))
sys.path.insert(0, os.path.join(REPO, "tools"))
import omsx_preflight  # noqa: E402
import openmsx_paths  # noqa: E402  (tools/)
import probe_tmp  # noqa: E402
from absbuf_probe import OMSX  # noqa: E402

COMMENT = re.compile(r"<!--.*?-->", re.S)
NOT_REAL = re.compile(r"^(Acid\d|Boosted_)")                       # openMSX's test and custom configs
OURS = re.compile(r"^(CBDOS_|ZBDOS_|C-BIOS_.*REPACK|National_CF-3300_ZEROBAS)")   # machines built by zerobas / us


def configs():
    dirs = [os.path.join(s, "machines") for s in openmsx_paths.SHARE_CANDIDATES if s]
    seen = {}
    for d in dirs:
        if not os.path.isdir(d):
            continue
        for f in sorted(os.listdir(d)):
            if f.endswith(".xml") and f[:-4] not in seen and not os.path.islink(os.path.join(d, f)):
                seen[f[:-4]] = os.path.join(d, f)
        if seen:                                              # the first share found is the bundled set
            break
    return seen


def traits(path):
    t = COMMENT.sub("", open(path, errors="replace").read())
    if "<drives>" not in t:
        return None
    typ = (re.search(r"<type>\s*(MSX[^<]*?)\s*</type>", t) or re.search(r"(x)", "x")).group(1)
    fdcs, drives = [], 0
    for m in re.finditer(r"<drives>\s*(\d+)\s*</drives>", t):
        drives += int(m.group(1))
        tags = re.findall(r"<([A-Za-z][\w-]*)\s+id=\"[^\"]*\"[^>/]*>", t[:m.start()])
        fdcs.append(tags[-1] if tags else "?")
    return {"type": typ, "fdc": "+".join(fdcs), "drives": drives, "clock": "<RTC" in t,
            "single_sided": "<singlesided" in t.lower(),
            "mapper": "MemoryMapper" in t, "xml": path}


def rom_hashes():
    """sha1 -> file, for every file in the system-ROM folders openMSX searches (its user share first)"""
    roots = [os.path.join(openmsx_paths.find_user_share(), "systemroms")]
    roots += [os.path.join(s, "systemroms") for s in openmsx_paths.SHARE_CANDIDATES if s]
    have = {}
    for r in roots:
        for dp, _, fs in os.walk(r):
            for f in fs:
                fp = os.path.join(dp, f)
                data = open(fp, "rb").read()
                if f.endswith(".gz"):                        # openMSX unpacks .gz before it hashes
                    data, f = gzip.decompress(data), f[:-3]
                have.setdefault(hashlib.sha1(data).hexdigest(), fp)
                have.setdefault("name:" + f.lower(), fp)     # openMSX also takes a file by name, another sha1 or not
    return have


def missing_roms(path, have):
    """(device id, first filename, sha1) of every <rom> block with none of its sha1s and none of its filenames present"""
    t = COMMENT.sub("", open(path, errors="replace").read())
    out = []
    for m in re.finditer(r"<rom>(.*?)</rom>", t, re.S):
        sha = re.findall(r"<sha1>\s*([0-9a-fA-F]{40})\s*</sha1>", m.group(1))
        fn = re.findall(r"<filename>\s*(.*?)\s*</filename>", m.group(1))
        if any("name:" + os.path.basename(f).lower() in have for f in fn):
            continue
        if sha and not any(h.lower() in have for h in sha):
            ids = re.findall(r"id=\"([^\"]*)\"", t[:m.start()])
            out.append((ids[-1] if ids else "?", fn[0] if fn else "?", sha[0].lower()))
    return out


def starts(name):
    try:
        cmd = omsx_preflight.guarded([OMSX, "-machine", name, "-command",
                                      "set renderer none; set sound_driver null", "-command", "after time 1 exit"])
    except SystemExit:
        return "REFUSED", "preflight: a file the config names is missing"
    try:
        p = subprocess.run(cmd, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, timeout=60)
    except subprocess.TimeoutExpired:
        return "TIMEOUT", ""
    out = p.stdout.strip()
    missing = re.findall(r"[Cc]ouldn't find ROM file[^\n]*|[Nn]o such file[^\n]*|[Ee]rror[^\n]*", out)
    return ("OK" if p.returncode == 0 and not missing else "REFUSED"), (missing[0] if missing else out[-160:])


def main():
    rows, have = [], rom_hashes()
    for name, path in configs().items():
        tr = traits(path)
        if not tr or tr["type"] not in ("MSX", "MSX2", "MSX2+") or OURS.match(name) or NOT_REAL.match(name):
            continue
        st, why = starts(name)
        tr.update(name=name, start=st, why=why, missing=missing_roms(path, have))
        rows.append(tr)
        print(f"{name:40s} {tr['type']:6s} {tr['fdc']:28s} drives {tr['drives']} clock {int(tr['clock'])} "
              f"mapper {int(tr['mapper'])}{'  single-sided' if tr['single_sided'] else ''}  {st}", flush=True)
        for dev, fn, sha in tr["missing"]:
            print(f"      missing: {dev} ({fn}, sha1 {sha})")
        if st != "OK" and not tr["missing"]:
            print(f"      {why}")
    ok = [r for r in rows if r["start"] == "OK"]
    print(f"\n{len(rows)} machines with a drive; {len(ok)} start here")
    for typ in ("MSX", "MSX2", "MSX2+"):
        print(f"  {typ:6s} {sum(r['type'] == typ for r in rows):3d} with a drive, "
              f"{sum(r['type'] == typ for r in ok):3d} start")
    need = {}
    for r in rows:
        for dev, fn, sha in r["missing"]:
            need.setdefault(sha, (fn, dev, []))[2].append(r["name"])
    print(f"\n{len(need)} distinct ROM files missing; each with the machines that need it:")
    for sha, (fn, dev, ms) in sorted(need.items(), key=lambda kv: (-len(kv[1][2]), kv[1][0])):
        print(f"  {fn:28s} {dev:34s} sha1 {sha}  {len(ms)}: {' '.join(ms)}")
    out = os.path.join(probe_tmp.ROOT, "msweep")
    os.makedirs(out, exist_ok=True)
    json.dump(rows, open(os.path.join(out, "machines.json"), "w"), indent=1)


if __name__ == "__main__":
    main()
