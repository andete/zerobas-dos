<!--
Copyright (c) 2026 Joost Yervante Damad
SPDX-License-Identifier: BSD-2-Clause
-->

# The program environment — what a .COM program gets (contract C)

> **Spec:** DRAFT 1 (2026-12-03). Published: MSX2 Technical Handbook ch.3 §1.3, §2.4, §4 `[P]`. Measured under
> Microsoft's MSXDOS.SYS 1.03 / COMMAND.COM 1.08 on the National CF-3300, the Philips VG-8020 + HBD-F1 and the Philips
> NMS 8250, identical on all three apart from IX ([args_20261203.out](../../scratchpad/args_20261203.out) for 25 command
> lines, probe [args.asm](../../probes/dos/args.asm) + [args_probe.py](../../probes/dos/args_probe.py);
> [pg0_20261203.out](../../scratchpad/pg0_20261203.out), probe [pg0.asm](../../probes/dos/pg0.asm); the sessions
> [session_ctrl_20261203.out](../../scratchpad/session_ctrl_20261203.out),
> [session_errors_20261203.out](../../scratchpad/session_errors_20261203.out)). The lab notes:
> [phase0-surface.md](../phase0-surface.md) "Contract C".

## Summary

A .COM file is loaded at `$0100` and called there, with all four pages RAM and interrupts on. It calls the DOS at
`$0005` (function in C), finds the top of its memory at `($0006)`, its first two arguments as ready-made FCBs at
`$005C` and `$006C`, and the rest of the command line at `$0080`. It ends with RET (the stack's top holds `$0000`) or
function 00h; both return to COMMAND.COM. Page 0 also offers the MSX slot routines, so a program can reach the BIOS.

## Specification

### Memory and entry

| item | value | |
| --- | --- | --- |
| `$0000`-`$00FF` | the system scratch area, used "for exchanging data with other programs" | `[P 1.3]` |
| `$0000` | the warm boot: a jump there returns to COMMAND.COM | `[P 4]` `[M]` |
| `$0005` | the BDOS entry, function in C | `[P 4]` |
| `($0006)` | the TPA's end; MSXDOS.SYS lies above it. `$D606` on all three machines | `[P 1.3]` `[M]` |
| `$005C`, `$006C` | the first two parameters as FCBs (drive, name, extension) | `[P 2.4]` `[M]` |
| `$0080` | the default DMA, and the command tail | `[P 2.4]` `[M]` |
| `$0100` | load and call address | `[P 2.4]` `[M]` |
| registers at entry | AF = `$0044`, BC = `$581A`, DE = `$0080`, HL = `$0000`, IX = a DPB address (per ROM), IY = `$DA40` | `[M]` |
| SP | `$D529`, with `$0000` on top: a RET goes to the warm boot | `[M]` |
| interrupts, slots | on; all four pages RAM (page 3's slot) | `[M]` |

Only the stack's top word and `($0006)` are things a program should rely on; the other registers are what Microsoft's
pair leaves, recorded so our pair can match them `[M]`.

### The FCBs and the tail

| item | value | |
| --- | --- | --- |
| FCB names | upper-cased, cut to 8.3; `*` fills the rest of the field with `?` | `[M]` |
| FCB drive byte | 0 none, 1 `A:`, 2 `B:`, FFh a drive that does not exist (`C:` on a one-drive machine, `x:`) | `[M]` |
| separators between arguments | space, `,`, `;`, `=`, `+`; `/` takes the next character with it (`/SW` gives `W`); `"` ends the parse with both FCBs blank | `[M]` |
| inside a name | `<`, `>`, `|`, `:` (when not a drive) stay part of it; a second dot ends the extension (`1.2.3` → `1` . `2`) | `[M]` |
| the tail at `$0080` | a length byte, the text after the command's name exactly as typed (case and spaces kept), then CR | `[M]` |
| the command's name | `A:ARGS` and ` ARGS` (a leading space) both run ARGS | `[M]` |
| inside a batch file | `%0`-`%9` are replaced before the parse: `ARGS %1 %2 %0` run as `ARGB one two` gives the tail ` one two ARGB` | `[M]` |

### Page 0's slot routines

Each called on the program's own memory, the same on the three machines `[M pg0]`:

| entry | the call | result | interrupts after |
| --- | --- | --- | --- |
| `$000C` RDSLT | page 3's slot, a byte of ours | the byte | off |
| `$0014` WRSLT | page 3's slot, E = A5h | written | off |
| `$001C` CALSLT | IY high = page 3's slot, IX = a routine of ours | it ran | off |
| `$0030` CALLF | RST 30h + slot + address | it ran | off |
| `$0024` ENASLT | page 3's slot into page 2 (H = 80h) | page 2 still answers | off |
| `$001C` CALSLT | the main ROM (EXPTBL), IX = `$009C` CHSNS | Z set: no key | on |

`$0038` passes interrupts to the BIOS: the de-facto calls recorded every interrupt reaching the BIOS's `$0038`
`[M bdosmap]`. The entries are the BIOS's published ones (MSX2 TH appendix 1) `[P]`; the Handbook's chapter 3 does not
list them for MSX-DOS `[P]`.

### `$0005`

The published functions are those of the Handbook's §4 `[P]`; zerobas's BDOS pages measure each one's behaviour through
the disk ROM. Under MSX-DOS:

| item | value | |
| --- | --- | --- |
| VERSION (0Ch) | HL = `$0022` | `[P 4]` `[M]` |
| function 00h | the warm boot: back at `A>` with no banner | `[P 4]` `[M]` |
| FCB functions | the ROM works on a copy of the FCB at `$DA40` ([rom-surface.md](rom-surface.md)); **afterwards the caller's FCB is byte for byte what the ROM leaves when it works on the caller's FCB itself** (through `$F37D`), for FOPEN, RDSEQ, SETRND, RDRND, FSIZE, RDBLK, FCLOSE, FMAKE, WRSEQ, WRBLK, FREN, FDEL, including +32..+36; the three bytes after +36 are never touched. So the copy goes back whole: 37 bytes | `[M [fcbcopy_20261203.out](../../scratchpad/fcbcopy_20261203.out)]` |
| absolute sectors (2Fh / 30h) | work with the buffer in any page | `[M phase0-f37d rule 7]` |

### What each FCB function writes in the FCB

Measured through `$0005` on FCBs whose bytes +13..+36 held a pattern; the same through `$F37D`; the same on the three
machines (the NMS 8250's clock aside, which stamps +22) `[M [fcbcopy_20261203.out](../../scratchpad/fcbcopy_20261203.out)]`:

| function | FCB bytes it changed |
| --- | --- |
| FOPEN (0Fh), FMAKE (16h) | +14..+31 (record size, file size, date, time, device, directory place, clusters) |
| RDSEQ (14h), RDRND (21h) | +32 (current record) |
| SETRND (24h) | +33..+35 (random record) |
| RDBLK (27h), one record | +33 (random record moved on) |
| WRSEQ (15h) | +16, +17, +24, +26..+30, +32 |
| WRBLK (26h), one record | +28, +30, +33 |
| FSIZE (23h), FCLOSE (10h), FREN (17h), FDEL (13h) | nothing (FSIZE: the random record already held the size here) |

A after SETRND differs between the two paths (25h through `$0005`, 12h through `$F37D`): SETRND publishes no A `[P 4]`.

### Keys and disk errors

| situation | what happens | |
| --- | --- | --- |
| Ctrl-C at console input | ends the program (system reset) | `[P 4, function 0Ah]` |
| Ctrl-C at a program's CONIN (01h), BUFIN (0Ah) or input 08h | `^C`, the program ends, back at `A>` | `[M [cmd_progenv_20261203.out](../../scratchpad/cmd_progenv_20261203.out)]` |
| Ctrl-C at DIRIO (06h, E = FFh) or raw input 07h | returned as 03h; the program goes on | `[M]` |
| Ctrl-C typed while a program prints with CONOUT (02h) | output stops at once with `^C`; the program ends | `[M]` |
| Ctrl-C during COMMAND.COM's DIR | `^C`, the listing stops, back at the prompt | `[M]` |
| Ctrl-S | output stops; any key resumes it | `[P 4]` `[M]` |
| Ctrl-P / Ctrl-N | printer echo on / off; with no printer ready, output stops (`$F23B` = 01) | `[P 4]` `[M]` |
| a read with no disk | "Not ready error reading drive A" / "Abort, Retry, Ignore?" | `[P 2.1]` `[M]` |
| R | retries: the same prompt while the disk is out; goes on once it is back | `[M]` |
| I | ignores this sector; the next read gives the prompt again | `[M]` |
| A | ends the command: back at `A>` | `[M]` |
| ... answered R | asked again while the disk is out; with the disk back, R goes on and the program gets A = 00h `[M [cmd_progenv_20261203.out](../../scratchpad/cmd_progenv_20261203.out), CF-3300, NMS 8250]` | `[M]` |
| A program's own RDABS (2Fh) or FOPEN (0Fh) meets "Not ready" | **A ends the program** (it never gets control back); **I returns to it with A = FFh** | `[M [cmd_progenv_20261203.out](../../scratchpad/cmd_progenv_20261203.out)]` |
| a write to a write-protected disk | "Write protect error writing drive A" / "Abort, Retry, Ignore?"; R asks again; I goes on (the next write asks again); A ends the command -- COPY asks once more after A; another key is echoed and the question asked again | `[M [cmd_open_wp_20261203.out](../../scratchpad/cmd_open_wp_20261203.out)]` |

## Open

- Page 1's contents and the slots after MSXDOS.SYS's start, beyond "all RAM" (completeness map S6) `[A]`.
- I on a write `[A]`.
- The CP/M BIOS jump table MSXDOS.SYS keeps (published as existing, "not normally used") `[P]` `[A]`.
- Which programs need more than this surface (D-P0CORPUS) `[A]`.

## Related

[rom-surface.md](rom-surface.md), [shell.md](shell.md) (what happens after the program ends),
[command-line.md](../command/command-line.md) (the line the user types), [README.md](README.md).
