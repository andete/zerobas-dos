<!--
Copyright (c) 2026 Joost Yervante Damad
SPDX-License-Identifier: BSD-2-Clause
-->

# zerobas-dos — spec plan

How the behaviour of `MSXDOS.SYS` and `COMMAND.COM` is specified before any code is written: what is specified,
against which references, to what exactness, and which measurements size the job. Rulings are Joost's, 2026-12-02.

## Purpose and scope

zerobas-dos is an open-source, clean-room MSXDOS.SYS and COMMAND.COM that run any program written for MSX-DOS 1.03 /
COMMAND 1.08. With zerobas's disk ROM, that gives a bootable MSX-DOS 1 disk with no Microsoft bytes on it.

- **Clean room:** see [README.md](../README.md), [allowed-sources.md](allowed-sources.md) and
  [clean-room-audit.md](clean-room-audit.md).
- **Generations:** MSX1 and MSX2, both running MSX-DOS 1.
- **References:** National CF-3300 (primary), Philips VG-8020 + NMS 1200, and openMSX's MSX2 machines. The disk ROM is
  a separate axis: the reference's own ROM, and zerobas's ([pins/zerobas.pin](../pins/zerobas.pin)).

## The five contracts

The spec is organised by boundary, not by file. MSXDOS.SYS has four neighbours, and COMMAND.COM has one more: the
user. Each boundary is measured and specified on its own. COMMAND.COM is itself a .COM program, so it also stands on
contract C.

```
                                   User
                                    ^ E  commands, prompts, errors
                                    v
   .COM programs                COMMAND.COM
        | C  $0005, page 0          ^ D  loads and reloads it
        v                           |
   +------------------- MSXDOS.SYS -------------------+
        ^ A  loads it, enters it    | B  which ROM entries it calls
        |                           v
   Boot sector                   Disk ROM
```

| | Contract | Between | What gets specified |
| --- | --- | --- | --- |
| A | Boot-in | boot sector + disk ROM → MSXDOS.SYS | load address, entry registers, the work area it may rely on, size limit. Microsoft's boot sector and zerobas FORMAT's must both load it. |
| B | ROM surface | MSXDOS.SYS → disk ROM | which ROM entries it calls, with their register contracts. Open until Phase 0. |
| C | Program environment | MSXDOS.SYS → any .COM | `$0005` for every function; page 0 (`$0000`, `$0005`/`$0006`, slot routines `$000C`–`$0024`, `$0030`, `$0038`, FCBs at `$005C`/`$006C`, `$0080`); registers and memory at entry; warm boot; ^C / ^S / ^P; `$0A` line editing; the `$F368` table |
| D | Shell loading | MSXDOS.SYS ↔ COMMAND.COM | loading and reloading COMMAND.COM, the "insert DOS disk" path, the cold/warm flag (`$F340`), what triggers AUTOEXEC.BAT |
| E | User | COMMAND.COM → user | each internal command, parsing, batch files and `%1`–`%9`, AUTOEXEC.BAT, wildcards, the prompt, errors and the keys they accept |

Contract C is specified as the program sees it, whichever side does the work. Where the disk ROM does it, zerobas's
BDOS pages already hold the evidence, and the page cites them.

## Rulings

Every acceptance rule checks against four levels:

| Level | What it covers | Bar |
| --- | --- | --- |
| Input | command-line syntax, switches, wildcards, the date/time formats DATE and TIME accept, prompt answers (A/R/I, Y/N), batch `%1`–`%9`, ^C / ^S / ^P | exact |
| Effects | which files exist; names, sizes, contents, attributes, date stamps; the state left behind (prompt, current drive, whether a batch file goes on) | exact |
| Information shown | the same files in the same order with the same sizes and dates; the same kind of error at the same moment | exact content, free form |
| Presentation | message wording, column layout, spacing, banner text | free |

DOS 1's COMMAND.COM has no redirection and no pipes. No program ever reads its screen output, which is why layout can
be presentation.

| Question | Ruling |
| --- | --- |
| Disk images | The effects level is required. Where the raw image differs byte for byte (cluster choice, directory slot, unused fields), the difference is measured and reported, not a failure. |
| `$0006`, the top of the TPA | Never lower than the reference's, on each disk ROM. Our resident kernel therefore fits in what Microsoft's uses (`$067A` bytes on the CF-3300). |
| DIR | Layout, including `/W`, is presentation. Files, order, sizes, dates and free bytes must match. |
| TYPE | Output is file content, so it must match exactly. |
| Version | Function `$0C` and the banner report MSX-DOS 1.03 and COMMAND 1.08. |
| Swap matrix | Both cross-combinations must work: our MSXDOS.SYS with Microsoft's COMMAND.COM, and the reverse. |
| Generations | MSX1 and MSX2. |
| Corpus scan | May record where a third-party .COM program jumps outside its TPA, and which kernel-RAM addresses it touches. It records addresses only, never values (zerobas's game-internal-addresses precedent). |
| Programs that peek into the kernel | Decided per address, once the corpus scan shows whether any exist. **Criteria (2026-12-03):** an address or behaviour a program relies on is honoured only when (1) the program depends on it -- its behaviour changes when the cell does not match, not a read in passing; (2) it holds on every reference machine (CF-3300, VG-8020 + HBD-F1, NMS 8250): a program that works only on some relied on one machine's accident, and gets no more than the references give it; (3) honouring it fits the budget (the kernel within Microsoft's size, `$0006` not lower) and constrains nothing else. A case failing any test is documented as not supported, with the reason and the evidence -- never patched in quietly. |
| When the code may start (2026-12-03) | Once the completeness map ([spec-completeness.md](spec-completeness.md)) has no open row except those Joost deferred. Dependencies nobody can name in advance are left to the corpus differential test: real programs run under our MSXDOS.SYS / COMMAND.COM and under Microsoft's, their outcomes (screen, files written) compared; every divergence becomes a measured row and a page update, judged by the criteria above. D-P0CORPUS turns into that standing test once there is an MSXDOS.SYS of ours to run. |
| Contract B | **Decided 2026-12-03: the de-facto disk-ROM entries Microsoft's MSXDOS.SYS itself calls** (`$4030`, `$50A9`, `$4462`, `$5604`, `$47B2`, `$402D`, `$5454`, plus DSKIO / DSKCHG), taken from our own trace on three vendors' ROMs ([phase0-surface.md](phase0-surface.md)), each entry's contract measured black-box by calling it. Why: mixing ROMs, MSXDOS.SYS and COMMAND.COM needs exactly what every ROM that runs Microsoft's MSXDOS.SYS provides; the published-only route ([phase0-f37d.md](phase0-f37d.md)) fails on the CF-3300. zerobas's spec is not the source; zerobas's ROM is one more ROM in the matrix. |
| Transplanting state between emulated machines (2026-12-03) | Allowed: a probe may copy bytes between two machines inside one openMSX process, even bytes Microsoft's or a ROM's code wrote, as long as they never leave the emulator (no file, no output). Only addresses and outcomes are recorded. |
| Transplanting code areas (2026-12-03) | Allowed: the same diff / transplant may include code areas (hooks, the inter-slot routines in RAM, Microsoft's resident kernel), so a machine may end up running Microsoft's code; the bytes still never leave the emulator. |
| Microsoft's code calling the ROMs (2026-12-03) | Allowed, as calls on an external interface: a probe may record where Microsoft's MSXDOS.SYS / COMMAND.COM calls into the disk ROM or the BIOS -- the call target (an entry address) and the registers at that moment. Never a PC inside either side, never a byte. |
| COMMAND.COM and MSXDOS.SYS calling each other (2026-12-03) | Covered by the external-interface ruling: their calls on each other (target, registers) and the addresses of cells one reads or writes in the other's memory may be recorded; never values, never a PC inside either. |
| MSXDOS.SYS's calls into the ROMs' RAM-resident routines (2026-12-03) | Approved explicitly by Joost ("yes, that hop only"): a probe may record calls from MSXDOS.SYS's code (its resident part, its page 0) into the disk ROM's (`$F100`-`$F37F`) and the BIOS's (`$F380`-`$F3AD`) RAM-resident routines: target and registers. Never a call or jump into MSXDOS.SYS's own code, never a PC inside it. |
| Addresses a ROM call writes (2026-12-03) | Allowed, addresses only: `capture.tcl`'s `cap::snap` / `cap::changed` report which RAM addresses changed on one machine between two moments (e.g. across a ROM call), as `cap::diff` does between two machines. Values in masked RAM never leave the interpreter; a page showing a ROM is never reported; `$FFFF` never. Checked with controls in `make capture-test`. |
| The page-0 address the disk ROM calls (2026-12-14) | Joost: "Yes, record it". The disk ROM's RAM code calls one page-0 address under Microsoft's MSX-DOS that is not a published entry; that address may be recorded, with the registers and slots at the call and at its return (its effect, as for the ROM calls of the 2026-12-03 ruling). Its bytes are not read. |
| The FCB an SFIRST passes (2026-12-16) | Joost: "Yes, record the FCB". The 37 bytes of the FCB at DE when Microsoft's code calls SFIRST (`$0005` / `$F37D`, C = 11h) may be recorded at that crossing, as its registers are -- that call's argument only, not the FCB at any other moment. Asked because Microsoft's bare DIR's search returns a volume label and no FCB of ours did ([shell.md](interface/shell.md)); session_probe's `ZB_FCB=1`. |
| Build decisions (2026-12-14) | From [build-design.md](build-design.md) section 7: a jump table at `$D606` kept, `$D700`-`$D702` decided after the corpus test; no CP/M BIOS table until a program needs one; the kernel first (M1 before M2); wording close to Microsoft's functional texts, our own copyright line; oddities every reference shows are matched (COPY NUL writes no file), a single machine's quirk is not (the NMS 8250's `DATE 3/3/85`). |
| Reading two disk-ROM areas (2026-12-03) | Allowed by Joost ("yes"): a probe may read `$F359` (the HL `$50A9` returns) and the RAM between `$4030`'s HL and drive B's FAT buffer (`$DD00`-`$DF97` covers the three machines). As those bytes might be code, the probe prints the area's zero / non-zero map and counts, and its byte values only where the area is sparse (at most 32 non-zero bytes); `$F359` is printed as data. |
| Reading cells found that way (2026-12-03) | Allowed: once a transplant identifies the cells that matter, the probe may read those cells' values (data, not code), and nothing around them. |
| Issues with zerobas's disk ROM | Reported to zerobas as they are found; Joost decides then whether to pause this project or go on (2026-12-03). |

## Acceptance backbone: the swap matrix

Each of the three parts can be swapped on its own, so every contract gets tested from both sides. On one machine that
gives 8 configurations; the NMS 1200 and the MSX2 machines repeat the set.

| MSXDOS.SYS | COMMAND.COM | Disk ROM | What it shows |
| --- | --- | --- | --- |
| MS | MS | reference | the oracle: every expected value comes from here |
| MS | MS | zerobas | zerobas's ROM against the oracle (zerobas's own gate already covers this) |
| ours | MS | reference | contracts A, B, C and D, as far as Microsoft's COMMAND.COM can see |
| ours | MS | zerobas | the same, on the ROM our MSXDOS.SYS ships with |
| MS | ours | reference | contract E, and that our COMMAND.COM uses only the published interface |
| MS | ours | zerobas | the same, on zerobas's ROM |
| ours | ours | reference | the free DOS on a stock machine |
| ours | ours | zerobas | the fully free disk: no Microsoft bytes anywhere |

The same case runs in every configuration. A mismatch in one row, with its neighbours green, shows which contract the
bug is in. Corpus programs also run in the "ours / ours" rows, scored against "MS / MS" at the effects level.

## How the spec pages work

[spec-method.md](spec-method.md) carries over. Each page is the user documentation and the specification at once,
and every rule it states is checked by code against measured cases.

- **Pages.** One concept page each for contracts A to D (C may split by area: page 0, console, warm boot). One page
  per internal command for E, plus concept pages for parsing, batch files and errors.
- **Evidence tags.** `[M]` (a measured row), `[P]` (a published document) or `[A]` (assumed) on every sentence. A
  derived sentence still needs a row or an `[A]`.
- **Rules files.** Each page gets a `*_rules.py` with its cases and rules, and every rule a control: a rival rule that
  must be false on at least one case it selects. Coverage is counted per output.
- **Cases are sessions.** A COMMAND.COM case is a disk image plus typed keys; its outputs are the screen text, the
  disk contents afterwards and the state left behind. A contract-C case is a .COM exerciser whose outputs are
  registers, page 0 and the memory it was given.
- **Message catalogue.** Each Microsoft message maps to a class ("file not found", "abort/retry/ignore", …). Rules
  compare the class, the moment it appears and the keys it accepts, never its wording. The catalogue is itself a
  measured table: which situation produces which class.
- **Review.** Fresh implementer and test-writer reviewers until a pass finds no rule pair the cases cannot separate. A
  FINAL page's cases become the gate rows, run on our files against the stored reference measurement.

## Clean-room hazards

In zerobas the reference code lived in ROM, which probes never captured; here it lives in RAM. The resident kernel
sits at `$D606`–`$DD0E` on the CF-3300, COMMAND.COM sits in the TPA, and both are on every disk image.

- **Masking in the probe library.** Captures replace the kernel range and COMMAND.COM's image with a hash. The library
  enforces this, so it does not depend on discipline: [capture.tcl](../probes/lib/capture.tcl) returns only cells a
  published document names as data or ranges the probe owns, and `make capture-check` fails any other memory read
  (D-P0MASK).
- **Disk images** are compared through FAT, directory and file contents. The two DOS files are compared by hash only.
- **PCs.** We record where a program jumps into the reference (the call target and its registers), as zerobas's
  `callseq` and game catalogue do. We never record a PC inside reference code, and never print decoded instructions
  there.
- **The ROM contract already mapped.** zerobas's `disk/docs/spec-diskrom-kernel.md` records reference caller PCs and
  call chains through the ROM (§1.3). If contract B builds on that surface, a provenance check comes first.

## Phase 0: measurements that size the job

No code until these four results are in. Together they turn "how big is this" into a count of contract items, each
tagged `[P]` or `[A]`.

1. **The ROM's own `$F37D` (decides contract B).** Under DOS, `$F37D` may point into Microsoft's RAM kernel, so
   zerobas's "answers the same as `$0005`" may be measuring MSXDOS.SYS. Instead: boot a data disk into BASIC (no
   MSXDOS.SYS loaded) and call the ROM's `$F37D` for every function, including `$0A` line input and console I/O with
   RAM in pages 0 and 1. On the CF-3300, the NMS 1200, zerobas's ROM and an MSX2 DOS 1 ROM.
2. **Surface inventory.** Every cell and entry in contracts A to D: page 0, the `$F368` table, entry registers,
   warm-boot paths, how COMMAND.COM is loaded and reloaded, the cold/warm flag. Each marked `[P]` or `[A]`.
3. **Corpus dependency scan.** The disk corpus on Microsoft's files, watching jumps and memory accesses from TPA code
   that land outside the TPA (other than `$0005` and `$0000`). Addresses only.
4. **Swap-matrix baseline.** The Microsoft-file configurations on each ROM and machine, recording the reference
   transcripts every later rule is checked against.

Then Joost gets the job size: contract items per page, programs needing kernel internals, and contract B's answer.

## Order of work

1. Scaffold the repo, and add RAM masking to the probe library before any capture (both done 2026-12-03).
2. Phase 0, measurements 1 to 4.
3. Size report to Joost, with contract B decided on the `$F37D` evidence.
4. Spec pages and rules for A, C and D (MSXDOS.SYS), reviewed until FINAL. Then build.
5. Spec pages for E (COMMAND.COM), one internal command at a time, with the message catalogue. Then build.

Still open for Joost: contract B (after measurement 1); which kernel-peeking addresses to support (after the scan);
whether the NMS 1200 and MSX2 rows join the swap matrix from the start; the provenance check on zerobas's kernel ABI
spec before contract B relies on it.
