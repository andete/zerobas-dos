<!--
Copyright (c) 2026 Joost Yervante Damad
SPDX-License-Identifier: BSD-2-Clause
-->

# `FORMAT` — prepare a new disk

`FORMAT` makes a disk ready for use. **Everything on the disk is lost.**

```
FORMAT
```

It asks which drive, then which kind of disk, then waits for a key. This is the moment to put the right disk in:

```
A>FORMAT
Drive name? (A,B) A
1 - 1 side
2 - 2 sides
3 - 1 side, double track
4 - 2 sides,double track
? 2
Strike a key when ready
Format complete
```

The list is the machine's own, so yours can look different. For example:

| machine | choices |
| --- | --- |
| National CF-3300 | the four above |
| Philips VG-8020 with a Philips HBD-F1 drive | `1 - Single sided, 9 sectors` (360 KB), `2 - Double sided, 9 sectors` (720 KB) |
| Philips NMS 8250 | `1 - Single Side` (360 KB), `2 - Double Side` (720 KB) |

- Ctrl-C at any of the questions stops with `Aborted`; nothing is written.
- `Bad parameter`: the choice is not in the list. Nothing is written.
- To start the machine from the new disk, copy `MSXDOS.SYS` and `COMMAND.COM` onto it with [COPY](COPY.md).

A disk that was never formatted gives `Disk error reading drive A` or `Unsupported media type error reading drive A`, depending on the machine.

## For implementers

What was measured, case by case. The tags are explained in [the list of commands](README.md#for-implementers).

The whole dialogue -- the questions, the list, the formatting and the messages -- comes from the machine's disk ROM, not from COMMAND.COM:
COMMAND.COM only starts it `[M]`. So it is the same under Microsoft's MSX-DOS 1.03 and under zerobas-dos: cmd_format and cmd_format2 agree on all
four machines ([m3_both_judge2_20261216.out](../../evidence/m3_both_judge2_20261216.out)). The ROM's side is in
[rom-surface.md](../interface/rom-surface.md).

### What happens

| step | what happens | |
| --- | --- | --- |
| `FORMAT` | "Drive name? (A,B)" | `[M]` |
| `A` (or `B`) | echoed; then the ROM's format list and a "?" prompt (below) | `[M]` |
| another letter (`C`) | echoed, "Drive name? (A,B)" again | `[M]` |
| Ctrl-C at the drive question | "Aborted", back at `A>` | `[M]` |
| Ctrl-C at "?" | "Aborted", back at `A>` | [M [cmd_fmtctlc.json](../../tests/recorded/cmd_fmtctlc.json)] (all four) |
| a digit at "?" | echoed; then "Strike a key when ready", whether or not the digit is in the list | `[M]` |
| Ctrl-C at "Strike a key when ready" | "Aborted", back at `A>`; nothing written | [M [cmd_open_wp.json](../../tests/recorded/cmd_open_wp.json), [cmd_format2.json](../../tests/recorded/cmd_format2.json)] (all four) |
| any other key, digit in the list | the disk is formatted; "Format complete"; back at `A>` -- no "format another?" question | `[M]` |
| any other key, digit not in the list (`9`) | "Bad parameter", back at `A>`; the disk is untouched | `[M]` |
| back at `A>`, every way | COMMAND.COM 1.11 starts a new row (CR LF) before the prompt after FORMAT always, as after TYPE ([shell.md](../interface/shell.md) item 4) | [M [cmd111_20261219.out](../../evidence/cmd111_20261219.out)] |

#### The format list: the disk ROM's, per machine

| machine | list shown | |
| --- | --- | --- |
| CF-3300 | `1 - 1 side`, `2 - 2 sides`, `3 - 1 side, double track`, `4 - 2 sides,double track` | `[M]` |
| VG-8020 + HBD-F1 | `1 - Single sided, 9 sectors`, `2 - Double sided, 9 sectors` | `[M]` |
| NMS 8250 | `1 - Single Side`, `2 - Double Side` | `[M]` |

#### The disk written

All with 512-byte sectors, 9 sectors per track, 1 reserved sector, 2 FATs, an empty root directory, and the FAT
starting with the media byte and `FF FF` `[M]`:

| machine, choice | sectors | heads | media | sectors / cluster | root entries | sectors / FAT | size | |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| CF-3300, 1 | 360 | 1 | FCh | 1 | 64 | 2 | 180 KB | `[M]` |
| CF-3300, 2 | 720 | 2 | FDh | 2 | 112 | 2 | 360 KB | `[M]` |
| CF-3300, 3 | 720 | 1 | F8h | 2 | 112 | 2 | 360 KB | `[M]` |
| CF-3300, 4 | "Format complete", but sector 0 of the image holds only filler (40h) | | | | | | | `[M]` `[A]` |
| VG-8020 + HBD-F1 and NMS 8250, 1 | 720 | 1 | F8h | 2 | 112 | 2 | 360 KB | `[M]` |
| VG-8020 + HBD-F1 and NMS 8250, 2 | 1440 | 2 | F9h | 2 | 112 | 3 | 720 KB | `[M]` |

The layout is the disk ROM's (DSKFMT, MSX2 Technical Handbook disk ROM entries `[P]`; FORMAT hands over to the disk
ROM at `$4025`, [handover_20261214.out](../../evidence/handover_20261214.out) `[M]`). On the new disk `DIR` says
`File not found` `[M]`.

#### Drive B on a two-drive machine [M [cmd_twodrive_20261213.out](../../evidence/cmd_twodrive_20261213.out)]

On the NMS 8255, `FORMAT`, `B`, `2` and a key format the disk in drive B with no swap prompt (the same list as the NMS
8250's); "Format complete" comes after about 65 s of emulated time; `DIR B:` on it says `File not found`.

#### An unformatted disk

`DIR` on the all-zero image (before any format) `[M]`:

| machine | what happens |
| --- | --- |
| CF-3300 | "Disk error reading drive A" / "Abort, Retry, Ignore?"; another letter is echoed and the question asked again; `R` retries (the same error); `A` ends the command |
| VG-8020 + HBD-F1, NMS 8250 | "Unsupported media type error reading drive A", back at `A>` with no question |

### How the reference does it

#### Who runs it

COMMAND.COM hands the whole command to the disk ROM: it calls `$F368` (page 1 to the disk ROM) and jumps to **`$4025`**
in the disk ROM, with HL = `$0100`, and does nothing more; the question, the list, the key, the formatting and the
messages that follow are the disk ROM's. The same on the CF-3300, the VG-8020 + HBD-F1 and the NMS 8250 [M [handover_20261214.out](../../evidence/handover_20261214.out)].

### Open

- The CF-3300's choice 4 under openMSX with a 720 KB image: the emulated drive, or the ROM `[A]`.
- `B` on a one-drive machine (the "insert diskette for drive B" path), a write-protected disk `[A]`.
- A lower-case drive letter (`a`) at "Drive name?" `[A]`.
- A key other than a digit at the "?" prompt `[A]`.
- Which ROM routines `$4025` uses: CHOICE / DSKFMT, as zerobas measured `CALL FORMAT` driving them on the CF-3300
  `[A]`. (Settled: COMMAND.COM jumps to the disk ROM's `$4025`; the whole dialogue is the ROM's.)

### Measured on

Measured on: National CF-3300, Philips VG-8020 + HBD-F1, Philips NMS 8250 (and the NMS 8255 for drive B), with
Microsoft's MSX-DOS 1.03 / COMMAND.COM 1.08. Runs:
[cmd_format_20261203.out](../../evidence/cmd_format_20261203.out) (choice 2),
[cmd_format2_20261203.out](../../evidence/cmd_format2_20261203.out) (Ctrl-C, wrong keys, an unformatted disk, choice 1),
[cmd_format3_20261203.out](../../evidence/cmd_format3_20261203.out), [cmd_format4_20261203.out](../../evidence/cmd_format4_20261203.out)
(the CF-3300's choices 3 and 4); scripts `cmd_format*.txt` in [runs/](../../probes/dos/runs/). The disk formatted is
an all-zero 720 KB image of ours; afterwards only its BPB fields, the FAT's first three bytes and its directory are
read, never the boot code the format writes.

That was the first run. Since 2026-12-19 every recorded answer in [tests/recorded/](../../tests/recorded/) is COMMAND.COM 1.11's
([cmd111_20261219.out](../../evidence/cmd111_20261219.out)).
