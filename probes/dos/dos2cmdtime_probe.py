#!/usr/bin/env python3
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
"""dos2cmdtime_probe -- D-DOS2CMD: how fast COMMAND2.COM is, ours ($DOS2SUBJECT, a folder; default: ours alone, on the
original MSXDOS2.SYS) next to the original. Each command line is typed at the prompt; its time is from the last key's
echo to the next prompt, by the machine's own clock.

    DOS2DISK=... DOS2SYS=... python3 -u probes/dos/dos2cmdtime_probe.py [C20 ST GT]
"""
import os
import re
import sys

import dos2_lib as L
import session_probe as SP

FILT = bytes.fromhex("11008021010006000E48CD0500B7C011008021010006010E49CD0500C30001")
HELLO = bytes.fromhex("1109010E09CD0500C948454c4c4f2052414e0d0a24")
FILL = bytes.fromhex("2100013600237CFED020F8C9")                    # writes $0100 up to $D000: the shell loads its file again
BIG = bytes(range(256)) * 80                                          # 20 KB
TEXT = b"".join(b"line %03d of a text that is typed\r\n" % i for i in range(60))
LINES = ["MODE 80", "VER", "SET X=1", "SET", "DIR", "HELLO", "HELLO", "ECHO x >E.TXT", "ECHO x | FILT", "B", "TYPE T.TXT", "MD SUB",
         "COPY BIG.BIN BIG2.BIN", "COPY *.* SUB", "DIR SUB", "DEL SUB\\*.TXT", "REN BIG2.BIN B3.BIN", "CONCAT T.TXT + T.TXT T2.TXT", "COMMAND2", "SET Y=1", "EXIT", "COMMAND2 ECHO x", "FILL", "VER"]


def main():
    keys = sys.argv[1:] or list(L.REFERENCES)
    ours = os.environ.pop("DOS2SUBJECT", None)
    ours = ours or L.ours("COMMAND2.COM")
    files = [("FILT", "COM", FILT), ("HELLO", "COM", HELLO), ("FILL", "COM", FILL), ("BIG", "BIN", BIG), ("T", "TXT", TEXT),
             ("B", "BAT", b"ECHO one\r\nECHO two\r\nHELLO\r\nREM\r\nECHO three\r\n")]
    img = {}
    for who in ("original", "ours"):
        os.environ.pop("DOS2SUBJECT", None)
        if who == "ours":
            os.environ["DOS2SUBJECT"] = ours
        img[who] = L.make_disk(files=files, original=("MSXDOS2.SYS", "COMMAND2.COM"))
    jobs = [(k, w) for k in keys for w in img]

    def one(j):
        k, who = j
        # a line is typed when the prompt was the last thing printed: A> and the cursor's ESC x 4
        lines = " ".join("{%s}" % l.replace("\\", "\\\\") for l in LINES)
        tcl = "\n".join([SP.calls_tcl("{OUT}", dos2=True), "rename clsay clsay0", "set ::last {}; set ::n 0",
                         "proc clsay {m} { regexp {CHPUT A=(..)} $m -> c; if {[info exists c]} { set ::last [string range $::last$c end-9 end] }; clsay0 $m }", "set ::lines [list %s]" % lines,
                         "proc watch {} {",
                         "  if {$::last eq {413E1B7834}} {", "    set ::last {}",
                         "    if {$::n >= [llength $::lines]} { exit }",
                         "    set l [lindex $::lines $::n]; incr ::n; clsay \"LINE $::n\"; type \"$l\\r\" }",
                         "  after time 0.5 watch }", "after time 12 watch", ""])
        return L.run(k, img[who], tcl, f"dos2cmdtime_{who}", wall=60)

    with L.ThreadPoolExecutor(6) as ex:
        res = dict(zip(jobs, ex.map(one, jobs)))
    for k in keys:
        t = {}
        for who in img:
            ls, said = res[k, who]
            t[who] = times(ls)
            if len(t[who]) < len(LINES):
                print(f"{k} {who}: only {len(t[who])} of {len(LINES)} lines measured: {said[-300:]}")
        print(f"{k}: " + "; ".join(f"{l} {t['original'].get(i, 0):.2f} {t['ours'].get(i, 0):.2f}" for i, l in enumerate(LINES)))
        print(f"{k} sum: original {sum(t['original'].values()):.1f} s, ours {sum(t['ours'].values()):.1f} s")


def times(ls):
    """per line: from the CR's echo to the last character printed before the next line is typed"""
    out, n, start, last = {}, -1, None, None
    for l in ls:
        if not l.startswith("CL "):
            continue
        at = float(re.search(r"t=([\d.]+)", l).group(1))
        m = re.search(r"LINE (\d+)$", l)
        if m:
            if n >= 0 and start is not None:
                out[n] = last - start
            n, start = int(m.group(1)) - 1, None
            continue
        c = SP.stream_char(l)
        if c == "{0D}" and start is None:
            start = at
        last = at
    if n >= 0 and start is not None:
        out[n] = last - start
    return out


if __name__ == "__main__":
    main()
