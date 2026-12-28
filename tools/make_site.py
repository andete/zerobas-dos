#!/usr/bin/env python3
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
"""make_site -- the website, from the same markdown pages as in the repository (needs pandoc).

    python3 tools/make_site.py [--out build/site]      (make site)

NAV names every page of the site, in the order of its menu; README.md is the home page. A link to a page of the site
becomes a link to its .html; a link to any other file of the repository (evidence, sources, work notes) goes to GitHub.
A page's "For implementers" part is folded. The build fails on a link to a page or #section that is not there, and on
a file under docs/command, docs/command2 or docs/interface that NAV forgets.
"""
import html
import os
import re
import shutil
import subprocess
import sys
from concurrent.futures import ThreadPoolExecutor

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
GITHUB = "https://github.com/andete/zerobas-dos"
C1, C2, IF = "docs/command/", "docs/command2/", "docs/interface/"
NAV = [
    ("", [("README.md", "Home")]),
    ("MSX-DOS 1", [(C1 + "README.md", "All commands"), (C1 + "command-line.md", "The command line"),
                   (C1 + "batch.md", "Batch files"), (C1 + "messages.md", "Messages"), (C1 + "BASIC.md", "BASIC"),
                   (C1 + "COPY.md", "COPY"), (C1 + "DATE.md", "DATE"), (C1 + "DEL.md", "DEL, ERASE"), (C1 + "DIR.md", "DIR"),
                   (C1 + "FORMAT.md", "FORMAT"), (C1 + "MODE.md", "MODE"), (C1 + "PAUSE_REM.md", "PAUSE, REM"),
                   (C1 + "REN.md", "REN, RENAME"), (C1 + "TIME.md", "TIME"), (C1 + "TYPE.md", "TYPE"),
                   (C1 + "VERIFY.md", "VERIFY")]),
    ("MSX-DOS 2", [(C2 + "README.md", "All commands"), (C2 + "command-line.md", "The command line and errors"),
                   (C2 + "files.md", "Files"), (C2 + "directories.md", "Directories"), (C2 + "system.md", "Disk and system"),
                   (C2 + "environment.md", "Settings"), (C2 + "batch.md", "Batch files, redirection"),
                   (C2 + "utilities.md", "The separate programs")]),
    ("For programmers", [(IF + "README.md", "MSX-DOS 1: overview"), (IF + "program-environment.md", "What a program gets"),
                         (IF + "boot-in.md", "The start"), (IF + "rom-surface.md", "The disk ROM"),
                         (IF + "shell.md", "MSXDOS.SYS and COMMAND.COM"), (IF + "dos2.md", "MSX-DOS 2")]),
    ("How it is made", [("docs/testing.md", "Testing"), ("docs/machines.md", "Machines tested"),
                        ("docs/build-design.md", "MSX-DOS 1 files"), ("docs/dos2-build.md", "MSXDOS2.SYS"),
                        ("docs/command2-build.md", "COMMAND2.COM"), ("docs/tools2-build.md", "The MSX-DOS 2 tools")]),
]
PAGES = [p for _, group in NAV for p, _ in group]


PICTURES = {}       # a page's pictures: file in the repository -> file on the site (convert fills it)


def out_name(src):
    if src == "README.md":
        return "index.html"
    d, b = os.path.split(src[len("docs/"):])
    return os.path.join(d, "index.html" if b == "README.md" else b[:-3] + ".html")


def rel(target, page):
    return os.path.relpath(target, os.path.dirname(out_name(page)) or ".")


def nav(page):
    rows = [f'<a class="brand" href="{rel("index.html", page)}">zerobas-dos</a>']
    for title, group in NAV:
        rows.append((f"<h2>{html.escape(title)}</h2>" if title else "") + "<ul>")
        for p, label in group:
            here = ' aria-current="page"' if p == page else ""
            rows.append(f'<li><a href="{rel(out_name(p), page)}"{here}>{html.escape(label)}</a></li>')
        rows.append("</ul>")
    return '<nav class="side" aria-label="Pages">' + "\n".join(rows) + "</nav>"


def link(href, page):
    """a link as written in the markdown page -> as it is on the site"""
    if re.match(r"[a-z]+:", href) or href.startswith("#"):
        return href
    path, _, anchor = href.partition("#")
    path, _, line = path.partition(":")
    full = os.path.normpath(os.path.join(os.path.dirname(page), path))
    if full in PAGES:
        return rel(out_name(full), page) + (f"#{anchor}" if anchor else "")
    kind = "tree" if os.path.isdir(os.path.join(ROOT, full)) else "blob"
    if not os.path.exists(os.path.join(ROOT, full)):
        raise SystemExit(f"{page}: link to {href}: no such file")
    return f"{GITHUB}/{kind}/main/{full}" + (f"#{anchor}" if anchor else f"#L{line}" if line else "")


def convert(page):
    text = open(os.path.join(ROOT, page), encoding="utf-8").read()
    text = re.sub(r"<!-- github only -->.*?<!-- /github only -->", "", text, flags=re.S)    # e.g. the link to this site; not at the start of a line: GitHub would take it for HTML
    text = re.sub(r"\A<!--.*?-->\s*", "", text, flags=re.S)
    title = re.sub(r"[`*]", "", re.search(r"^# (.*)$", text, flags=re.M).group(1))
    body = subprocess.run(["pandoc", "-f", "gfm+gfm_auto_identifiers-tex_math_dollars", "-t", "html", "--wrap=none", "--no-highlight"],
                          input=text, capture_output=True, text=True, check=True).stdout
    body = re.sub(r"<colgroup>.*?</colgroup>", "", body, flags=re.S)
    body = re.sub(r'(<a href=")([^"]*)(")', lambda m: m[1] + html.escape(link(html.unescape(m[2]), page)) + m[3], body)
    for src in re.findall(r'<img [^>]*?src="([^":]+)"', body):        # a picture beside its page: copied beside it (main)
        PICTURES[os.path.normpath(os.path.join(os.path.dirname(page), src))] = os.path.normpath(os.path.join(os.path.dirname(out_name(page)), src))
    body = body.replace("<table>", '<div class="table"><table>').replace("</table>", "</table></div>")
    m = re.search(r'<h2 id="for-implementers">', body)
    if m:
        body = (body[:m.start()] + '<details class="impl"><summary>For implementers: measurements and details</summary>\n'
                + body[m.start():] + "</details>\n")
    menu = nav(page)
    name = "zerobas-dos" if page == "README.md" else f"{title} | zerobas-dos"
    return f"""<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>{html.escape(name)}</title>
<meta name="description" content="zerobas-dos: open-source MSX-DOS 1 and MSX-DOS 2 for MSX computers">
<link rel="stylesheet" href="{rel("style.css", page)}">
</head>
<body>
<a class="skip" href="#content">Skip to the text</a>
<details class="menu"><summary>zerobas-dos: all pages</summary>{menu}</details>
{menu}
<main id="content">
{body}
<footer><a href="{GITHUB}/blob/main/{page}">This page on GitHub</a>. Something wrong or unclear? <a href="{GITHUB}/issues">Tell us</a>.</footer>
</main>
<script>
function openHash() {{ var e = location.hash && document.getElementById(decodeURIComponent(location.hash.slice(1)));
  var d = e && e.closest("details.impl"); if (d) {{ d.open = true; e.scrollIntoView(); }} }}
addEventListener("hashchange", openHash); openHash();
</script>
</body>
</html>
"""


def check(out):
    """every link inside the site leads to a page and a #section that are there"""
    ids, bad = {}, []
    for p in PAGES:
        ids[out_name(p)] = set(re.findall(r'\bid="([^"]+)"', open(os.path.join(out, out_name(p)), encoding="utf-8").read()))
    for p in PAGES:
        o = out_name(p)
        for h in re.findall(r'<a [^>]*?href="([^"]*)"', open(os.path.join(out, o), encoding="utf-8").read()):
            h = html.unescape(h)
            if re.match(r"[a-z]+:", h):
                continue
            path, _, anchor = h.partition("#")
            to = os.path.normpath(os.path.join(os.path.dirname(o), path)) if path else o
            if to not in ids or (anchor and anchor not in ids[to]):
                bad.append(f"{p}: {h}")
    return bad


def main(argv):
    out = os.path.join(ROOT, argv[argv.index("--out") + 1] if "--out" in argv else "build/site")
    missing = [d + f for d in (C1, C2, IF) for f in sorted(os.listdir(os.path.join(ROOT, d)))
               if f.endswith(".md") and d + f not in PAGES]
    if missing:
        print("FAIL  not in NAV: " + ", ".join(missing))
        return 1
    shutil.rmtree(out, ignore_errors=True)
    with ThreadPoolExecutor(6) as ex:
        for page, text in zip(PAGES, ex.map(convert, PAGES)):
            f = os.path.join(out, out_name(page))
            os.makedirs(os.path.dirname(f), exist_ok=True)
            open(f, "w", encoding="utf-8").write(text)
    shutil.copy(os.path.join(ROOT, "site", "style.css"), out)
    for src, dst in PICTURES.items():             # a missing one stops the build
        shutil.copy(os.path.join(ROOT, src), os.path.join(out, dst))
    bad = check(out)
    print("\n".join(bad))
    print(f"{'FAIL' if bad else 'PASS'}  site: {len(PAGES)} pages in {os.path.relpath(out, ROOT)}, {len(bad)} broken links")
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
