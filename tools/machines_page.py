#!/usr/bin/env python3
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
"""machines_page -- docs/machines.md from the machine sweep's evidence (D-MSWEEP).

    python3 tools/machines_page.py            # writes docs/machines.md
    python3 tools/machines_page.py --check    # exit 1 if docs/machines.md is not what the evidence gives

Reads the newest evidence/msweep_roms_*.out (every openMSX machine with a drive: its traits, whether it starts
here, the ROM files it lacks) and every evidence/msweep_run_*.out (per machine and smoke script: compare_recorded's
verdict of our pair against Microsoft's on that machine). Each difference is sorted by the rules in KIND; one no
rule sorts is printed as "unsorted" and fails --check, so a new kind of difference cannot slip into the page
unread.
"""
import glob
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PAGE = os.path.join(ROOT, "docs", "machines.md")
REFS = {"National_CF-3300": "CF", "Philips_NMS_8250": "M2", "Philips_NMS_8255": "M5"}

# machines the sweep could not judge, and why (seen in the run's screens)
NOT_JUDGED = {
    "National_FS-4600F": "boots into its built-in word processor menu; DIP switches skip it, and openMSX does not "
                         "emulate them ([machines_bootkey](../evidence/machines_bootkey_20261219.out))",
    "National_FS-4700F": "boots into its built-in word processor menu; DIP switches skip it, and openMSX does not "
                         "emulate them ([machines_bootkey](../evidence/machines_bootkey_20261219.out))",
}

# swept with a key held from power-on (msweep_run.py BOOTKEYS)
BOOTKEY_NOTE = {"Panasonic_FS-A1F": "DEL held at power-on skips its A1 Cockpit software"}

EJECT = ("FOPEN right after the disk is taken out answers \"not found\", no \"Not ready\" question: the script "
         "waits for one")

# a script that does not fit a machine because of what the machine itself does (seen in Microsoft's run)
MACHINE_OWN = {
    ("Philips_VG_8235-20", "cmd_progenv"): "FOPEN right after the disk is taken out answers \"not found\", no "
                                           "\"Not ready\" question: the script waits for one",
    ("Philips_VG_8235-00", "cmd_progenv"): EJECT,
    ("Philips_VG_8235-19", "cmd_progenv"): EJECT,
    ("Sanyo_MPC-25FS", "cmd_progenv"): EJECT,
    ("Sanyo_MPC-25FD", "cmd_open_wp"): "its disk ROM's FORMAT takes longer than the step's 60 s wait",
    ("Sony_HB-701FD", "cmd_progenv"): "FOPEN right after the disk is taken out answers \"not found\", no "
                                      "\"Not ready\" question: the script waits for one",
}


def newest(pattern):
    fs = sorted(glob.glob(os.path.join(ROOT, "evidence", pattern)))
    return fs[-1] if fs else None


def machines():
    rows, cur = {}, None
    for ln in open(newest("msweep_roms_*.out"), errors="replace"):
        m = re.match(r"(\S+)\s+(MSX2\+|MSX2|MSX)\s+(\S+)\s+drives (\d) clock (\d) mapper (\d)(\s+single-sided)?\s+(OK|REFUSED|TIMEOUT)", ln)
        if m:
            cur = m.group(1)
            rows[cur] = {"type": m.group(2), "fdc": m.group(3), "drives": int(m.group(4)), "clock": m.group(5) == "1",
                         "mapper": m.group(6) == "1", "ss": bool(m.group(7)), "start": m.group(8), "missing": []}
        elif cur and ln.strip().startswith("missing:"):
            rows[cur]["missing"].append(re.search(r"\(([^()]+?), sha1", ln).group(1))
    return rows


def kind(script, verdict, details, machine=""):
    """the kinds of one script's result on one machine: [(kind, text)]"""
    if (machine, script) in MACHINE_OWN:
        return [("machine", MACHINE_OWN[(machine, script)])]
    if "timeout(s)" in verdict:
        return [("not-run", "Microsoft's own run timed out: the script does not fit the machine")]
    out = []
    bufin = any("BUFIN calls against" in d for d in details)
    for d in details:
        # compare_recorded cuts long lines: the subject's hash may end early -- a prefix of the reference's
        e = re.match(r"effect\s+drive (\S)'s disk: (\S+): reference \((.*?)\) / subject \((.*?)\)?$", d)
        if e:
            a, b = e.group(3).split(", "), e.group(4).split(", ")
            if (len(a) == len(b) == 5 and a[:3] == b[:3] and len(b[4]) > 20 and a[4].startswith(b[4].rstrip("'"))
                    and a[3].isdigit() and b[3].isdigit()):
                t = [(int(x) >> 11) * 3600 + ((int(x) >> 5) & 63) * 60 + (int(x) & 31) * 2 for x in (a[3], b[3])]
                secs = abs(t[0] - t[1])
                out.append(("timing", f"{e.group(2)}'s time stamp {secs} s apart (ours written sooner)"))
                continue
        if script == "cmd_progenv" and re.search(r"information step 29 'S:': reference \('(BREAK|PROMPT)'", d):
            out.append(("timing", "Ctrl-STOP during PROGENV 7's dots: whether BREAK lands is a race"))
            continue
        if script == "cmd_open_wp" and re.search(r"information step 31 'P:': reference \('(BREAK|PROMPT)'", d):
            out.append(("timing", "Ctrl-STOP while the program prints: whether BREAK lands is a race"))
            continue
        m = re.match(r"stream\s+step \d+ 'T:DIR [^']*': line \d+: reference '(.*?)' / subject '(.*?)'$", d)
        if m and re.sub(r"\d\d:\d\d[ap]", "", m.group(1)) == re.sub(r"\d\d:\d\d[ap]", "", m.group(2)):
            out.append(("timing", "a DIR line's time a minute apart: the file was written either side of the minute"))
            continue
        if bufin and (re.search(r"information step [01] .*reference \('PROMPT', 'A'\)", d) or "BUFIN calls against" in d):
            out.append(("harness", "the harness's boot Enter reached one pair's first prompt and not the other's"))
            continue
        out.append(("unsorted", d))
    return out


def runs():
    res, cur = {}, None
    for f in sorted(glob.glob(os.path.join(ROOT, "evidence", "msweep_run_*.out"))):
        for ln in open(f, errors="replace"):
            m = re.match(r"######## (\S+)", ln)
            if m:
                cur = m.group(1)
                res[cur] = {}
                continue
            m = re.match(r"(cmd_\w+|session_\w+) \(\d+ s\): (.*)", ln)
            if cur and m:
                res[cur][m.group(1)] = [m.group(2), []]
                last = m.group(1)
            elif cur and ln.startswith("      ") and res[cur]:
                res[cur][last][1].append(ln.strip())
    return res


def page():
    ms, rs = machines(), runs()
    scripts = []
    for r in rs.values():
        scripts += [s for s in r if s not in scripts]
    L = ["# The machines tested", "",
         "Generated by [machines_page.py](../tools/machines_page.py) from",
         f"[{os.path.basename(newest('msweep_roms_*.out'))}](../evidence/{os.path.basename(newest('msweep_roms_*.out'))})"
         + "".join(f" and [{os.path.basename(f)}](../evidence/{os.path.basename(f)})"
                   for f in sorted(glob.glob(os.path.join(ROOT, "evidence", "msweep_run_*.out")))) + "; do not edit.",
         "",
         "Every openMSX machine with a disk drive that starts here (its system ROMs present) runs a smoke set of recorded",
         "scripts twice: Microsoft's MSXDOS.SYS 1.03 + COMMAND.COM 1.08 first, as that machine's reference, then both our",
         "files on the same disk. [compare_recorded.py](../tools/compare_recorded.py) judges ours against that answer, as",
         "[the recorded tests](../tests/recorded/) do on the four reference machines. A single-sided machine boots from the",
         "360 KB disk of the release. Scripts: " + ", ".join(f"`{s}`" for s in scripts) + ".", "",
         "Kinds of difference: **ours** -- our files behave differently (none found); **timing** -- the same behaviour,",
         "reached sooner or later; **harness** -- the test's own keys landing differently; **machine** -- the machine's",
         "own behaviour, the same under both pairs, keeps a script from running to its end; **not run** -- the script",
         "does not fit the machine, nothing judged.", "",
         "The four reference machines (National CF-3300, Philips VG-8020 + HBD-F1, NMS 8250, NMS 8255) and C-BIOS are",
         "judged by every recorded script instead ([build-design.md](build-design.md)).", "",
         "## Swept", "",
         "| machine | type | FDC | drives | sides | clock | mapper | result |",
         "| --- | --- | --- | --- | --- | --- | --- | --- |"]
    diffs, unsorted = [], 0
    for name in sorted(rs):
        t = ms.get(name, {})
        kinds = {}
        for s, (verdict, det) in rs[name].items():
            for k, txt in kind(s, verdict, det, name):
                kinds.setdefault(k, []).append((s, txt))
        if name in NOT_JUDGED:
            res = f"not judged: {NOT_JUDGED[name]}"
        elif "unsorted" in kinds:
            res = "**unsorted difference**"
        elif "not-run" in kinds:
            res = "not run: " + ", ".join(sorted({s for s, _ in kinds["not-run"]}))
        else:
            extra = [k for k in ("timing", "harness", "machine") if k in kinds]
            extra = ["machine's own" if k == "machine" else k for k in extra]
            res = "agrees" + (f" ({', '.join(extra)} only)" if extra else "")
        if name in BOOTKEY_NOTE:
            res += f"; {BOOTKEY_NOTE[name]}"
        L.append(f"| {name.replace('_', ' ')} | {t.get('type', '?')} | {t.get('fdc', '?')} | {t.get('drives', '?')} | "
                 f"{'1' if t.get('ss') else '2'} | {'yes' if t.get('clock') else 'no'} | "
                 f"{'yes' if t.get('mapper') else 'no'} | {res} |")
        if name not in NOT_JUDGED:
            for k in ("unsorted", "machine", "timing", "harness"):
                for s, txt in kinds.get(k, []):
                    diffs.append((name, s, k, txt))
                    unsorted += k == "unsorted"
    L += ["", "## The differences", "",
          "| machine | script | kind | what |", "| --- | --- | --- | --- |"]
    for name, s, k, txt in diffs:
        L.append(f"| {name.replace('_', ' ')} | `{s}` | {k} | {txt.replace('|', '/')} |")
    if not diffs:
        L.append("| -- | -- | -- | none |")
    nope = sorted((n, t) for n, t in ms.items() if t["start"] != "OK" and n not in rs and n not in REFS)
    L += ["", "## Not swept: openMSX refuses to start them here", "",
          f"{len(nope)} machines, for want of system ROMs (the files openMSX names; a machine with none listed",
          "has a file present under its name but with another checksum). Running `msweep_roms.py` again after adding",
          "ROMs to openMSX's `systemroms` folder, then `msweep_run.py`, adds them here.", "",
          "| machine | type | FDC | drives | missing |", "| --- | --- | --- | --- | --- |"]
    for n, t in nope:
        miss = ", ".join(f"`{x}`" for x in sorted(set(t["missing"]))) or "(a file with another checksum)"
        L.append(f"| {n.replace('_', ' ')} | {t['type']} | {t['fdc']} | {t['drives']} | {miss} |")
    return "\n".join(L) + "\n", unsorted


def main():
    text, unsorted = page()
    if "--check" in sys.argv:
        ok = os.path.exists(PAGE) and open(PAGE).read() == text and not unsorted
        print("PASS  machines page" if ok else "FAIL  machines page: run python3 tools/machines_page.py"
              + (f" ({unsorted} unsorted difference(s))" if unsorted else ""))
        return 0 if ok else 1
    open(PAGE, "w").write(text)
    print(f"{PAGE}: {text.count(chr(10))} lines" + (f", {unsorted} UNSORTED difference(s)" if unsorted else ""))
    return 0


if __name__ == "__main__":
    sys.exit(main())
