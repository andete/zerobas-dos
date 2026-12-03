#!/usr/bin/env python3
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
"""corpus_inventory -- D-P0CORPUS step 1: which images of a disk corpus carry MSX-DOS software.

The corpus is private (zerobas's rules, 2026-12-03): its location comes ONLY from the environment (CORPUS_DIR), and
nothing that names an image, a path or a program goes into the repository. So the output (stdout, which may be
committed) identifies each image by a hash of its bytes and gives counts only; the names go to a private map file
(CORPUS_PRIVATE, default corpus_private_map.json in the probes' temp root, outside the repository), never to stdout.

Per image only the file system is read, through dos_capture.disk_contents: the BPB, the root directory, a SHA-256
per file (no file's bytes are returned). MSXDOS.SYS / COMMAND.COM are compared by hash with the oracle disk's
(Microsoft's 1.03 / 1.08).

    CORPUS_DIR=... python3 -u probes/dos/corpus_inventory.py
"""
import glob
import hashlib
import json
import os
import sys

REPO = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(REPO, "probes", "lib"))
sys.path.insert(0, HERE)
import probe_tmp  # noqa: E402
import dos_capture as DC  # noqa: E402
from absbuf_probe import DOS  # noqa: E402

REFUSE = ("my_disks", "martos_cas")         # not corpus (zerobas's answer, 2026-12-03): never read


def main():
    root = os.environ.get("CORPUS_DIR")
    if not root or not os.path.isdir(root):
        raise SystemExit("set CORPUS_DIR to the corpus directory (never written into the repository)")
    if os.path.basename(os.path.normpath(root)) in REFUSE:
        raise SystemExit("that directory is not a corpus")
    # the temp ROOT itself, not this run's own folder (which is removed at exit): kept until cleaned up by hand
    private = os.environ.get("CORPUS_PRIVATE") or os.path.join(probe_tmp.ROOT, "corpus_private_map.json")
    ref = {e["name"]: e["sha256"] for e in DC.disk_contents(open(DOS, "rb").read())["entries"]
           if e["name"] in ("MSXDOS.SYS", "COMMAND.COM")}
    cand = sorted(p for p in glob.glob(os.path.join(root, "*")) if p.lower().endswith((".dsk", ".di2")))
    paths = [p for p in cand if os.path.isfile(p)]
    skipped = len(cand) - len(paths)               # e.g. a directory whose name ends in .dsk: not read
    rows, pmap = [], {}
    for p in paths:
        img = open(p, "rb").read()
        iid = hashlib.sha256(img).hexdigest()[:10]
        row = {"id": iid, "size": len(img)}
        try:
            dc = DC.disk_contents(img)
            ents = {e["name"]: e for e in dc["entries"]}
            coms = sorted(n for n in ents if n.endswith(".COM") and n != "COMMAND.COM")
            row.update({
                "msxdos": "ref" if ents.get("MSXDOS.SYS", {}).get("sha256") == ref["MSXDOS.SYS"]
                else ("other" if "MSXDOS.SYS" in ents else "-"),
                "command": "ref" if ents.get("COMMAND.COM", {}).get("sha256") == ref["COMMAND.COM"]
                else ("other" if "COMMAND.COM" in ents else "-"),
                "coms": len(coms), "bats": sum(n.endswith(".BAT") for n in ents),
                "autoexec": "AUTOEXEC.BAT" in ents, "files": len(ents)})
            pmap[iid] = {"image": os.path.basename(p), "coms": coms}
        except Exception as ex:                      # not a FAT12 image we can read: counted, not named
            row["unreadable"] = type(ex).__name__
            pmap[iid] = {"image": os.path.basename(p), "unreadable": True}
        rows.append(row)
    json.dump(pmap, open(private, "w"), indent=1)
    os.chmod(private, 0o600)
    dos = [r for r in rows if r.get("msxdos", "-") != "-" or r.get("command", "-") != "-"]
    print(f"corpus: {len(rows)} images ({skipped} more .dsk / .di2 names that are not files, not read); "
          f"{sum('unreadable' in r for r in rows)} unreadable as FAT12")
    print(f"with MSXDOS.SYS or COMMAND.COM: {len(dos)}; with .COM programs besides COMMAND.COM: "
          f"{sum(r.get('coms', 0) > 0 for r in rows)} ({sum(r.get('coms', 0) for r in rows)} programs)")
    print("id          size     MSXDOS.SYS COMMAND.COM .COM .BAT AUTOEXEC.BAT")
    for r in sorted(rows, key=lambda r: (-r.get("coms", -1), r["id"])):
        if "unreadable" in r:
            print(f"{r['id']}  {r['size']:7d}  unreadable ({r['unreadable']})")
        elif r["coms"] or r["msxdos"] != "-" or r["command"] != "-":
            print(f"{r['id']}  {r['size']:7d}  {r['msxdos']:10s} {r['command']:11s} {r['coms']:4d} {r['bats']:4d} "
                  f"{'yes' if r['autoexec'] else '-'}")
    print(f"(images with neither DOS file nor a .COM program: {sum(1 for r in rows if 'unreadable' not in r and not r['coms'] and r['msxdos'] == '-' and r['command'] == '-')}, not listed)")
    print("names: in the private map (CORPUS_PRIVATE), not here", file=sys.stderr)
    print(f"private map: {private}", file=sys.stderr)
    return 0


if __name__ == "__main__":
    sys.exit(main())
