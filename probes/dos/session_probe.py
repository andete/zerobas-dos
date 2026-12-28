#!/usr/bin/env python3
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
r"""session_probe -- a scripted MSX-DOS session under Microsoft's MSXDOS.SYS / COMMAND.COM, the screen after each
step (completeness map S10-S13, C3, C5-C8). Everything observed is the screen; disks are COPIES of the oracle disk.

A script is a list of steps, one per argument after --steps (or a file with one per line, --script FILE):
  T:text      type the text, then Enter; wait for a drive prompt, A> to H> (cursor at column 3 of a row reading one, the
              published CSRY / CSRX cells, steady 0.5 s; 60 s at most, then the step is marked TIMEOUT)
  Q:text      type the text, then Enter; wait for a still screen (2 s): a step that ends at another prompt
  K:text      type the text as is, wait 0.3 s; \r is Enter, \xNN a control key (\x03 Ctrl-C, \x13 Ctrl-S)
  P:          wait for the prompt;      S:  wait for a still screen (2 s);   W:seconds  wait
  E:          wait for the end of a batch file: the prompt with a bare one ("A>") right above it (COMMAND prints
              A> before reading each batch line, and again once it finds the file's end; between two lines a disk
              read follows a single A>, so P: can return while the batch still runs -- cmd_batch, 2026-12-18)
  U:text      wait until the screen's last text line ends with `text` (a program's own marker), 60 s at most; with
              a \n in it, the last two lines (cmd_copyab: "drive A:\nand strike a key when ready", the drive letter
              telling a new swap question from the one still on screen); a
              screen at another width than the last picture's must be read twice the same
  B:eject / B:main / B:dos / B:blank   drive B on a two-drive machine (TWO_DRIVES): eject it, insert the session's
              drive-B disk (an empty formatted 720 KB image of ours plus FB: files) again, a copy of the DOS disk, or an
              all-zero image to FORMAT; no-ops on a one-drive machine, so one script runs on all references
  FB:NAME.EXT=...   (before boot) a file of ours on the drive-B disk, as F: is for drive A
--base PATH boots from a copy of another image with Microsoft's MSXDOS.SYS / COMMAND.COM copied onto it (none
              copied when --subject holds both of ours; PATH may be .gz; "cb": tests/base/cb_formatted.dsk.gz)
--subject DIR puts the MSXDOS.SYS and / or COMMAND.COM found in DIR (ours, e.g. build/) on the disk copy in place of
              Microsoft's (deleted, then added as new files); the one not in DIR stays Microsoft's (the swap matrix)
              ZB_KEEPDATE=1: ours get the replaced entries' time and date (DIR rows as long as the reference's)
DOSCMD=IMG (environment, required when Microsoft's COMMAND.COM runs) the disk image Microsoft's COMMAND.COM comes from:
              1.11, Tim Paterson's build (D-CMD111, Joost 2026-12-19: the reference moved from 1.08 to 1.11). It
              replaces the test disk's 1.08 (deleted, then copied image to image by copy_file: hashed, never read);
              never written into the repository, as DOSDISK. ZB_CMD108=1: keep the test disk's 1.08 (the old
              reference, for a comparison). A subject's COMMAND.COM still replaces either.
--trace SYM (with --subject) breakpoints on labels of OUR MSXDOS.SYS's resident part (SYM: its pasmo symbol file,
              build/resident.sym): each BDOS call's C / DE / SP, A / HL after the ROM, and the warm boot, the load,
              the disk-error handler -- lines "TR ..." in the output. Our own code only: no PC of anyone else's
--trace-cmd SYM breakpoints on labels of OUR COMMAND.COM (SYM: build/command.sym, the file beside it), all of them or
              those in ZB_TRACE_CMD: SP and the registers, lines "TC ..."; only while the label's bytes are the file's
ZB_CALLS=1 (environment) every call into $0005 / $F37D, with either MSXDOS.SYS: the caller's C, DE and the time --
              lines "CL ..." (the interface crossing only); always recorded into answers (ZB_NOCALLS=1: not)
ZB_REGS=1    (environment) the calls' lines carry every other register too (AF B HL IX IY SP, the alternate set)
ZB_TRACE_WRITES=FROM (with --trace) from emulated second FROM, every write into our resident part ($D606-$DC7F) by code
              not ours: the address, the writer's class (rom / page0 / tpa / high RAM) and the time -- lines "TR WR ..."
ZB_TRACE_START=FROM:ADDR,...  (with --trace) breakpoints in OUR MSXDOS.SYS's start at $0100, from second FROM on (a
              FROM after our file was read there, e.g. by CALL SYSTEM's RDBLK; 0 for the boot), page 0 RAM: SP,
              registers, IFF -- "TR ... START"
ZB_ROMENTRY="SLOT:ADDR,..."  (environment) the registers as control arrives at de-facto disk-ROM entries (contract B,
              e.g. "3 3:4030,50A9" on the NMS 8250) while page 1 shows that slot: "CL ... ROM 50A9 ..."
ZB_FIRSTMOVE=1 (environment) where the first program's control first leaves $0100-$BFFF: "CL ... FM <class> <address>"
              (FIRSTMOVE_TCL; corpus_diff's ours-side sessions)
ZB_MSX2=1    (environment) whether the first program uses what only an MSX2 has (MSX2_TCL; corpus_diff's ours-side
              sessions): "CL ... MSX2 <kind>", each kind once -- SUB (calls $015C SUBROM / $015F EXTROM itself, or
              CALSLT / CALLF with IX one of them or IY the sub-ROM's slot), SCREEN (CHGMOD $005F with A >= 5), VDP
              (writes the V9938's ports $9A / $9B), VER (reads the version byte $002D, directly or by RDSLT), EXB
              (reads EXBRSA $FAF8). SUB, SCREEN and VDP mean MSX2 is used; VER and EXB only that it is looked for
ZB_IRQ=FROM:TO (environment) between emulated seconds FROM and TO, the time of every interrupt taken at the $0038
              vector, whatever page 0 shows: "CL IRQ t=..." (gaps: interrupts off; typed keys are held 1/15 s)
ZB_FDCW=ADDR,... (environment) the time and value of every write to these memory-mapped FDC command registers (the
              hardware's address, from openMSX's FDC sources; no PC): "CL ... FDCW t=... 7F80=80"
ZB_POLLS=1   (environment) each poll of a T: / P: / S: wait: "CL ... POLL same=N atprompt=0|1 crc=... csr=y,x" (a poll
              while page 3 is off its usual slot is taken again 2 ms later, not counted, ZB_POLLS or not)
ZB_CART=PATH (environment) a cartridge image of ours in the first cartridge slot (e.g. m4_claim.asm, D-M4RELOC)
ZB_CALSLT=1  (environment) calls into the page-0 CALSLT ($001C: IX the target, IY the slot) and CALLF ($0030) while
              page 0 is RAM: "CL ... CALSLT IX=xxxx IY=xxxx" (ruling 2026-12-03: a call into the BIOS)
ZB_PCSAMPLE=1 (environment) at each step's picture, the PC, the four pages' slots and IFF -- refused unless both files
              are ours on zerobas's ROM (CB / ZB) from a --base disk: no Microsoft code in memory, the ROM open source
ZB_STACK=1   (environment) at every BUFIN call, the address ranges of $D400-$D5FF that changed since the last one:
              lines "STK {from to} ..." (cap::changed: addresses only) -- where our COMMAND.COM's stack reached
ZB_FCB=1     (environment) an SFIRST call's line (C = 11h) carries the 37 bytes of the FCB at DE: "FCB=<hex>"
              (ruling 2026-12-16: the FCB an SFIRST passes, recorded at the crossing; spec-plan.md)
ZB_CHPUT=1   (environment) also every character printed through the BIOS's CHPUT entry $00A2, with the cursor
              (CSRY $F3DC, CSRX $F3DD) before it: "CL ... CHPUT A=xx Y=n X=n"
--corpus NAME.EXT=PATH  (repeatable) a file that is NOT ours (a corpus program, M4) on the disk copy: added before
              the guard's list, so no step may show it; its bytes are never printed (corpus_diff.py reads no log)
--keep-blank PATH keeps the image a D:blank step's FORMAT wrote (e.g. to boot a stand-in from a disk a ROM formatted)
  X:stop      press CTRL+STOP for 0.2 s through the keyboard matrix (row 6 bit 1, row 7 bit 4; MSX TDB): the BIOS's
              break, e.g. out of a wait for a printer, which a typed Ctrl-C does not reach
  D:med=BB:FFFFFF  insert an empty 720 KB disk of ours (empty_disk) with the BPB's media byte BB and both FATs
              starting with the bytes FFFFFF (hex) -- a disk the BDOS may refuse (no oracle bytes)
              On a one-drive machine, a session's one D:med disk is its second diskette: kept across insertions, and
              recorded afterwards as drive B's disk ("diskb")
  D:file=PATH  insert an image file of ours that a run script built (no oracle bytes)
  D:eject     eject drive A's disk;   D:main  insert the session's disk copy again;   D:fresh  a second, unmodified copy;
              D:blank  an all-zero 720 KB image of ours (to FORMAT); its BPB and directory are printed afterwards
  F:NAME.EXT=hexbytes or F:NAME.EXT="text" (\r \n \xNN escapes)   (before boot) one more file of ours on the copy;
              F:NAME.EXT@HH=... gives it attribute byte HH (02 hidden, 04 system, 01 read-only)
  D:ro        a write-protected copy of the session's disk as it was before boot (a read-only image file)
The screen's last rows are printed after every step, then the disk's directory (bytes only for files of ours);
--rows N shows N rows.

Recorded reference answers (D-P0BASELINE, after zerobas's D-TESTSTRATEGY): --record FILE writes each machine's
answer -- every step's whole screen, the disk afterwards -- into FILE (tests/recorded/<script>.json), keyed by the
script's own lines; --verify FILE runs live and reports per machine AGREE, or DIFFERS with the first difference,
and exits 1 on any difference or missing entry. Microsoft's files appear only as hashes, as everywhere.

    python3 -u probes/dos/session_probe.py CF --steps "T:VER" "K:\\x03"
"""
import json
import os
import signal
import struct
import subprocess
import sys
import time

REPO = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(REPO, "probes", "lib"))
sys.path.insert(0, HERE)
import omsx_preflight  # noqa: E402
sys.path.insert(0, os.path.join(REPO, "tools"))
import compare_recorded as CR  # noqa: E402
import probe_tmp  # noqa: E402
import dos_capture as DC  # noqa: E402
from disk_probe_bdos import fat12_add  # noqa: E402
from bootin_probe import delete_file  # noqa: E402
from absbuf_probe import MACHINES, DOS, OMSX, screen_text  # noqa: E402


ROWS = 5


def tcl_text(s):
    """a Tcl double-quoted string with the step's text; \\xNN stays a Tcl escape"""
    t = s.replace("\\", "\\\\").replace("\\\\x", "\\x").replace("\\\\r", "\\r")
    return '"' + t.replace('"', '\\"').replace("[", "\\[").replace("$", "\\$") + '"'


DEVICES = {"CON", "PRN", "LST", "NUL", "AUX"}


def guard_contents(steps, ours, img):
    """Clean-room guard: a step may show on screen (TYPE, COPY ... CON) only files of ours. The oracle disk holds files
    we did not write, and a screen capture of one would copy its bytes into our outputs (2026-12-13: an assembly
    listing reached the repository that way). A wildcard is refused when it matches any file that is not ours."""
    import fnmatch
    others = {e["name"] for e in DC.disk_contents(bytes(img))["entries"]} - set(ours)
    for st in steps:
        kind, _, arg = st.partition(":")
        if kind not in ("T", "Q", "K"):
            continue
        for line in arg.replace("\\r", "\r").split("\r"):
            w = line.strip().upper().split()
            if not w:
                continue
            targets = w[1:2] if w[0] == "TYPE" else (w[1:2] if w[0] == "COPY" and w[-1] in ("CON", "CON:") else [])
            for t in targets:
                t = t.split("+")[0]
                t = t[2:] if len(t) > 2 and t[1] == ":" else t
                if not t or t.rstrip(":") in DEVICES:
                    continue
                pat = t if "." in t else t + ".*"
                hit = sorted(n for n in others if fnmatch.fnmatchcase(n, pat.replace("*", "*")))
                if hit:
                    raise SystemExit(f"clean-room guard: step {st!r} would show {', '.join(hit[:3])} -- not a file of "
                                     "ours (show only F: files)")


def add_files(img, files):
    """F: / FB: files of ours onto an image copy: NAME.EXT[@attr]="text" (\\r \\n \\xNN escapes) or =hexbytes"""
    ours = []
    for f in files:
        name, val = f.split("=", 1)
        attr = None
        if "@" in name:
            name, a = name.split("@")
            attr = int(a, 16)
        n, _, e = name.partition(".")      # a name with no extension too (cmd_dir's NOEXT)
        if val.startswith('"'):
            data = val.strip('"').encode().decode("unicode_escape").encode("latin-1")
        else:
            data = bytes.fromhex(val)
        fat12_add(img, n, e, data)
        if attr is not None:
            set_attr(img, name.upper(), attr)
        ours.append(name.upper())
    return ours


def set_attr(img, name, attr):
    """the attribute byte of a root-directory entry of ours, on the image copy"""
    p = DC.bpb(img)
    for i in range(p["root_entries"]):
        off = p["root_off"] + 32 * i
        e = img[off:off + 32]
        if e[0] in (0, 0xE5):
            continue
        if e[0:8].decode("latin-1").rstrip() + "." + e[8:11].decode("latin-1").rstrip() == name:
            img[off + 11] = attr
            return
    raise SystemExit(f"{name} not on the image")


# Machines with a clock chip (RP5C01, ports B4h / B5h: register select / data). Their clock takes the host's time at
# power-on, so no two runs agree; the harness sets a fixed time instead, at 0.1 s, before the BIOS and DOS read it,
# through the chip's own ports as a program would: block 0 with the timer stopped (mode register 0Dh = 0), the
# digits of 2026-12-01 10:00:00 (registers 0-0Ch: seconds, minutes, hours, weekday, day, month, year - 1980; units
# then tens), then the timer started (0Dh = 08h). openMSX advances it with emulated time from there.
CLOCKED = {"M2", "M5"}
TWO_DRIVES = {"M5"}                                # the NMS 8255: drive B holds a disk of its own
if os.environ.get("SWEEP_CLOCK") == "1":           # D-MSWEEP: the SW machine has a clock chip
    CLOCKED.add("SW")
if os.environ.get("SWEEP_TWO") == "1":             # ... and a second drive
    TWO_DRIVES.add("SW")


def empty_disk():
    """an empty 720 KB FAT12 image of ours: the BPB (ECMA-107 / MSX2 TH ch.3), two FATs starting F9 FF FF, an empty
    root; sector 0 holds no boot code (a jump to itself)"""
    img = bytearray(737280)
    img[0:3] = b"\xEB\xFE\x90"
    struct.pack_into("<HBHBHHBHHH", img, 11, 512, 2, 1, 2, 112, 1440, 0xF9, 3, 9, 2)
    for f in range(2):
        img[512 + f * 3 * 512:512 + f * 3 * 512 + 3] = b"\xF9\xFF\xFF"
    return img
CLOCK_TCL = ("proc setclock {} { foreach {r v} {13 0  0 0 1 0  2 0 3 0  4 0 5 1  6 2  7 1 8 0  9 2 10 1  11 6 12 4  13 8} "
             "{ debug write ioports 0xB4 $r; debug write ioports 0xB5 $v } }\nafter time 0.1 setclock")


TRACE = None                                       # --trace: {label: address} of our resident part
TRACE_CMD = None                                   # --trace-cmd: (labels {name: address}, our COMMAND.COM's bytes)


def trace_cmd_tcl(out):
    """breakpoints on labels of OUR COMMAND.COM (--trace-cmd): each hit, SP and the registers -- lines "TC ...". The
    condition: the two bytes at the label are the built file's (our code is in place there, not a program of ours)"""
    if not TRACE_CMD:
        return ""
    labels, img = TRACE_CMD
    want = os.environ.get("ZB_TRACE_CMD", "").split() or sorted(labels, key=labels.get)
    say = f"proc tcsay {{m}} {{ set f [open {{{out}}} a]; puts $f [format \"TC t=%.4f %s\" [machine_info time] $m]; close $f }}"
    bps = []
    for l in want:
        a = labels[l]
        if not (0x100 <= a and a + 2 <= 0x100 + len(img)):
            raise SystemExit(f"--trace-cmd: {l} ({a:04X}) is not inside the file as loaded at $0100")
        b0, b1 = img[a - 0x100], img[a - 0x100 + 1]
        cond = f"[cap::byte {a}] == {b0} && [cap::byte {a + 1}] == {b1}"
        bps.append(f'debug set_bp {a} {{{cond}}} {{tcsay [format "{l} SP=%04X AF=%04X BC=%04X DE=%04X HL=%04X" '
                   '[reg sp] [reg af] [reg bc] [reg de] [reg hl]]}')
    return "\n".join([say] + bps)


def trace_tcl(out):
    """breakpoints on our own labels (--trace); the condition: our resident part is in place (its first JP)"""
    if not TRACE:
        return ""
    t = TRACE
    ours = f"[cap::word {t['r_base'] + 1}] == {t['r_bdos']}"
    tm = '[format "t=%.4f " [machine_info time]]' if os.environ.get("ZB_TRACE_TIME") else ""   # the emulated time
    say = f"proc trsay {{m}} {{ set f [open {{{out}}} a]; puts $f \"TR {tm}$m\"; close $f }}"
    bps = [("r_bdos", 'trsay [format "BDOS C=%02X DE=%04X SP=%04X" [expr {[reg bc] & 255}] [reg de] [reg sp]]'),
           ("d_rx", 'trsay [format "  ROM A=%02X HL=%04X" [expr {[reg af] >> 8}] [reg hl]]'),
           ("r_wboot", 'trsay [format "WBOOT SP=%04X" [reg sp]]'),
           ("r_load", 'trsay "LOAD"'),
           ("dskerr", 'trsay [format "DSKERR A=%02X BC=%04X SP=%04X" [expr {[reg af] >> 8}] [reg bc] [reg sp]]')]
    for l in os.environ.get("ZB_TRACE_EXTRA", "").split():     # more labels of ours, each: SP and the registers
        bps.append((l, f'trsay [format "{l} SP=%04X AF=%04X BC=%04X DE=%04X HL=%04X IX=%04X IY=%04X" [reg sp] [reg af] [reg bc] [reg de] [reg hl] [reg ix] [reg iy]]'))
    for e in os.environ.get("ZB_TRACE_MEM", "").split():       # label:address:length -- bytes of OUR memory only
        l, a, n = e.split(":")
        a = t[a] if a in t else int(a, 16)
        n = int(n)
        if not (t["r_base"] <= a and a + n <= t["RESEND"]):
            raise SystemExit(f"ZB_TRACE_MEM {e}: not inside our part ({t['r_base']:04X}-{t['RESEND']:04X})")
        dump = " ".join(f"[format %02X [cap::byte {a + k}]]" for k in range(n))
        bps.append((l, f'trsay "{l} {a:04X}: {dump}"'))
    if os.environ.get("ZB_TRACE_P0"):                  # page 0 below the FCBs ($0000-$005B), installed by our start:
        # snapshot at the first r_load (the start's), then at each listed label of ours the ADDRESSES that differ from it
        # -- never a value (another's write may sit there) -- and only while page 0 shows page 3's RAM slot
        rd = "[get_selected_slot 0] eq [get_selected_slot 3]"
        bps.append(("r_load", f'if {{![info exists ::p0s] && {rd}}} {{ for {{set a 0}} {{$a < 92}} {{incr a}} '
                              '{ set ::p0s($a) [cap::byte $a] } }'))
        for l in os.environ["ZB_TRACE_P0"].split():
            bps.append((l, f'if {{![info exists ::p0s]}} {{ trsay "{l} P0 no snapshot" }} elseif {{!({rd})}} '
                           f'{{ trsay "{l} P0 not RAM" }} else {{ set d {{}}; for {{set a 0}} {{$a < 92}} {{incr a}} '
                           '{ if {[cap::byte $a] != $::p0s($a)} { lappend d [format %04X $a] } }; '
                           f'trsay "{l} P0 changed: [expr {{[llength $d] ? $d : {{none}}}}]" }}'))
    wr = []
    if os.environ.get("ZB_TRACE_START"):               # FROM:ADDR,ADDR,... -- breakpoints in OUR MSXDOS.SYS's start
        # (at $0100, msxdos.asm), active from emulated second FROM on: the caller picks a FROM after our file was read
        # to $0100 (e.g. CALL SYSTEM's RDBLK), so no other code is under them; SP, the registers and IFF
        frm, addrs = os.environ["ZB_TRACE_START"].split(":")
        for a in addrs.split(","):
            wr.append(f'debug set_bp 0x{int(a, 16):04X} {{[machine_info time] >= {float(frm)} && '
                      '[get_selected_slot 0] eq [get_selected_slot 3]} '
                      f'{{trsay [format "START {int(a, 16):04X} SP=%04X AF=%04X BC=%04X DE=%04X HL=%04X IFF=%s t=%.4f" '
                      '[reg sp] [reg af] [reg bc] [reg de] [reg hl] [reg iff] [machine_info time]]}')
    if os.environ.get("ZB_TRACE_WRITES"):              # who writes OUR resident part (r_base..RESEND), not our own code:
        # from emulated second ZB_TRACE_WRITES on, every write: the address, the writer's class (rom / page0 / tpa /
        # high: where the writing code is) and the time -- addresses of our memory only, never a value nor the PC
        frm = float(os.environ["ZB_TRACE_WRITES"])
        wr = [f'debug set_watchpoint write_mem {{{t["r_base"]} {t["RESEND"] - 1}}} '
              f'{{([reg pc] < {t["r_base"]} || [reg pc] >= {t["RESEND"]}) && [machine_info time] >= {frm}}} '
              '{ set p [reg pc]; '
              'if {[get_selected_slot [expr {$p >> 14}]] ne [get_selected_slot 3] && $p < 0xC000} { set c rom } '
              'elseif {$p < 0x100} { set c page0 } '
              f'elseif {{$p < {t["r_base"]}}} {{ set c tpa }} else {{ set c high }}; '
              'trsay [format "WR %04X %s t=%.4f" $::wp_last_address $c [machine_info time]] }']
    if "r_fend" in t and "SYSSTK" in t:                # the deepest our stack has been (a STKPAINT build paints E5h)
        bps = [(l, (f'set ::zb_a {t["r_fend"]}; while {{$::zb_a < {t["SYSSTK"]} && [cap::byte $::zb_a] == 229}} '
                    '{incr ::zb_a}; '
                    f'set ::zb_b {t["RESEND"]}; while {{$::zb_b < {t["RESEND"] + 0x80} && [cap::byte $::zb_b] == 229}} '
                    '{incr ::zb_b}; '
                    f'trsay [format "WBOOT SP=%04X STK low=%04X slack first written=%04X floor=%04X" [reg sp] $::zb_a $::zb_b '
                    f'[expr {{[cap::byte {t["r_vend"] + 1}] + 256 * [cap::byte {t["r_vend"] + 2}]}}]]') if l == "r_wboot" else c) for l, c in bps]
    return "\n".join([say] + wr + [f"debug set_bp {t[l]} {{{ours}}} {{{c}}}" for l, c in bps if l in t])


# ZB_FIRSTMOVE=1: at a program's entry ($0100 with page 0 RAM and SP = $D529, as COMMAND.COM starts a program) the
# program is followed, instruction by instruction, until control first leaves $0100-$BFFF -- interrupts ($0038 until
# SP is back; also where IFF went off on the way out: the condition may not see $0038 itself) not counted -- and that move is said once: "CL ... FM <class> <address> AF=.. SP=..", the class one of
# OWN (an address the program wrote itself while followed: its own code moved up or into page 0), BDOS ($0005, $F37D), P0ENTRY (page 0's published entries $000C $0014 $001C $0024 $0030), END ($0000), P0 (any other page-0
# address), TPATOP ($C000 up to ($0006): COMMAND.COM's part of the TPA), HIGH (($0006) and up); "FM NONE" after 5 s of
# the program's own code. For corpus_diff's ours-side sessions (our files: nothing of Microsoft's is followed); the
# move is a crossing out of the program, recorded as OUT records one.
FIRSTMOVE_TCL = r"""
set ::fm_on 0; set ::fm_isr 0; set ::fm_t 0; set ::fm_c ""; set ::fm_iff 0; array set ::fm_w {}
proc fm_say {cls pc} {
  set ::fm_on 0                         ; # first: a failing line must not leave the follow on (2026-12-18)
  set tos [cap::word [reg sp]]          ; # "" where capture.tcl reads nothing (a stack outside page 3)
  clsay [format "FM %s %04X AF=%04X SP=%04X W=%d IFF=%d/%d TOS=%s" $cls $pc [reg af] [reg sp] [array size ::fm_w] \
    $::fm_iff [expr {[reg iff] & 1}] [expr {$tos eq "" ? "----" : [format %04X $tos]}]]
  catch { debug remove_condition $::fm_c } }
proc fm_step {} {
  if {!$::fm_on} { return 0 }
  set pc [reg pc]
  if {$::fm_isr} { if {[reg sp] >= $::fm_isr} { set ::fm_isr 0 } ; return 0 }
  if {$pc >= 0x0100 && $pc < 0xC000} {
    set ::fm_iff [expr {[reg iff] & 1}]
    if {[machine_info time] > $::fm_t + 5} { clsay "FM NONE"; set ::fm_on 0; catch { debug remove_condition $::fm_c } }
    return 0 }
  # an interrupt taken: at $0038, or wherever the condition first sees it (IFF went off on the way out of the program)
  if {$pc == 0x0038 || ($::fm_iff && !([reg iff] & 1))} { set ::fm_isr [expr {[reg sp] + 2}]; return 0 }
  set top [cap::word 6]
  if {[info exists ::fm_w($pc)]} { fm_say OWN $pc } elseif {$pc == 0x0005 || $pc == 0xF37D} { fm_say BDOS $pc } elseif {$pc == 0} {
    fm_say END $pc } elseif {[lsearch -exact -integer {12 20 28 36 48} $pc] >= 0} {
    fm_say P0ENTRY $pc } elseif {$pc < 0x0100} { fm_say P0 $pc } elseif {$pc < $top} { fm_say TPATOP $pc } else {
    fm_say HIGH $pc }
  return 0 }
debug set_bp 0x0100 {[get_selected_slot 0] eq [get_selected_slot 3] && [reg sp] == 0xD529} {
  if {!$::fm_on && $::fm_c eq ""} { set ::fm_on 1; set ::fm_t [machine_info time]; set ::fm_c [debug set_condition {[fm_step]} {}]
    foreach r [list {0x0000 0x00FF} [list 0xC000 [expr {[cap::word 6] - 1}]]] {
      debug set_watchpoint write_mem $r {$::fm_on && [reg pc] >= 0x0100 && [reg pc] < 0xC000} {set ::fm_w($::wp_last_address) 1} } } }
"""


# ZB_MSX2=1: from a program's entry (as ZB_FIRSTMOVE: $0100, page 0 RAM, SP = $D529 -- our COMMAND.COM's start of a
# program, so our files only), what the program does that only an MSX2 answers: crossings at published BIOS entries
# ($000C, $001C, $0030 while page 0 is RAM; $005F, $015C, $015F while it is ROM, called from RAM in pages 1-2), reads
# of published cells ($002D, $FAF8) and writes to the V9938's own ports, each by the program: its PC (or the return
# address it pushed) in $0100-$BFFF on a page that shows the RAM's slot -- not the BIOS or sub-ROM working for it. Off
# again when the program ends ($0000 or BDOS function 0, page 0 RAM). Kinds only, each said once: no address of the
# program, no value. On an MSX1 $015C / $015F are no entries, so SUB is judged on an MSX2.
MSX2_TCL = r"""
set ::m2_on 0; array set ::m2_seen {}
proc m2_say {k} { if {$::m2_on && ![info exists ::m2_seen($k)]} { set ::m2_seen($k) 1; clsay "MSX2 $k" } }
proc m2_prog {a} { expr {$a ne "" && $a >= 0x0100 && $a < 0xC000 && [get_selected_slot [expr {$a >> 14}]] eq [get_selected_slot 3]} }
proc m2_hi {a} { expr {$a ne "" && $a >= 0x4000 && [m2_prog $a]} }
proc m2_ram0 {} { expr {[get_selected_slot 0] eq [get_selected_slot 3]} }
proc m2_sub {iy} { set e [cap::byte 0xFAF8]; expr {$e != 0 && ($iy >> 8) == $e} }
debug set_bp 0x0100 {[m2_ram0] && [reg sp] == 0xD529} { set ::m2_on 1 }
debug set_bp 0x0000 {$::m2_on && [m2_ram0]} { set ::m2_on 0 }
debug set_bp 0x0005 {$::m2_on && [m2_ram0] && ([reg bc] & 255) == 0} { set ::m2_on 0 }
debug set_bp 0x001C {$::m2_on && [m2_ram0]} {
  if {[reg ix] == 0x015C || [reg ix] == 0x015F || [m2_sub [reg iy]]} { m2_say SUB } elseif {[reg ix] == 0x005F && ([reg af] >> 8) >= 5} { m2_say SCREEN } }
debug set_bp 0x0030 {$::m2_on && [m2_ram0]} { if {[m2_sub [reg iy]]} { m2_say SUB } }
debug set_bp 0x000C {$::m2_on && [m2_ram0] && [reg hl] == 0x002D} { m2_say VER }
debug set_bp 0x015C {$::m2_on && ![m2_ram0] && [m2_hi [cap::word [reg sp]]]} { m2_say SUB }
debug set_bp 0x015F {$::m2_on && ![m2_ram0] && [m2_hi [cap::word [reg sp]]]} { m2_say SUB }
debug set_bp 0x005F {$::m2_on && ![m2_ram0] && ([reg af] >> 8) >= 5 && [m2_hi [cap::word [reg sp]]]} { m2_say SCREEN }
debug set_watchpoint read_mem 0x002D {$::m2_on && ![m2_ram0] && [m2_prog [reg pc]]} { m2_say VER }
debug set_watchpoint read_mem 0xFAF8 {$::m2_on && [m2_prog [reg pc]]} { m2_say EXB }
debug set_watchpoint write_io {0x9A 0x9B} {$::m2_on && [m2_prog [reg pc]]} { m2_say VDP }
"""


# MSX-DOS 2, $0005 while page 0 is RAM: the registers going in and coming back, nothing they point at. cap::onreturn
# notices the return (with the stack back where it was) and leaves MSXDOS2.SYS's own calls out, which the
# ruling does not cover: its resident part begins at ($0006) = $DB06, and its start-up part, entered at $0100 with the
# kernel's stack (SP = $C1F8 / $C1FA), runs before c2on is set. No address is written down.
CALLS2_TCL = """
proc c2regs {} { format "AF=%04X BC=%04X DE=%04X HL=%04X IX=%04X" [reg af] [reg bc] [reg de] [reg hl] [reg ix] }
proc c2call {} {
    set n [expr {[info exists ::c2n] ? $::c2n + 1 : 1}]
    if {!$::c2on || ![cap::onreturn 0xDB00 "clsay \\"BACK2 $n \\[c2regs\\]\\""]} { return }
    set ::c2n $n
    clsay "CALL2 $n [c2regs]"
}
set ::c2on 0
debug set_bp 0x0100 {[get_selected_slot 0] eq [get_selected_slot 3]} { set ::c2on [expr {[reg sp] >= 0xD000 || [reg sp] < 0xC000}] }
debug set_bp 0x0005 {[get_selected_slot 0] eq [get_selected_slot 3]} { c2call }
"""


# DOS2MOVES=1, for a program our loader evenram.asm starts (all registers 0 at $0100): its first 16 moves of control out of
# $0100-$D5FF, as the address it goes to, SP, and how many instructions of its own it had run. Nothing is followed outside:
# until its own code runs again with the stack as after a return (a move that never returns is the last one).
# Interrupts and ROM in pages 0-2 are outside too; it stops after 400000 instructions of any kind. DOS2MOVES=far: 4 million,
# and a call of $0005 or $F37D is not reported or counted. The corpus ruling of 2026-12-03: where a third-party program leaves its
# memory, addresses only. And READ2, WRITE2: the addresses below $0100 and from $D600 up that its own code reads and writes, each once, the first
# 60 (the same ruling: "which kernel-RAM addresses it touches. Addresses only, never values").
MOVES2_TCL = r"""
set ::mv_on 0; set ::mv_n 0; set ::mv_out 0; set ::mv_back 0; set ::mv_i 0; set ::mv_c ""; set ::mv_all 0
set ::mv_said 0; set ::mv_far [expr {[info exists ::env(DOS2MOVES)] && $::env(DOS2MOVES) eq "far"}]
proc mv_regs {} { format "AF=%04X BC=%04X DE=%04X HL=%04X IX=%04X IY=%04X" [reg af] [reg bc] [reg de] [reg hl] [reg ix] [reg iy] }
proc mv_end {} { set ::mv_on 0; after realtime 0 { catch { debug remove_condition $::mv_c } } }
proc mv_step {} {
  if {!$::mv_on} { return 0 }
  if {[incr ::mv_all] > ($::mv_far ? 4000000 : 400000)} { clsay "MOVE2 (looked no further)"; mv_end; return 0 }
  set pc [reg pc]
  if {$pc >= 0x0100 && $pc < 0xD600 && [get_selected_slot [expr {$pc >> 14}]] eq [get_selected_slot 3]} {
    if {$::mv_out} { if {[reg sp] != $::mv_back} { return 0 }; set ::mv_out 0; if {$::mv_said} { clsay "MOVE2 back [mv_regs]"; set ::mv_said 0 } }
    incr ::mv_i
    return 0 }
  if {$::mv_out} { return 0 }
  set ::mv_out 1; set ::mv_back [expr {([reg sp] + 2) & 0xFFFF}]
  if {$pc == 0x0038 || ($::mv_far && ($pc == 0x0005 || $pc == 0xF37D))} { return 0 }
  set ::mv_said 1
  clsay [format "MOVE2 %04X SP=%04X IFF=%d IM=%d %s after=%d" $pc [reg sp] [expr {[reg iff] & 1}] [reg im] [mv_regs] $::mv_i]
  if {[incr ::mv_n] >= 16} { mv_end }
  return 0 }
proc mv_read {} {
  set a $::wp_last_address; set pc [reg pc]
  if {!$::mv_on || $::mv_out || $pc < 0x0100 || $pc >= 0xD600 || [info exists ::mv_r($a)] || [array size ::mv_r] >= 60} { return }
  if {![p2_own $pc]} { return }
  set ::mv_r($a) 1
  clsay [format "READ2 %04X" $a] }
array set ::mv_r {}
# DOS2FROM=xxxx: the follower starts only at the program's first call of $0005 with DE = xxxx, to see far into a long run; and SLOT2: the program's
# own code sets the slots so that page 3 is no longer where it was (its own address only, as everything here)
set ::mv_from [expr {[info exists ::env(DOS2FROM)] ? $::env(DOS2FROM) : {}}]; set ::mv_3 0
proc mv_start {} { set ::mv_on 1; set ::mv_c [debug set_condition {[mv_step]} {}] }
proc mv_slot {} {
  if {[incr ::mv_3] <= 5} { clsay [format "MOVE2 SLOT2 at %04X, page 3 now %s" [reg pc] [string map {{ } -} [get_selected_slot 3]]] } }
proc mv_write {} {
  set a $::wp_last_address; set pc [reg pc]
  if {!$::mv_on || $::mv_out || $pc < 0x0100 || $pc >= 0xD600 || [info exists ::mv_w($a)] || [array size ::mv_w] >= 60} { return }
  if {![p2_own $pc]} { return }
  set ::mv_w($a) 1
  clsay [format "WRITE2 %04X" $a] }
array set ::mv_w {}
debug set_bp 0x0100 {[get_selected_slot 0] eq [get_selected_slot 3] && !([reg af] >> 8) && ![reg bc] && ![reg de] && ![reg hl]} {
  if {[info exists ::env(DOS2MOVES)] && $::env(DOS2MOVES) eq "ends"} { mw_start } elseif {![info exists ::mv_begun]} { set ::mv_begun 1; set ::mv_own3 [get_selected_slot 3]
    if {$::mv_from ne {}} { debug set_bp 0x0005 {!$::mv_on && $::mv_c eq {} && [format %04X [reg de]] eq $::mv_from && [get_selected_slot 0] eq [get_selected_slot 3]} { mv_start }
    } else { mv_start }
    debug set_watchpoint write_io 0xA8 {[reg pc] >= 0x0100 && [reg pc] < 0xD600 && [p2_own [reg pc]] && $::wp_last_value >> 6 != [lindex $::mv_own3 0]} { mv_slot }
    debug set_watchpoint read_mem {0xD600 0xFFFF} {} { mv_read }
    debug set_watchpoint read_mem {0x0000 0x00FF} {} { mv_read }
    debug set_watchpoint write_mem {0xD600 0xFFFF} {} { mv_write }
    debug set_watchpoint write_mem {0x0000 0x00FF} {} { mv_write } } }
"""


# DOS2MOVES=ends: nothing is stepped, so a program is seen to its end at full speed: every address from ($0006) up that its own
# code (or a stack it set there) writes, as ranges, and how it ends (END2: $0000 or function 00h / 62h, SP and the registers). Addresses only.
ENDS2_TCL = r"""
# the program's own memory at an address: the RAM's slot, and in pages 0-2 the mapper segment MSX-DOS 2 gives a program (cap::tpa).
# The system's code runs in RAM below page 3 too, in segments of its own: that is never followed or written down
proc p2_own {a} { cap::own_page [expr {$a >> 14}] }
proc p2_since {} { format "+%.2fs" [expr {[machine_info time] - $::p2_t0}] }
array set ::mw {}; set ::mw_on 0; set ::mw_begun 0
proc mw_own {} { set p [reg pc]; expr {$p >= 0x0100 && $p < $::mw_top && [p2_own $p]} }
proc mw_say {} {
  set out {}; set a -2; set b -2
  foreach x [lsort -integer [array names ::mw]] { if {$x == $b + 1} { set b $x } else { if {$a >= 0} { lappend out [format %04X-%04X $a $b] }; set a $x; set b $x } }
  if {$a >= 0} { lappend out [format %04X-%04X $a $b] }
  foreach x [lrange $out 0 39] { clsay "WRITE2 $x" } }
# DOS2TAIL=s,n: from s seconds after its start, n seconds long at most, each step in its own memory: the first 60 jumps and the
# last 60 before it ends, with SP. Addresses only
set ::mw_tail {}; set ::mw_head {}; set ::mw_prev 0
proc mw_step {} {
  set p [reg pc]
  if {!$::mw_on || $p < 0x0100 || $p >= $::mw_top || ![p2_own $p]} { return 0 }
  if {$p < $::mw_prev || $p > $::mw_prev + 4} { set j [format %04X>%04X/%04X $::mw_prev $p [reg sp]]; lappend ::mw_tail $j; if {[llength $::mw_head] < 60} { lappend ::mw_head $j }; if {[llength $::mw_tail] > 400} { set ::mw_tail [lrange $::mw_tail end-59 end] } }
  set ::mw_prev $p; return 0 }
# DOS2UNHOOK=1: when it has ended a plain RET is put in the timer hook: does the system come back then?
proc mw_end {how} { if {!$::mw_on} { return }; set ::mw_on 0
  if {[info exists ::env(DOS2UNHOOK)]} { debug write memory 0xFD9F 0xC9 }
  # how often it wrote the timer interrupt's hook ($FD9F): once is taken and not given back
  if {$::mw_hook} { clsay "MOVE2 HOOK writes the timer hook $::mw_hook time(s), last $::mw_hookt" }
  if {$::mw_tail ne {}} { clsay "MOVE2 HEAD $::mw_head"; clsay "MOVE2 TAIL [lrange $::mw_tail end-59 end]" }; clsay [format "MOVE2 END2 %s %s SP=%04X %s" $how [p2_since] [reg sp] [mv_regs]]; mw_say }
set ::mw_hook 0; set ::mw_cal 0; set ::mw_hookt {}
proc mw_start {} {
  if {$::mw_begun} { return }; set ::mw_begun 1; set ::mw_on 1; set ::p2_t0 [machine_info time]; set ::mw_wild 0; set ::mw_3 [get_selected_slot 3]; set ::mw_top [cap::word 0x0006]
  clsay [format "MOVE2 top=%04X SP=%04X" $::mw_top [reg sp]]
  debug set_watchpoint write_mem [list $::mw_top 0xFFFE] {$::mw_on && [get_selected_slot 3] eq $::mw_3 && [mw_own]} {
    set ::mw($::wp_last_address) 1; if {$::wp_last_address == 0xFD9F} { incr ::mw_hook; set ::mw_hookt [p2_since] } }
  debug set_bp 0x0000 {$::mw_on && [get_selected_slot 0] eq $::mw_3} { mw_end 0000 }
  debug set_bp 0x0005 {$::mw_on && [get_selected_slot 0] eq $::mw_3 && ([reg bc] & 255) in {0 98}} { mw_end call }
  debug set_bp 0x0005 {$::mw_on && !$::mw_wild && [p2_own 5] && ([reg bc] & 255) > 0x71} {
    set ::mw_wild 1; clsay [format "MOVE2 a function that does not exist: %02X %s SP=%04X" [expr {[reg bc] & 255}] [p2_since] [reg sp]] }
  if {[info exists ::env(DOS2TAIL)]} { lassign [split $::env(DOS2TAIL) ,] s n; after time $s { debug set_condition {[mw_step]} {} }; after time [expr {$s + $n}] { mw_end "still running" } }
  # a call of a ROM's own address through CALSLT, and whether it comes back
  debug set_bp 0x001C {$::mw_on && $::mw_cal < 3 && [p2_own 0x1C] && [p2_own [cap::word [reg sp]]] && [reg ix] >= 0x4000 && [reg ix] < 0x8000} {
    incr ::mw_cal; clsay [format "MOVE2 calls %04X in slot %02X %s" [reg ix] [expr {[reg iy] >> 8}] [p2_since]]
    debug set_bp -once [cap::word [reg sp]] {[p2_own [reg pc]]} { clsay "MOVE2 comes back from it [p2_since]" } }
  after time 60 { mw_end "still running" } }
"""


def calls_tcl(out, dos2=False):
    """ZB_CALLS=1: every call into $0005 and $F37D, whoever's MSXDOS.SYS runs -- the interface crossing only: the
    caller's C and DE and the time, never a PC or a byte of the callee ($0005 only while page 0 is RAM)"""
    if os.environ.get("ZB_NOCALLS"):              # always on: every answer records its $0005 calls (answer())
        return ""
    say = (f"proc clsay {{m}} {{ set f [open {{{out}}} a]; puts $f [format \"CL t=%.4f %s\" [machine_info time] $m]; "
           "close $f }")
    c = '[format "C=%02X DE=%04X" [expr {[reg bc] & 255}] [reg de]]'
    if os.environ.get("ZB_REGS"):                 # the other registers at the crossing too (a measuring script)
        c = ('[format "C=%02X DE=%04X AF=%04X B=%02X HL=%04X IX=%04X IY=%04X SP=%04X AF2=%04X BC2=%04X DE2=%04X HL2=%04X" '
             '[expr {[reg bc] & 255}] [reg de] [reg af] [expr {[reg bc] >> 8}] [reg hl] [reg ix] [reg iy] [reg sp] '
             '[reg af2] [reg bc2] [reg de2] [reg hl2]]')
    extra = []
    if os.environ.get("ZB_ROMENTRY"):              # SLOT:ADDR,... de-facto disk-ROM entries (contract B, e.g. "3 3:4030,50A9"):
        slot, addrs = os.environ["ZB_ROMENTRY"].split(":")      # the registers as control arrives, while page 1 shows
        for a in addrs.split(","):                              # that slot (the disk ROM's, given per machine) --
            extra.append(f'debug set_bp 0x{int(a, 16):04X} {{[get_selected_slot 1] eq {{{slot}}}}} '   # the call's
                         f'{{clsay "ROM {int(a, 16):04X} {c}"}}')                           # crossing only
    if os.environ.get("ZB_CALSLT"):               # ruling 2026-12-03: a call into the BIOS is an external interface: its
        extra += ['debug set_bp 0x001C {[get_selected_slot 0] eq [get_selected_slot 3]} '      # target (IX) and slot (IY),
                 '{clsay [format "CALSLT IX=%04X IY=%04X" [reg ix] [reg iy]]}',              # at page 0's published
                 'debug set_bp 0x0030 {[get_selected_slot 0] eq [get_selected_slot 3]} '      # entries while page 0 is
                 '{clsay "CALLF"}']                                                            # RAM (MSX2 TH appendix)
    if os.environ.get("ZB_FIRSTMOVE"):            # M4 2026-12-17: where a program's control first leaves $0100-$BFFF
        extra.append(FIRSTMOVE_TCL)
    if os.environ.get("ZB_MSX2"):                 # M4 2026-12-18: does the program use what only an MSX2 has
        extra.append(MSX2_TCL)
    if os.environ.get("ZB_IRQ"):                  # FROM:TO -- the time of every interrupt taken at the published vector
        frm, to = os.environ["ZB_IRQ"].split(":")   # $0038 (whatever page 0 shows): when interrupts were on, nothing of
        extra.append(f'debug set_bp 0x0038 {{[machine_info time] >= {float(frm)} && '   # the code there (D-M4RELOC 4)
                     f'[machine_info time] <= {float(to)}}} {{clsay [format "IRQ t=%.4f" [machine_info time]]}}')
    if os.environ.get("ZB_FDCW"):                 # ADDR,ADDR,... (D-DIRKEEP 2026-12-19): the time of every write to a
        for ad in os.environ["ZB_FDCW"].split(","):  # memory-mapped FDC command register (openMSX's NationalFDC /
            extra.append(f'debug set_watchpoint write_mem {int(ad, 16)} {{}} '   # PhilipsFDC: the hardware's own
                         f'{{clsay [format "FDCW t=%.4f %04X=%02X" [machine_info time] {int(ad, 16)} '  # address)
                         f'$::wp_last_value]}}')
    if os.environ.get("ZB_FCB"):                  # ruling 2026-12-16: the 37 bytes of the FCB an SFIRST call passes
        c += " FCB=[cap::fcbarg]"                   # (C = 11h, at DE), at the $0005 / $F37D crossing only (capture.tcl)
    if os.environ.get("ZB_STACK"):                # which addresses of $D400-$D5FF changed between two BUFIN calls (C = 0Ah):
        extra.append('cap::snap stk 0xD400 0xD600')   # our shell's variables and stack -- addresses only, never a value
        extra.append('debug set_bp 0x0005 {[get_selected_slot 0] eq [get_selected_slot 3] && ([reg bc] & 255) == 10} '
                     '{clsay "STK [cap::changed stk]"; cap::snap stk 0xD400 0xD600}')   # (cap::snap / cap::changed)
    if dos2 and os.environ.get("DOS2CALLS"):      # ruling 2026-12-26: the system calls at $0005, the function and the
        say += "\n" + CALLS2_TCL                   # registers at the call and at its return
    if dos2 and os.environ.get("DOS2MOVES"):
        say += "\n" + ENDS2_TCL + MOVES2_TCL
    lines = [say] if dos2 else [say] + extra + [f'debug set_bp 0x0005 {{[get_selected_slot 0] eq [get_selected_slot 3]}} {{clsay "0005 {c}"}}',
             f'debug set_bp 0xF37D {{}} {{clsay "F37D {c}"}}']
    # every character the console prints, at the BIOS's published CHPUT entry ($00A2, MSX2 TH) while page 0 is the
    # BIOS: always (the "stream" of an answer); ZB_CHPUT=1 adds the cursor before each, for a measuring script
    if os.environ.get("ZB_CHPUT"):
        lines.append('debug set_bp 0x00A2 {[get_selected_slot 0] ne [get_selected_slot 3]} '   # entry ($00A2, MSX2 TH):
                     '{clsay [format "CHPUT A=%02X Y=%d X=%d" [expr {[reg af] >> 8}] [cap::byte 0xF3DC] '
                     '[cap::byte 0xF3DD]]}')            # the character, and the cursor (CSRY / CSRX) before it
    else:
        lines.append('debug set_bp 0x00A2 {[get_selected_slot 0] ne [get_selected_slot 3]} '
                     '{clsay [format "CHPUT A=%02X" [expr {[reg af] >> 8}]]}')
    return "\n".join(lines)


def build(steps, out, dsk, clock=False, dskb=None, boot_wait=False, mapper=None):
    """A Tcl state machine: each step acts, then waits -- T: / P: until a drive prompt, Q: / S: until the screen has not changed for 2 s
    (60 s at most), K: and D: 0.3 s, W: the given time -- then the screen is saved and the next step starts.
    `mapper` (session2_probe, MSX-DOS 2): dos_capture.tcl_prelude's; the prompt may then show a path ("A:\\SUB>"),
    and K: / X: wait for a still screen, so that a step's output does not depend on how fast the typing goes; still is 6 s
    there, not 2 (the 2.20 kernel's drive loads XCOPY for longer than 2 s without a character)."""
    acts = []
    for st in steps:
        kind, _, arg = st.partition(":")
        if kind == "T":
            acts.append(("type " + tcl_text(arg) + "; type \"\\r\"", "prompt"))
        elif kind == "Q":
            acts.append(("type " + tcl_text(arg) + "; type \"\\r\"", "stable"))
        elif kind == "P":
            acts.append(("", "prompt"))
        elif kind == "E":
            acts.append(("", "batchend"))
        elif kind == "K":
            acts.append(("type " + tcl_text(arg), "stable" if mapper else "0.3"))
        elif kind == "B":
            if arg not in ("eject", "main", "dos", "blank"):
                raise SystemExit(f"unknown drive-B step {st!r}")
            cmd = "" if dskb is None else ("diskb eject" if arg == "eject" else f"diskb {{{dskb}}}" if arg == "main"
                                           else f"diskb {{{dskb}.{arg}}}")
            acts.append((cmd, "0.3"))
        elif kind == "D" and arg.startswith("file="):
            acts.append((f"diska {{{arg[5:]}}}", "0.3"))
        elif kind == "D" and arg.startswith("med="):
            acts.append((f"diska {{{dsk}.{arg.replace('=', '_').replace(':', '_')}}}", "0.3"))
        elif kind == "D":
            if arg not in ("eject", "main", "fresh", "blank", "ro"):
                raise SystemExit(f"unknown disk step {st!r}")
            cmd = "diska eject" if arg == "eject" else f"diska {{{dsk}}}" if arg == "main" else f"diska {{{dsk}.{arg}}}"
            acts.append((cmd, "0.3"))
        elif kind == "W":
            acts.append(("", arg))
        elif kind == "S":
            acts.append(("", "stable"))
        elif kind == "X":
            if arg != "stop":
                raise SystemExit(f"unknown key step {st!r}")
            acts.append(("keymatrixdown 6 0x02; keymatrixdown 7 0x10; after time 0.2 {keymatrixup 7 0x10; keymatrixup 6 0x02}",
                         "stable" if mapper else "0.6"))
        elif kind == "U":
            acts.append(("set ::want " + tcl_text(arg).replace("\\\\n", "\\n"), "until"))
        else:
            raise SystemExit(f"unknown step {st!r}")
    return "\n".join([
        "set throttle off", CLOCK_TCL if clock else "",
        DC.tcl_prelude(own=[(TRACE["r_base"], TRACE["RESEND"], "our MSXDOS.SYS's resident part, variables, texts, FCB (--subject)")]
                       + ([(TRACE["RESEND"], TRACE["RESEND"] + 0x80, "below every floor: painted by our measuring build (STKPAINT)")]
                          if "r_fend" in TRACE else []))
        if TRACE else DC.tcl_prelude(own=[(0x100, 0x100 + len(TRACE_CMD[1]), "our COMMAND.COM as loaded (--trace-cmd)")])
        if TRACE_CMD else DC.tcl_prelude(mapper=mapper), trace_tcl(out), trace_cmd_tcl(out), calls_tcl(out, bool(mapper)),
        f"proc shot {{tag}} {{ set s [cap::screen]; set ::lastw [lindex $s 0]; set f [open {{{out}}} a]; "
        + ("puts $f \"PCS PC=[format %04X [reg pc]] SLOTS=[get_selected_slot 0]/[get_selected_slot 1]/"
           "[get_selected_slot 2]/[get_selected_slot 3] IFF=[reg iff]\"; " if os.environ.get("ZB_PCSAMPLE") else "")
        + f"puts $f \"STEP $tag T [format %.1f [machine_info time]] SCREEN $s\"; close $f }}",
        "set ::lastw 0",
        "set ::acts [list " + " ".join("[list %s %s]" % ("{" + a + "}", w) for a, w in acts) + "]",
        "set ::i -1; set ::last {}; set ::same 0; set ::waited 0; set ::final 0",
        "proc step {} {",
        "  incr ::i",
        "  if {$::i >= [llength $::acts]} { if {$::final} { exit }; set ::final 1; set ::last {}; set ::same 0;"
        " set ::waited 0; set ::lag 0; set ::waitmode prompt; incr ::i -1; after time 0.25 stable; return }",
        "  lassign [lindex $::acts $::i] act w",
        "  if {$act ne {}} { eval $act }",
        "  if {$w in {stable prompt until batchend}} { set ::waitmode $w; set ::last {}; set ::same 0; set ::waited 0; set ::lag 0; after time 0.25 stable } else {",
        "    after time $w { shot $::i; step } } }",
        # back at a drive prompt (cursor at column 3 of a row reading "A>" ... "H>" -- B> since 2026-12-18, the published CSRY / CSRX cells) and
        # steady for 0.5 s; any other prompt: the screen unchanged for 8 s; 60 s at most
        "proc atprompt {} {",
        "  lassign [cap::screen] w h",
        "  set y [cap::byte 0xF3DC]; set x [cap::byte 0xF3DD]",
        # the row's text starts after the screen's left margin (the BIOS shows 29 of 32 / 37 of 40 columns): skip blanks
        "  set row [string range $h [expr {($y-1)*$w*2}] [expr {$y*$w*2-1}]]",
        "  while {[string range $row 0 1] eq {20}} { set row [string range $row 2 end] }",
        "  expr {$x == 3 && [regexp {^4[1-8]3e} $row]} }" if not mapper else
        # the row up to the cursor, its margin and trailing blanks off, is d> or d:\\path>
        "  set t [string trim [binary format H* [string range $h [expr {($y-1)*$w*2}] [expr {$y*$w*2-1}]]]];"
        " regsub {[^\\x20-\\x7e]+$} $t {} t; set t [string trimright $t];"
        " expr {$x == [string length $t] + 1 && [regexp {^[A-H](:\\\\[^>]*)?>$} $t]} }",
        # E: at the prompt, and the row above reads a prompt alone (the margin's blanks skipped, trailing blanks allowed)
        "proc batchend {} {",
        "  if {![atprompt]} { return 0 }",
        "  lassign [cap::screen] w h",
        "  set y [expr {[cap::byte 0xF3DC] - 1}]",
        "  if {$y < 1} { return 0 }",
        "  set row [string range $h [expr {($y-1)*$w*2}] [expr {$y*$w*2-1}]]",
        "  while {[string range $row 0 1] eq {20}} { set row [string range $row 2 end] }",
        "  regexp {^4[1-8]3e(20)*$} $row }",
        # the screen's last non-blank text line (the name table's cells as characters), trailing blanks dropped
        "proc lastline {} {",
        "  lassign [cap::screen] w h",
        "  set t [binary format H* $h]; set last {}; set prev {}",
        "  for {set r 0} {$r * $w < [string length $t]} {incr r} {",
        "    set row [string range $t [expr {$r*$w}] [expr {$r*$w+$w-1}]]",
        "    regsub -all {[^\\x20-\\x7e]} $row { } row",    # the cursor glyph and graphics count as blank
        "    set row [string trimright $row]",
        "    if {$row ne {}} { set prev $last; set last [string trim $row] } }",
        # the last two lines, joined by a newline: a one-line U: text still matches the last line's end
        "  if {$prev eq {}} { return $last }; return \"$prev\\n$last\" }",
        # ZB_P3MAX=seconds (corpus2_probe): page 3 away that long is a crash; the step ends as a TIMEOUT with an empty screen --
        # without it the wait never ends, as such polls are not counted (found 2026-12-28, D-DOS2ODD)
        f"proc crashed {{}} {{ clsay CRASHED; set f [open {{{out}}} a]; puts $f \"STEP $::i TIMEOUT T 0 SCREEN 40 [string repeat 20 960]\"; close $f; set ::p3off 0; step }}",
        "proc stable {} {",
        # a poll while page 3 is off its usual slot (a slot switch in progress: the disk ROM's reads, SSW) reads $FF for
        # the screen's cells and the cursor's -- it is taken again 2 ms later, not counted (cmd_open_files on the
        # VG-8020 + HBD-F1: such a poll put P: one batch prompt later, m4_kmax_20261216.out; likely also the 32-column
        # read below)
        # the polls after it keep their times (a shifted grid moved the K: screens recorded on the VG-8020)
        # page 3 off its slot for 100 ms on end is said once per stretch (P3OFF: the slot it shows): a slot
        # switch takes microseconds, so that long is not one (2026-12-18, SLT.COM's RDSLT on page 2 under ours)
        "  if {$::p3 ne {} && [get_selected_slot 3] ne $::p3} { set ::lag [expr {$::lag + 0.002}]; incr ::p3off;"
        " if {$::p3off == 50 && [info procs clsay] ne {}} { clsay [format \"P3OFF step=%d slot=%s want=%s\" $::i [get_selected_slot 3] $::p3] };"
        + (f" if {{$::p3off >= {int(float(os.environ['ZB_P3MAX']) * 500)}}} {{ crashed; return }};" if os.environ.get("ZB_P3MAX") else "") +
        " after time 0.002 stable; return }",
        "  set ::p3off 0",
        "  incr ::waited",
        "  set s [cap::screen]",
        "  if {$s eq $::last} { incr ::same } else { set ::same 0; set ::last $s }",
    ] + ([  # ZB_POLLS=1: each poll of a wait -- the screen's checksum, how often unchanged, the cursor cells
        '  clsay [format "POLL same=%d atprompt=%d crc=%08X csr=%d,%d" $::same [atprompt] [zlib crc32 $s] '
        '[cap::byte 0xF3DC] [cap::byte 0xF3DD]]',
    ] if os.environ.get("ZB_POLLS") else []) + [
        "  if {($::waitmode eq {prompt} && $::same >= 2 && [atprompt]) || ($::waitmode eq {batchend} && $::same >= 2 && [batchend]) || ($::waitmode eq {stable} && $::same >= %d)" % (24 if mapper else 8),
        # U: a picture at another width than the last one only when two polls agree (the HBD-F1 once read a 40-column
        # screen as 32 columns for one poll: cmd_misc, cmd_progenv under our COMMAND.COM); the usual case unchanged
        "      || ($::waitmode eq {until} && [string match \"*$::want\" [lastline]] && ([lindex $s 0] == $::lastw || $::same >= 1))",
        # ZB_WAITMAX: the quarter seconds a step waits at most (corpus2_probe: programs that never stand still)
        "      || $::waited > WAITMAX} { if {$::waited > WAITMAX} { shot \"$::i TIMEOUT\" } else { shot $::i }; step; return }".replace("WAITMAX", str(int(os.environ.get("ZB_WAITMAX", "240")))),
        # (no max(): CI's openMSX 21.0 Tcl has no tcl::mathfunc::max)
        "  set d [expr {0.25 - $::lag}]; if {$d < 0} { set d 0 }; set ::lag 0; after time $d stable }",
        'set ::p3 {}; set ::lag 0; set ::p3off 0',
    ] + ([
        # D-MSWEEP (boot_wait, the SW machine only): Enter only when a date prompt shows, the script once A> does.
        # The fixed Enter at 14 s raced each DOS's boot on machines that boot sooner or later than the four
        # references (FS-5500F1, HB-F500, HB-F700P: one pair took it as an empty line, the other never saw it)
        "proc ::bootwait {n} {",
        "  if {$n <= 0} { clsay BOOT_TIMEOUT; set ::p3 [get_selected_slot 3]; step; return }",
        "  if {!$::dated && [string match -nocase {*enter new date*} [lastline]]} { set ::dated 1; type \"\\r\" }",
        "  if {[atprompt]} { set ::p3 [get_selected_slot 3]; after time 2 step; return }",
        "  after time 0.5 [list ::bootwait [expr {$n - 1}]] }",
        "set ::dated 0; after time 8 { ::bootwait %d }" % int(float(os.environ.get("SWEEP_BOOTWAIT", "60")) * 2),
    ] + [
        # SWEEP_BOOTKEYS="row:mask ..." (D-MSWEEP): keys held from power-on for 10 s -- the key a machine's built-in
        # software checks to be skipped (machines_bootkey.py)
        f"keymatrixdown {r} {m}; after time 10 {{keymatrixup {r} {m}}}"
        for r, m in (k.split(":") for k in os.environ.get("SWEEP_BOOTKEYS", "").split())
    ] if boot_wait else [
        'after time 14 { set ::p3 [get_selected_slot 3]; type "\\r"; after time 4 step }',
    ]) + [
        "after time 900 exit", ""])


def call_token(line):
    """a CL line at $0005 as a token: the function, and for SELDSK (0Eh) the drive E too; None for others"""
    f = line.split()
    if len(f) < 5 or f[2] != "0005":
        return None
    c, de = f[3][2:], f[4][3:]
    return f"{c}:{de[2:]}" if c == "0E" else c


def stream_char(line):
    """a CL line at CHPUT as the stream's text: a printable character as itself ('{' as {7B}), any other as {XX};
    a BUFIN call ($0005, C = 0Ah) as {BUFIN}, where the command lines are cut; None for other lines"""
    f = line.split()
    if len(f) >= 4 and f[2] == "CHPUT":
        a = int(f[3][2:], 16)
        return chr(a) if 32 <= a < 127 and a != 0x7B else "{%02X}" % a
    if len(f) >= 5 and f[2] == "0005" and f[3] == "C=0A":
        return "{BUFIN}"
    return None


def rle(tokens):
    """consecutive equal tokens as 'T*n'"""
    out = []
    for t in tokens:
        if out and out[-1][0] == t:
            out[-1][1] += 1
        else:
            out.append([t, 1])
    return [t if n == 1 else f"{t}*{n}" for t, n in out]


def answer(key, steps, out, dc, blank_entries, disk0=None):
    """one machine's recorded answer: per step its text and whole screen, then the disk afterwards (and before boot:
    disk0, names and sizes); "calls": per step, the calls into $0005 made since the step before it was shot (the
    function; SELDSK's drive too), consecutive equal ones as 'T*n' -- the interface crossing only (calls_tcl);
    "stream": per step, every character printed through CHPUT since the step before it was shot, BUFIN calls marked
    (stream_char)"""
    rec = {"machine": MACHINES[key][1], "steps": [], "disk": [
        {"name": e["name"], "size": e["size"], "date": e["date"], "time": e["time"], "attr": e["attr"],
         "sha256": e["sha256"]} for e in dc["entries"]]}
    calls, pending, stream, text = [], [], [], []
    for l in open(out).read().splitlines() if os.path.exists(out) else []:
        if l.startswith("CL "):
            t = call_token(l)
            if t is not None:
                pending.append(t)
            c = stream_char(l)
            if c is not None:
                text.append(c)
            continue
        if l.startswith("STEP"):
            calls.append(rle(pending))
            stream.append("".join(text))
            pending, text = [], []
            head = l.split(" SCREEN ", 1)[0].split()
            rows = screen_text(l.split(" SCREEN ", 1)[1])
            while rows and not rows[-1].strip():
                rows.pop()
            rec["steps"].append({"step": steps[int(head[1])], "timeout": "TIMEOUT" in head, "screen": rows})
    if not os.environ.get("ZB_NOCALLS"):
        rec["calls"] = calls
        rec["stream"] = stream
    if blank_entries is not None:
        rec["blank"] = blank_entries
    if disk0 is not None:
        rec["disk0"] = disk0
    return rec


def first_difference(want, got):
    """None when the two answers agree, else a one-line description of the first difference"""
    if len(want["steps"]) != len(got["steps"]):
        return f"{len(got['steps'])} steps against {len(want['steps'])} recorded"
    for i, (w, g) in enumerate(zip(want["steps"], got["steps"])):
        if w["screen"] != g["screen"]:
            for r, (a, b) in enumerate(zip(w["screen"] + [""] * 30, g["screen"] + [""] * 30)):
                if a != b:
                    return f"step {i} {w['step']!r}, screen row {r}: recorded {a!r}, now {b!r}"
        if w["timeout"] != g["timeout"]:
            return f"step {i} {w['step']!r}: timeout {g['timeout']} against {w['timeout']} recorded"
    wd = {e["name"]: e for e in want["disk"]}
    gd = {e["name"]: e for e in got["disk"]}
    for n in sorted(set(wd) | set(gd)):
        if wd.get(n) != gd.get(n):
            return f"disk: {n}: recorded {wd.get(n)}, now {gd.get(n)}"
    if want.get("diskb") != got.get("diskb"):
        return "drive B's disk differs"
    if want.get("blank") != got.get("blank"):
        return "the formatted blank disk differs"
    return None


CB_BASE = os.path.join(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))),
                       "tests", "base", "cb_formatted.dsk.gz")


def base_image(base):
    """--base PATH (a .gz is unpacked) or --base cb: the blank disk zerobas's FORMAT wrote on C-BIOS 0.34's (0.35's: the same bytes) disk
    machine (tests/base/, made by probes/dos/runs/cb_base.sh): zerobas's boot sector, empty FATs and root"""
    import gzip
    path = CB_BASE if base == "cb" else base
    data = gzip.open(path).read() if path.endswith(".gz") else open(path, "rb").read()
    return bytearray(data)


def ms_command():
    """the image Microsoft's COMMAND.COM comes from (DOSCMD: 1.11, D-CMD111), or None for the test disk's own 1.08
    (ZB_CMD108=1)"""
    if os.environ.get("ZB_CMD108") == "1":
        return None
    path = os.environ.get("DOSCMD")
    if not path:
        raise SystemExit("DOSCMD unset: the disk image with Microsoft's COMMAND.COM 1.11 (D-CMD111); "
                         "ZB_CMD108=1 for the test disk's 1.08")
    return open(os.path.expanduser(path), "rb").read()


def entry_stamp(img, name, stamp=None):
    """A root-directory entry's time and date (bytes 22-25): read, or written when STAMP is given. Directory
    metadata only, never a byte of a file: so our files under test list with a row as long as the reference's."""
    p = DC.bpb(img)
    for i in range(p["root_entries"]):
        off = p["root_off"] + 32 * i
        if img[off] in (0, 0xE5):
            continue
        e = img[off:off + 11]
        if e[0:8].decode("latin-1").rstrip() + "." + e[8:11].decode("latin-1").rstrip() != name:
            continue
        if stamp is None:
            return bytes(img[off + 22:off + 26])
        img[off + 22:off + 26] = stamp
        return stamp
    return None


def main():
    args = sys.argv[1:]
    steps, files = [], []
    mode, rfile = None, None
    keep_blank = None
    base = None
    if "--base" in args:                           # boot from another image, with Microsoft's two files copied onto it
        i = args.index("--base")
        base = args[i + 1]
        del args[i:i + 2]
    subject = None
    if "--subject" in args:                        # our MSXDOS.SYS / COMMAND.COM in place of Microsoft's
        i = args.index("--subject")
        subject = args[i + 1]
        del args[i:i + 2]
    global TRACE
    if "--trace" in args:                          # breakpoints on our own resident part's labels
        i = args.index("--trace")
        TRACE = {l.split()[0]: int(l.split()[2].rstrip("H"), 16) for l in open(args[i + 1])
                 if " EQU " in l.replace("\t", " ")}
        del args[i:i + 2]
    global TRACE_CMD
    if "--trace-cmd" in args:                      # breakpoints on our own COMMAND.COM's labels (SYM: build/command.sym)
        i = args.index("--trace-cmd")
        sym = args[i + 1]
        TRACE_CMD = ({l.split()[0]: int(l.split()[2].rstrip("H"), 16) for l in open(sym) if " EQU " in l.replace("\t", " ")},
                     open(os.path.join(os.path.dirname(sym), "COMMAND.COM"), "rb").read())
        del args[i:i + 2]
    corpus = []
    while "--corpus" in args:                       # NAME.EXT=PATH: a file not ours, guarded like the oracle's
        i = args.index("--corpus")
        corpus.append(args[i + 1].split("=", 1))
        del args[i:i + 2]
    if "--keep-blank" in args:                     # copy the image a D:blank / FORMAT step wrote to PATH (one machine)
        i = args.index("--keep-blank")
        keep_blank = args[i + 1]
        del args[i:i + 2]
    for m in ("--record", "--verify", "--record-calls"):
        if m in args:
            i = args.index(m)
            mode, rfile = m[2:], args[i + 1]
            del args[i:i + 2]
    if "--steps" in args:
        i = args.index("--steps")
        steps = args[i + 1:]
        args = args[:i]
    if "--script" in args:
        i = args.index("--script")
        steps = [l.rstrip("\n") for l in open(args[i + 1]) if l.strip() and not l.startswith("#")]
        del args[i:i + 2]
    script_lines = list(steps)                     # with the F: lines: the recorded answers' key
    files = [s[2:] for s in steps if s.startswith("F:")]
    bfiles = [s[3:] for s in steps if s.startswith("FB:")]
    steps = [s for s in steps if not s.startswith("F:") and not s.startswith("FB:")]
    global ROWS
    if "--rows" in args:
        i = args.index("--rows")
        ROWS = int(args[i + 1])
        del args[i:i + 2]
    keys = args or ["CF"]
    recorded = None
    if mode:
        recorded = json.load(open(rfile)) if os.path.exists(rfile) else {"format": 1, "script": script_lines,
                                                                          "machines": {}}
        if recorded["script"] != script_lines:
            if mode in ("verify", "record-calls"):
                raise SystemExit(f"{rfile} was recorded from another script: record it again on purpose")
            recorded = {"format": 1, "script": script_lines, "machines": {}}   # the script changed: start over
    bad = 0
    for key in keys:
        out = probe_tmp.tmp(f"session_{key}.txt")
        dsk = probe_tmp.tmp(f"session_{key}.dsk")
        both = subject and all(os.path.exists(os.path.join(subject, n)) for n in ("MSXDOS.SYS", "COMMAND.COM"))
        if os.environ.get("ZB_MSX2") and not both:          # the same entry condition: our COMMAND.COM's
            raise SystemExit("ZB_MSX2: only with both files ours (--subject with MSXDOS.SYS and COMMAND.COM)")
        if os.environ.get("ZB_FIRSTMOVE") and not both:    # a program followed: only with both files ours in memory
            raise SystemExit("ZB_FIRSTMOVE: only with both files ours (--subject with MSXDOS.SYS and COMMAND.COM)")
        if os.environ.get("ZB_PCSAMPLE") and not (base and both and key in ("CB", "ZB")):
            raise SystemExit("ZB_PCSAMPLE: only with both files ours, on zerobas's ROM (CB / ZB) and a --base disk: "
                             "no Microsoft code is in memory, and the ROM is open source")
        if base:                                     # another disk (e.g. one zerobas formatted): Microsoft's two
            img = base_image(base)                     # files copied onto it, image to image, never read (copy_file)
            if not both:                               # -- unless both are ours: then the test disk is not opened
                oracle = open(DOS, "rb").read()        # at all (CI has none), and ours go on first, where
                for name in ("MSXDOS.SYS", "COMMAND.COM"):   # Microsoft's would (the directory's order)
                    DC.copy_file(oracle, img, name)
            else:
                for name in ("MSXDOS.SYS", "COMMAND.COM"):
                    fat12_add(img, *name.split("."), open(os.path.join(subject, name), "rb").read())
        else:
            img = bytearray(open(DOS, "rb").read())    # a copy: the original is never attached
        if not (subject and os.path.exists(os.path.join(subject, "COMMAND.COM"))):
            cmd = ms_command()                         # Microsoft's COMMAND.COM runs: 1.11 from DOSCMD
            if cmd is not None:
                delete_file(img, "COMMAND.COM")
                DC.copy_file(cmd, img, "COMMAND.COM")
        for name, path in corpus:                      # not ours: on before the guard's list is taken
            fat12_add(img, *name.upper().split("."), open(path, "rb").read())
        shown = bytes(img)                             # the guard's list of files that are not ours
        ours = add_files(img, files)
        if subject:
            for name in ("MSXDOS.SYS", "COMMAND.COM"):
                f = os.path.join(subject, name)
                if base and both:                      # already on, above
                    ours.append(name)
                    continue
                if os.path.exists(f):
                    stamp = entry_stamp(img, name)     # ZB_KEEPDATE=1: the replaced entry's time and date kept
                    if stamp is not None:              # on the blank base disk there is none to replace
                        delete_file(img, name)
                    fat12_add(img, *name.split("."), open(f, "rb").read())
                    if os.environ.get("ZB_KEEPDATE") == "1" and stamp:
                        entry_stamp(img, name, stamp)
                    ours.append(name)                  # ours: its bytes may be shown
        guard_contents(steps, ours, shown)
        open(dsk, "wb").write(img)
        two = key in TWO_DRIVES
        dskb = probe_tmp.tmp(f"session_{key}_b.dsk") if two else None
        oursb = []
        if two:
            imgb = empty_disk()
            oursb = add_files(imgb, bfiles)
            open(dskb, "wb").write(imgb)
            open(dskb + ".dos", "wb").write(img)
            open(dskb + ".blank", "wb").write(bytes(737280))
        open(dsk + ".fresh", "wb").write(img)
        open(dsk + ".blank", "wb").write(bytes(737280))
        for st in steps:
            if st.startswith("D:med="):
                bb, ff = st[6:].split(":")
                m = empty_disk()
                m[21] = int(bb, 16)
                for f in range(2):
                    o = 512 + f * 3 * 512
                    m[o:o + len(ff) // 2] = bytes.fromhex(ff)
                open(dsk + "." + st[2:].replace("=", "_").replace(":", "_"), "wb").write(m)
        if os.path.exists(dsk + ".ro"):
            os.chmod(dsk + ".ro", 0o644)
        open(dsk + ".ro", "wb").write(img)
        os.chmod(dsk + ".ro", 0o444)                  # read-only: openMSX write-protects it
        # the disk before boot: names and sizes only (compare_recorded's free-bytes allowance when a script deletes
        # the files under test, cmd_open_files's DEL *.*)
        disk0 = [{"name": e["name"], "size": e["size"]} for e in DC.disk_contents(open(dsk, "rb").read())["entries"]]
        script = probe_tmp.tmp(f"session_{key}.tcl")
        open(script, "w").write(build(steps, out, dsk, clock=key in CLOCKED, dskb=dskb, boot_wait=key == "SW"))
        errf = open(probe_tmp.tmp(f"session_{key}.err"), "w+b")    # a file, not a pipe: openMSX blocks once a
        p = subprocess.Popen(omsx_preflight.guarded(                  # full pipe is never read (2026-12-18, a Tcl
            [OMSX] + MACHINES[key] + ["-diska", dsk] + (["-diskb", dskb] if two else []) + (["-cart", os.environ["ZB_CART"]] if os.environ.get("ZB_CART") else []) + ["-command", "set renderer none; set sound_driver null",
                                      "-script", script]),
            stdout=subprocess.DEVNULL, stderr=errf, start_new_session=True)     # error said at every instruction)
        deadline = time.time() + 600
        while p.poll() is None and time.time() < deadline:
            time.sleep(0.5)
        if p.poll() is None:
            os.killpg(os.getpgid(p.pid), signal.SIGTERM)
        print(f"\n===== {key}")
        errf.seek(0)
        said = errf.read().decode(errors="replace").strip()
        errf.close()
        sl = said.splitlines()
        if len(sl) > 10:                                # a flood: how many lines, the first two, the last
            said = f"({len(sl)} lines) " + " | ".join(sl[:2]) + " ... " + sl[-1]
        if not os.path.exists(out):
            print("NO OUTPUT; openMSX said: " + said[-600:])
        elif said:                                      # a Tcl error or a crash ends the session early: say so
            print("openMSX said: " + said[-600:])
        for l in open(out).read().splitlines() if os.path.exists(out) else []:
            if not l.startswith("STEP"):
                print(l)
                continue
            head = l.split(" SCREEN ", 1)[0].split()
            idx = int(head[1])
            t = head[head.index("T") + 1] if "T" in head else "?"
            print(f"-- step {idx}: {steps[idx]!r}" + (" TIMEOUT" if "TIMEOUT" in head else "") + f"  (t={t} s)")
            for r in screen_text(l.split(" SCREEN ", 1)[1])[-ROWS:]:
                print(f"   |{r}")
        # the disk afterwards: every file's name, size, date, time, attribute and hash; bytes only for files of ours
        dc = DC.disk_contents(open(dsk, "rb").read(), own_files=tuple(ours))
        print("-- disk after:")
        for e in dc["entries"]:
            extra = f" bytes={e['bytes'][:64]!r}" if "bytes" in e and e["size"] <= 64 else ""
            print(f"   {e['name']:12s} {e['size']:6d} date={e['date']:04X} time={e['time']:04X} attr={e['attr']:02X} "
                  f"sha={e['sha256'][:12]}{extra}")
        dcb = None
        meds = sorted({st for st in steps if st.startswith("D:med=")})
        if two:
            dcb = DC.disk_contents(open(dskb, "rb").read(), own_files=tuple(oursb))
            print("-- drive B's disk after:")
        elif len(meds) == 1:    # a one-drive session's second diskette (cmd_copyab): recorded as drive B's disk
            dcb = DC.disk_contents(open(dsk + "." + meds[0][2:].replace("=", "_").replace(":", "_"), "rb").read())
            print("-- the second diskette (D:med) after:")
        if dcb is not None:
            for e in dcb["entries"]:
                extra = f" bytes={e['bytes'][:64]!r}" if "bytes" in e and e["size"] <= 64 else ""
                print(f"   {e['name']:12s} {e['size']:6d} date={e['date']:04X} time={e['time']:04X} attr={e['attr']:02X} "
                      f"sha={e['sha256'][:12]}{extra}")
        blank = open(dsk + ".blank", "rb").read()
        if keep_blank:
            open(keep_blank, "wb").write(blank)
            print(f"-- the blank disk image kept as {keep_blank}")
        blank_entries = None
        if "D:blank" in steps:
            try:
                blank_entries = {"bpb": DC.disk_contents(blank)["bpb"],
                                 "entries": [e["name"] for e in DC.disk_contents(blank)["entries"]]} if any(blank) else "zero"
            except Exception:
                blank_entries = {"bpb": {k: v for k, v in DC.bpb(blank).items() if not k.endswith("_off")}}
        if mode:
            got = answer(key, steps, out, dc, blank_entries, disk0)
            if dcb is not None:
                got["diskb"] = [{"name": e["name"], "size": e["size"], "date": e["date"], "time": e["time"],
                                 "attr": e["attr"], "sha256": e["sha256"]} for e in dcb["entries"]]
            if mode == "record":
                recorded["machines"][key] = got
                print(f"-- recorded into {rfile}")
            elif mode == "record-calls":           # the calls only, into a recorded answer whose screens stay
                want = recorded["machines"].get(key)
                if want is None or len(want["steps"]) != len(got["steps"]):
                    print(f"-- calls of {key} NOT recorded: no answer, or another number of steps")
                    bad += 1
                else:
                    want["calls"], want["stream"] = got["calls"], got["stream"]
                    print(f"-- calls and stream recorded into {rfile}")
            else:
                want = recorded["machines"].get(key)
                diff = "NOT RECORDED" if want is None else first_difference(want, got)
                if diff is None and "calls" in want:   # the calls judged as the comparator does (per command)
                    cd = CR.calls_diffs(want, got)
                    diff = f"calls: {cd[0][1]}: {cd[0][2]}" if cd else None
                if diff is None and "stream" in want:  # the console stream, exact (named exceptions only)
                    sd = CR.stream_diffs(want, got, key)
                    diff = f"stream: {sd[0][1]}: {sd[0][2]}" if sd else None
                print(f"-- verify {key}: " + ("AGREE" if diff is None else f"DIFFERS: {diff}"))
                bad += diff is not None
        if "D:blank" in steps:
            print("-- blank disk after (BPB fields and directory only; the boot code is never read):")
            if not any(blank):
                print("   still all zero")
            else:
                try:
                    bc = DC.disk_contents(blank)
                    print("   bpb " + " ".join(f"{k}={v}" for k, v in bc["bpb"].items()))
                    fo = DC.bpb(blank)["fat_off"]           # the FAT's first three bytes: media id and the reserved entry
                    print(f"   fat[0:3] = {blank[fo:fo + 3].hex()}")
                    for e in bc["entries"]:
                        print(f"   {e['name']:12s} {e['size']:6d} date={e['date']:04X} time={e['time']:04X} attr={e['attr']:02X}")
                    print(f"   {len(bc['entries'])} entries")
                except Exception as ex:            # an unexpected layout: the BPB fields alone, then nothing further
                    print(f"   directory not readable as FAT12: {ex!r}")
                    pb = DC.bpb(blank)
                    print("   bpb " + " ".join(f"{k}={v}" for k, v in pb.items() if not k.endswith("_off")))
                    print(f"   fat[0:3] = {blank[pb['fat_off']:pb['fat_off'] + 3].hex()}")
    if mode in ("record", "record-calls"):
        os.makedirs(os.path.dirname(os.path.abspath(rfile)), exist_ok=True)
        with open(rfile, "w") as fh:
            json.dump(recorded, fh, indent=1, sort_keys=True)
            fh.write("\n")
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
