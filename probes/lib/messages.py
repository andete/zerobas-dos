#!/usr/bin/env python3
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
"""messages -- the message catalogue (completeness map C12): every message the references show, as a CLASS.

The exactness levels (spec-plan.md, rulings) make a message's wording presentation: free. What must match is the class
-- which situation produces which message, at which moment, and which keys it then accepts. So each class here has a
pattern for the references' wording (to recognise it in their recorded screens), where it comes from, its arguments,
and the keys it accepts. Our own files will carry a table of their own wording mapped onto the same classes.

    CLASSES        message classes: (name, origin, pattern, keys, what it means)
    NON_MESSAGES   screen rows that are not messages: (kind, pattern)
    classify(row[, wording])  -> ("message", name, match) | ("other", kind, match) | None

Patterns match a row with surrounding blanks and a trailing cursor mark removed. A message the CF-3300 wraps at its
29-column line width is matched by the checker on the joined rows (tools/message_catalogue.py).
"""
import re

# origin: who prints it -- COMMAND.COM, MSXDOS.SYS (its kernel), the disk ROM (its BDOS / error / prompt routines)
CLASSES = [
    # ---- start ----
    ("BANNER_DOS", "MSXDOS.SYS", r"MSX-DOS version (?P<v>\d+\.\d+)", "", "MSXDOS.SYS's banner at a cold start"),
    ("BANNER_COPYRIGHT", "MSXDOS.SYS", r"Copyright (?P<y>\d{4}) by Microsoft", "", "the banner's second line"),
    ("BANNER_COMMAND", "COMMAND.COM", r"COMMAND version (?P<v>\d+\.\d+)", "", "COMMAND.COM's banner at its first start "
     "(and after a reload with $D61A = 0)"),
    # ---- DATE / TIME ----
    ("DATE_CURRENT", "COMMAND.COM", r"Current date is (?P<dow>Sun|Mon|Tue|Wed|Thu|Fri|Sat) +(?P<date>[\d -]+)", "",
     "DATE, and the cold-start date prompt: weekday and date in the machine's format ($F30E) and width"),
    ("DATE_ENTER", "COMMAND.COM", r"Enter new date:(?P<typed>.*)", "a date, or Enter to keep it", "DATE's input prompt"),
    ("DATE_INVALID", "COMMAND.COM", r"Invalid date", "", "a date refused: DATE_ENTER follows"),
    ("TIME_CURRENT", "COMMAND.COM", r"Current time is +(?P<time>\d{1,2}:\d{2}:\d{2}\.\d{2}[ap])", "", "TIME"),
    ("TIME_ENTER", "COMMAND.COM", r"Enter new time:(?P<typed>.*)", "a time, or Enter to keep it", "TIME's input prompt"),
    ("TIME_INVALID", "COMMAND.COM", r"Invalid time", "", "a time refused: TIME_ENTER follows"),
    # ---- commands ----
    ("BAD_COMMAND", "COMMAND.COM", r"Bad command or file name", "", "neither an internal command nor a .COM / .BAT"),
    ("FILE_NOT_FOUND", "COMMAND.COM", r"File not found", "", "no file matches (DIR, TYPE, COPY, DEL; after BASIC NAME, BASIC prints its own)"),
    ("FILES_COPIED", "COMMAND.COM", r"(?P<n>\d+) files? copied", "", "COPY's count"),
    ("COPY_ONTO_ITSELF", "COMMAND.COM", r"File cannot be copied onto it(?:self)?", "",
     "COPY of a file onto itself (COMMAND.COM 1.11; 1.08 copies it: D-CMD111). The CF-3300 wraps \"self\" to the "
     "next row"),
    ("DIR_COUNT", "COMMAND.COM", r"(?P<n>\d+) files?(?: +(?P<free>\d+) bytes free)?", "",
     "DIR's count (and the free bytes on the same line from width 34)"),
    ("DIR_FREE", "COMMAND.COM", r"(?P<free>\d+) bytes fr?e?e?", "", "DIR's free bytes on their own line (width 33 or less)"),
    ("RENAME_ERROR", "COMMAND.COM", r"Rename error", "", "REN: the new name exists or the file is missing"),
    ("INVALID_DRIVE", "COMMAND.COM", r"Invalid drive specification(?P<werr>Write error)?(?: +(?P<n>\d+) files? copied)?", "",
     "a drive that is not there (below SELDSK FFh's count): X: alone, X:PROG, DIR, TYPE, DEL, REN's first name, COPY's "
     "any name (then COPY's count on the same row; the first COPY after COMMAND.COM loads also \"Write error\", from leftover memory: COPY.md)"),
    ("INVALID_PARAMETER", "COMMAND.COM", r"Invalid parameter", "", "MODE outside 1-40 or no number; VERIFY with no or another word than ON / OFF"),
    ("BAD_PARAMETER", "the disk ROM (FORMAT, $4025)", r"Bad parameter", "", "FORMAT: a choice not in the ROM's list"),
    ("DEL_ALL", "COMMAND.COM", r"Are you sure \(Y/N\)\?(?P<key>.*)", "Y deletes, N keeps, other keys ask again",
     "DEL *.*"),
    ("PAUSE", "COMMAND.COM", r"Strike a key when ready(?P<key>.*)", "any key; Ctrl-C in a batch: BATCH_TERMINATE",
     "PAUSE, DIR /P's full screen (FORMAT's own, after its choice, is the disk ROM's)"),
    ("BATCH_TERMINATE", "MSXDOS.SYS (its Ctrl-C handler)", r"Terminate batch file \(Y/N\)\?(?P<key>.*)",
     "Y or y ends, N or n goes on, other keys ask again", "Ctrl-C inside a batch file"),
    ("BREAK", "COMMAND.COM / the BDOS", r"(?P<before>.*?)\^C", "", "Ctrl-C (or CTRL+STOP) taken: the command ends"),
    ("FORMAT_DRIVE", "the disk ROM (FORMAT, $4025)", r"Drive name\? \(A,B\)(?P<key>.*)", "A or B; other letters ask again; Ctrl-C: "
     "FORMAT_ABORTED", "FORMAT's first question"),
    ("FORMAT_DONE", "the disk ROM (FORMAT, $4025)", r"Format complete", "", "FORMAT finished"),
    ("FORMAT_ABORTED", "the disk ROM (FORMAT, $4025)", r"Aborted", "", "Ctrl-C at one of FORMAT's questions"),
    ("FORMAT_CHOICE_ITEM", "the disk ROM", r"\d - .+", "", "the disk ROM's own list of formats (its CHOICE): per ROM"),
    ("FORMAT_CHOICE_PROMPT", "the disk ROM", r"\?(?P<key> ?\d?)", "a digit; Ctrl-C: FORMAT_ABORTED",
     "the list's prompt"),
    # ---- disks: prompts and errors ----
    ("DISK_ERROR", "the disk ROM / MSXDOS.SYS", r"(?P<kind>Not ready|Write protect|Disk|Unsupported media type) error "
     r"(?P<op>reading|writing) drive(?: (?P<drive>[A-H]))?", "", "a disk error; DISK_ERROR_ASK follows, except "
     "\"Unsupported media type\" on the Philips machines (back to the prompt)"),
    ("DISK_ERROR_ASK", "the disk ROM / MSXDOS.SYS", r"Abort, Retry, Ignore\?(?P<key>.*)", "A ends the command or "
     "program, R retries, I goes on (a program's call returns A = FFh); other keys ask again", "after DISK_ERROR"),
    ("SWAP_DISK", "the disk ROM", r"Insert diskette for drive (?P<drive>[A-H]):", "", "a one-drive machine "
     "changing between logical drives A and B; SWAP_KEY follows"),
    ("SWAP_KEY", "the disk ROM", r"and strike a key when ready", "any key", "after SWAP_DISK"),
    ("RELOAD_DISK", "MSXDOS.SYS", r"Insert DOS disk in default drive", "", "COMMAND.COM must be reloaded and is not "
     "on the default drive; RELOAD_KEY follows"),
    ("RELOAD_KEY", "MSXDOS.SYS / COMMAND.COM", r"and strike any key when ready", "any key: try again",
     "after RELOAD_DISK or BATCH_DISK"),
    ("BATCH_DISK", "COMMAND.COM", r"Insert disk with batch file", "", "a batch file is running ($D619) and its disk is "
     "gone; RELOAD_KEY's wording follows"),
]

# Screen rows that are not messages. Order matters: the first match wins.
NON_MESSAGES = [
    ("prompt-echo", r"[A-H]>.*"),                                      # the prompt and what was typed after it
    # file names are upper case (FCB names are upper-cased), so a message in mixed case never passes as a DIR row
    ("dir-row", r"[A-Z0-9$&#!_~'@^.-]{1,8} +[A-Z0-9$&#!_~'@^-]{0,3} +\d+(?: +[\d -]+(?: +[\d: ]+[ap])?)?"),
    ("dir-wide-row", r"[A-Z0-9$&#!_~'@^-]{1,8} +[A-Z0-9$&#!_~'@^-]{1,3}(?: +[A-Z0-9$&#!_~'@^-]{1,8} +"
                     r"[A-Z0-9$&#!_~'@^-]{1,3})?"),                  # DIR /W: one or two NAME EXT pairs
    ("own-file-content", r"(?:HELLO|WORLD|SECOND|ONE|TWO|ON DRIVE B|AB|LINE \d{4} OF THE LONG FIL?E?|A {7}BCE|"
                         r"12345678 {8}9|HI THERE|R|ABC)"),           # our F: files' text, text typed into COPY CON
    ("own-program-output", r"(?:0005|F37D) [0-9A-F]{2} [0-9A-F]{2} [0-9A-F]{4} [0-9A-F]{4} [0-9A-F]{4}|R=[0-9A-F]{0,2}|"
                           r"[WETXS]|XXSS|T|\.+|PROGENV n|"
                           r"[A-Z0-9 ]{1,3}:[0-9A-F]{2}(?: [0-9A-F]{2})*|[A-Z0-9]{1,8} +ATR/[0-9A-F]{2} [0-9A-F]{2}"),
                                                    # PROGENV, TINY, our markers, CONOUT's dots; FCBT (cmd_attrs)
    ("basic-screen", r"MSX BASIC version \d+\.\d+|Copyright 198[36] by Microsoft|\d+ Bytes free|Disk BASIC version "
                     r"\d+\.\d+|Ok|color +auto +goto +list +run|Syntax error|PRINT .*|CALL SYSTEM|BASIC .*|"
                     r"DE7[789]|\d{5}|\S{1,8} *\.\S{0,3}(?: \S{1,8} *\.\S{0,3})?"),   # BASIC's start, our lines, FILES
    ("typed-text", r"DIR(?: T\d\.TXT)?@?|T\d\.TXT|\^Z|[A-Za-z0-9>]|EEK\(&HFC[0-9A-F]{1,2}\)\)|\d?B\)\)|"
                   r"DIR T\d\.TXT|DATE|TIME|x"),                     # template-edit echoes, MODE 1's one-column text
    ("wrap-tail", r"self"),                       # COPY_ONTO_ITSELF's last word, wrapped at the CF-3300's 29 columns
    ("dir-fragment", r"[A-Z0-9$&#!_~'@^ .-]+"),   # last: a DIR row cut short by Ctrl-S / Ctrl-C, upper case only
]

# classes measured outside the recorded sessions, with where
NOT_RECORDED = {"BATCH_DISK": "the cell probe: $D619 = FFh written, then a command ([shell.md](../interface/shell.md))"}

# (?:...)$: the whole pattern must match the whole row -- a bare `$` would anchor only an alternation's last branch
# Rows of screens where one message was written over another, in sessions whose keys arrived mistimed, and of the
# VG-8020 + HBD-F1's FORMAT screen redrawn at another width (cmd_format, cmd_format2, session_reload): exact rows,
# each a fragment of a catalogued message, kept as known rather than widening a rule to swallow them; and C-BIOS 0.34's
# session_reload screen caught while the second reload prompt was being printed (tests/recorded_cb/)
OVERWRITTEN = {"Abort,rror reading drive A", "Current date", "is Sun  1-01-1984          Enter", "new date:", "ed",
               "Insert DOS disk in defau", "A,B)                       Abort", "Insert DOS disk in defa",
               # the same with COMMAND.COM 1.11 (D-CMD111: one blank line less, so the rows fall elsewhere): the
               # VG-8020 + HBD-F1's FORMAT screen redrawn (cmd_format, cmd_format2), the CF-3300's banner mid-print
               "1-01-1984          Enter new dat", "e:", "Unsupported media type error reading",
               "drive A     media type error reading", "MSX-DOS versio"}

_C = [(n, o, re.compile(r"(?:" + p + r")$"), k, w) for n, o, p, k, w in CLASSES]
_N = [(k, re.compile(r"(?:" + p + r")$")) for k, p in NON_MESSAGES]


def clean(row):
    """a screen row as the patterns see it: blanks around it and the cursor mark at its end removed"""
    t = row.strip()
    if t.endswith("."):
        t = t[:-1].rstrip()
    return t


_WCACHE = {}


def classify(row, wording=None):
    """`wording`: a subject's own wording, {class: pattern}, tried before the references' patterns -- so our files
    may word a message their own way and still be judged by its class"""
    t = clean(row)
    if wording:
        key = id(wording)
        if key not in _WCACHE:
            _WCACHE[key] = [(n, re.compile(r"(?:" + p + r")$")) for n, p in wording.items()]
        for n, rx in _WCACHE[key]:
            m = rx.match(t)
            if m:
                return ("message", n, m)
    if not t:
        return ("other", "blank", None)
    if t in OVERWRITTEN:
        return ("other", "overwritten", None)
    for n, o, rx, k, w in _C:
        m = rx.match(t)
        if m:
            return ("message", n, m)
    for k, rx in _N:
        m = rx.match(t)
        if m:
            return ("other", k, m)
    return None
