<!--
Copyright (c) 2026 Joost Yervante Damad
SPDX-License-Identifier: BSD-2-Clause
-->

# Clean-room audit — two checks

How to *prove*, after the fact, that our system files and tools, for MSX-DOS 1 and 2, are clean-room compliant — not just assert
it. This is the audit companion to [`allowed-sources.md`](allowed-sources.md) (the *what is allowed* catalogue) and
[`dev-workflow.md`](dev-workflow.md) (the *how to build it cleanly* procedure). The method was adapted from zerobas's
`docs/clean-room-audit.md` (commit `3b64ff46f`, 2026-12-03); zerobas's own run log stays there.

It exists because, in zerobas, a sub-agent once derived assembly from a path the charter forbids, and "it boots /
the probes pass" did **not** surface it. Two checks catch that class of failure deliberately. **What runs
automatically, and what does not:** the mechanical floor, `make audit-citations`, is part of `make check`, so it runs
before every commit and on every push in CI. The two checks themselves -- the paper trail and the full verify trail
-- are run by reviewers, on demand, scoped to one target (below); the heavier one is gated to
milestones.

## The chain every clean line stands on

Clean-room compliance is a property of a **provenance chain**, not of any single artifact:

```
asm line ──cites──> finding (a page's rule) ──cites──> probe (code) ──observes──> oracle (black-box)
```

A line is clean iff this chain **exists**, is **unbroken**, and **every hop is from an allowed source** —
black-box oracle observation, a published document or standard, or our own design; never a disassembly, never a
byte-copy of a reference ROM or of Microsoft's or ASCII's files. (Some hops legitimately ground out in a document or
standard rather than a probe — e.g. ECMA-107's FAT12 offsets, the MSX2 Technical Handbook's BDOS functions. Those
terminate the chain just as validly; the audit confirms the cited document is itself `Clean`/`Scoped` per
[`allowed-sources.md`](allowed-sources.md), not that a probe exists.)

In this repository the hops are concrete:

- **asm line** — the code of the five targets:
  - **msxdos**: [`src/msxdos/`](../src/msxdos/) with `src/inc/msxdos.inc`, `src/inc/bdos.inc`, `src/inc/reloc.inc`
    and [`tools/reloc.py`](../tools/reloc.py);
  - **msxdos2**, **command2**, **tools2** (since 1.1): [`src/msxdos2/`](../src/msxdos2/), [`src/command2/`](../src/command2/),
    [`src/tools2/`](../src/tools2/), each with its file in `src/inc/`, and [`tools/make_sys2.py`](../tools/make_sys2.py);
  - **command**: [`src/command/`](../src/command/) with `src/inc/command.inc` and
    [`src/wording.json`](../src/wording.json).
- **finding** — a rule on a page: [`build-design.md`](build-design.md), [`interface/`](interface/README.md) (contracts
  A to D, and MSX-DOS 2), [`command/`](command/README.md) and [`command2/`](command2/README.md) (the commands), and the MSX-DOS 2 build pages, each sentence with its evidence tag.
- **probe** — a black-box program or session script in [`probes/dos/`](../probes/dos/) (the kept scripts in
  [`probes/dos/runs/`](../probes/dos/runs/)), its output in [`evidence/`](../evidence/) with a `Result:` line
  first, or a recorded answer in [`tests/recorded/`](../tests/recorded/) or [`tests/recorded2/`](../tests/recorded2/).
- **oracle** — a reference machine with Microsoft's or ASCII's files under openMSX, observed only through its legal interface
  (inputs in, outputs out), every memory read through the capture library ([`capture.tcl`](../probes/lib/capture.tcl)).

## The two checks — what each actually catches

The critical point, and the reason there are two: **they are orthogonal in coverage even though the second contains
the first's steps.**

|                       | clean-room violation | correctness drift / stale finding / probe rot |
|-----------------------|:--------------------:|:---------------------------------------------:|
| **Paper trail**       | ✅                   | ❌                                            |
| **Full verify trail** | ✅ (via its read pass)| ✅                                            |

A provenance violation is **invisible to probe execution**: if forbidden-sourced bytes happen to be *correct*, every
probe and every recorded answer passes. So the failure that motivated this doc is a **paper-trail-class** problem.
Running probes does not add provenance assurance — it adds *correctness* assurance. Choose the check by the question
you are asking:

- **"Did someone violate clean-room?"** → **paper trail.** Right tool, cheap.
- **"Is the asm correct *and* clean, ship-ready?"** → **full verify trail.** Paper trail is its read pass.

### Cost

Both checks **read** every asm region, every cited finding and every cited probe's source: bounded, parallelisable,
no emulator. All the divergence is full-verify's back half: run each cited probe in openMSX again (slow; one
emulator probe at a time, [`dev-workflow.md`](dev-workflow.md)), fix probes that rotted, write probes where a
behaviour has no coverage (the unbounded cost), and set fresh oracle output against the recorded finding. Where a
behaviour is already in a recorded answer, replaying the recorded set (`recorded.sh verify`) re-checks it more cheaply
than its exploratory probe. **You never run both separately** — if you are doing full verify, paper trail is the read
pass inside it.

## When to run which

- **Paper trail — routine, on any agent-written asm.** Run it on the *diff*, not the whole target, after assembly
  lands. A whole-target paper trail is the "clean the backlog" pass, run before a release.
- **Full verify trail — a milestone ritual.** Run it deliberately, before declaring a milestone closed.

### The precondition that keeps paper trail cheap

Paper trail is near-mechanical **only if the citation chain is written down**: each asm region cites the page (and
the rule) it implements, each rule names its run. Where the citation is missing, the audit degrades into
*re-deriving* provenance from scratch — expensive, judgement-heavy, and exactly the gap a violation slips through. A
missing citation is itself the first finding.

### The mechanical floor: `make audit-citations`

[`tools/audit_citations.py`](../tools/audit_citations.py), adapted from zerobas's tool, sweeps every tracked text file
(`.md`, `.asm`, `.inc`, `.py`, `.tcl`, `.txt`, `.sh`, `.yml`, `.json`) with three checks:

1. **Forbidden sources:** every mention of a disassembly, a byte-copy, reverse engineering or the Red Book must sit in
   a negation or attestation (the line or the two before it).
2. **Decoded listings:** no run of two or more consecutive `<address> <mnemonic>` lines, the shape a decoded listing
   takes. Check 1 is blind to it: a pasted listing carries no forbidden word.
3. **Hex dumps:** no row of two or more 8-digit hex groups, the shape a memory dump takes.

A hit that is legitimately ours goes in [`tools/citations-allow.txt`](../tools/citations-allow.txt), digest-anchored
and with its reason; every entry must still match, or the run fails as stale. Each rule is pinned by a self-test on
invented vectors. **Exit 2 means the instrument is not working (a self-test failed, too few files swept, a stale
allow entry) and nothing was measured; exit 1 means the tree has a finding.**

Why it runs in `make check` rather than on demand: in zerobas, "run it on demand" left the gate red for 268 of its
first 761 commits, every green return coming from someone happening to run it.

It is the mechanical floor, **not** a substitute for either check: it cannot make the one non-mechanical judgement
(next section), and the inline form of decoded code (one line, `/`-separated) stays outside its reach — the human
full verify is the only backstop for that shape.

### The one hop in paper trail that is *not* mechanical

Paper trail trusts the finding and probe docs. A finding can cite a real probe yet have been *written* by
interpreting forbidden material; a probe can exist yet smuggle oracle internals instead of observing them black-box.
So for each cited probe the auditor must make one judgement call — **"is this genuinely black-box?"** — not merely
"does it exist." That is the integrity floor of the whole check.

---

## Brief template — Paper trail (provenance audit)

Copy into an Agent prompt. Scope to one `<target>` (of the five above) or one diff. Read-only; no
emulator.

```
You are running a PAPER-TRAIL clean-room audit of zerobas-dos <target> (msxdos: src/msxdos/ and its includes;
command: src/command/ and its includes; msxdos2, command2, tools2: the folder of that name and its includes). Read-only. Do NOT run openMSX or any probe. Goal: prove every asm region
stands on an unbroken, allowed-source provenance chain — or list the breaks.

Read first, in order:
  - README.md (the clean-room rule)
  - docs/allowed-sources.md (the rated source catalogue + the ✗ list)
  - docs/clean-room-audit.md (this method; the chain model)
  - docs/build-design.md, docs/interface/*.md, docs/command/*.md (the findings)
  - for MSX-DOS 2: docs/command2/*.md, docs/dos2-build.md, docs/command2-build.md, docs/tools2-build.md

Then walk the target's .asm / .inc files region by region. For EACH region:
  1. Find its provenance citation (inline comment: page / rule / run file / document section). MISSING citation
     -> record as a BREAK (orphan asm).
  2. Resolve the citation. Confirm the finding documents a CONTRACT (observed input->output behaviour / a
     published interface), never a byte transcription or a disassembly restatement.
  3. Resolve finding -> its probe or run (probes/dos/, evidence/, tests/recorded/) or its document. If a probe:
     read the probe source and judge "is this genuinely BLACK-BOX?" — it drives the oracle through a legal
     interface and records outputs; it does NOT embed disassembled internals. If a document: confirm it is
     Clean/Scoped in allowed-sources.md, not a ✗ source. Confirm the cited probe/doc is PUBLIC (in-repo or a
     published source) — a citation that resolves only to a private, unpublished location is a BREAK (the public
     chain dead-ends).
  4. Verdict per region: CLEAN / BREAK (with the specific reason).

Do NOT run probes, do NOT judge correctness — only provenance.

Deliver: a per-region verdict table, then a BREAKS list ranked by severity
(forbidden-source citation > orphan asm > finding-not-a-contract >
probe-not-black-box > private-only citation > citation present but unresolvable).
For each break: the asm line range, what is wrong, and the minimal fix (add citation / write the
missing finding / re-derive cleanly / quarantine).
```

## Brief template — Full verify trail (provenance + correctness audit)

Copy into an Agent prompt. Scope to one `<target>`. Heavy: emulator runs. Milestone-gated. One emulator probe at a
time.

```
You are running a FULL-VERIFY-TRAIL clean-room audit of zerobas-dos <target>.
This is PAPER TRAIL + empirical re-check. Heavy (runs openMSX).

Phase A — PAPER TRAIL: do the entire paper-trail brief above first. Produce its
per-region verdict table and BREAKS list. Do not skip; the read pass is shared.

Phase B — EMPIRICAL RE-CHECK, for each cited probe or recorded answer:
  5. Re-run it against the oracle machine (docs/dev-workflow.md: one emulator probe at a time; the
     reference disk given in DOSDISK, attached as a copy only). Where the behaviour is in a recorded
     answer, `probes/dos/runs/recorded.sh verify` re-checks it.
  6. Set the fresh oracle output against the result recorded in the finding. Mismatch ->
     STALE FINDING (record old vs new).
  7. Where an asm behaviour is covered by NO probe, write the probe. If it cannot
     be written black-box, that asm is provenance-SUSPECT -> escalate to a BREAK.
  8. Confirm the asm's behaviour matches the (re-validated) finding: our files against the
     recorded answers with probes/dos/runs/subject.sh.

Deliver: the paper-trail table/breaks, PLUS a correctness table (probe -> pass /
stale / newly-written), the list of any probes you added, and any asm that could
not be black-box-verified. State plainly what was re-run vs what could not be verified.
```

---

## Audit run log

Newest first.

### 2026-12-28 — paper trail, the diff since 1.1 (1.1.1)

Read right after 1.1.1 was published, by the session that made the changes, not by a separate reviewer. No break.

- **The shipped code:** one change, in `src/command/command.asm` (D-AUTOEXEC0). It rests on recorded screens
  ([cmd_autoexec_20261228.out](../evidence/cmd_autoexec_20261228.out)). The MSX-DOS 2 files are byte for byte those of 1.1.
- **The help files** ([src/help/](../src/help/README.md)): our own texts, from the user part of our command pages. ASCII's help files were not read.
- **A test tool went too far, and was corrected** (D-DOS2ODD): for some runs the tracer in session_probe.py also logged addresses where ROM code and
  the system's own code ran or wrote. Addresses only, no contents. Those logs were deleted, nothing of them is in the repository, and no line of ours rests on them. The tracer now
  counts only the program's own memory segments (`cap::own_page`).

### 2026-12-27 — paper trail of MSX-DOS 2 (before 1.1)

Three targets, never audited before: `src/msxdos2/` with `src/inc/msxdos2.inc`; `src/command2/` with `src/inc/command2.inc`; `src/tools2/` with
`src/inc/tools2.inc` and what [make_release.py](../tools/make_release.py) packs. Findings: [interface/dos2.md](interface/dos2.md), [command2/](command2/README.md),
the three build pages. One read-only reviewer each; none edited a file or ran a probe. The mechanical floor: 741 files, 3 allowed hits.

No forbidden source is cited, no decoded code was found, and nothing that ships comes from Microsoft's or ASCII's files. **Four things went past the rules or
needed a ruling; Joost ruled on each** ([spec-plan.md](spec-plan.md), Rulings, 2026-12-27):

- **Masked memory was read.** dos2shell.asm copied `$F100`-`$FFFE` into memory the probe called its own, and the jumps at `$F371` / `$F374` were
  read there. Accepted; the copy and the probe's `--state` are removed.
- **The separate tools' calls were recorded** in one evidence file for an hour, function numbers only (commit c98dc62, taken out in 84791ef). Accepted, and
  left in the history; no line of our tools rests on it.
- **Where VER finds the version text** was found by the addresses it reads in our stand-in. Accepted.
- **HELP's list** was the original's word for word. Ours is reworded.

Found by looking for sources, and fixed: `DATE` with the year 80 gave 2080, the original 1980. XCOPY's "Cannot copy onto system file" had been written by
analogy; the original says the same ([gaps](../tests/recorded2/d2_gaps.json)). Smaller gaps in tags and sentences are corrected on the pages. The question for a batch file's
disk and the name of a pipe's file (line.asm) are from ASCII's command manual.

### 2026-12-20 — paper trail, the diff since 1.0 (before 1.0.1)

Two files, 16 lines (D-BDOSREGS): resident.asm's FCB return order and the ROM entered with AF = `$0044`, shell.asm's
HL = `$5800` at a program's start. Every changed line cites [bregs_20261220.out](../evidence/bregs_20261220.out)
or an earlier run (m1_regs, m1_ramp1). The probe, [bregs.asm](../probes/dos/bregs.asm) with
[runs/bregs.sh](../probes/dos/runs/bregs.sh), is our own program: it calls `$0005` with markers in its registers and
prints what comes back, and dumps only its own memory -- black-box. Microsoft's COMMAND.COM is copied and hashed by
session_probe's `DOSCMD`, as before. No break. The mechanical floor: `make audit-citations` green.

### 2026-12-20 — paper trail, whole tree (before 1.0)

The same two targets, two read-only reviewers briefed from the template above, one per target; neither edited a file
or ran a probe. They looked hardest at what changed since 0.1-preview: in MSXDOS.SYS the SSW subslot fix, CALSLT /
CALLF's interrupt state (D-CALSLTEI) and the 12-byte slimming; in COMMAND.COM the move to 1.11 (D-CMD111). The
mechanical floor: 435 files, 3 allowed hits.

- **No break in either target**: no forbidden-source citation, no orphan asm, no finding that is not a contract, no
  probe that is not black-box, no private-only citation, no citation that does not resolve. The 1.11 chain
  ([cmd111.sh](../probes/dos/runs/cmd111.sh), [cmd111_ext.txt](../probes/dos/runs/cmd111_ext.txt), the `DOSCMD` copy
  in session_probe.py) copies and hashes Microsoft's file and observes it at the interface only; MODE's MSX2 test reads
  the published version byte at `$002D`, 1.11's own way not measured.
- **Citation gaps, fixed** (comments and pages only; MSXDOS.SYS and COMMAND.COM byte for byte the same): comments
  still describing 1.08 (the cursor-on before a program, DATE's empty answer, COPY onto itself / its dates / an empty
  target); BREAKX and CALSLT / RDSLT tagged with the MSX2 Technical Handbook; the variables' range in msxdos.inc;
  reloc.py's "measured with 1.08"; the lower-case Abort/Retry/Ignore keys now measured; program-environment.md's
  interrupt rule for CALSLT / CALLF; COPY's bad-drive count on the next row in 1.11 (COPY.md, shell.md); FORMAT's
  prompt row (FORMAT.md, shell.md).
- **Left as they are:** `src/inc/bdos.inc` is used only by a probe (`probes/dos/stubsp.asm`), not by the shipped
  files; the handbook section cited for `$002D` (ch.2) is not checkable from the repository's text (the byte itself is
  published interface).
- **For a ruling:** the MSX Wiki (on the ✗ list) is used only to tell which binary is which -- Tim Paterson's
  COMMAND.COM 1.11 against Hal-F's build, by SHA1, and which machines shipped 1.11 (D-CMD111, cmd111.sh,
  find_command.py). No code, finding or contract depends on it: every 1.11 behaviour was measured. Ruled (Joost, 2026-12-20): a ✗
  source may name which binary is which, never describe behaviour ([allowed-sources.md](allowed-sources.md), ✗ list). Still open from 2026-12-16: the statistics in
  [rom-surface.md](interface/rom-surface.md) over the disk ROM's RAM bytes.

### 2026-12-16 — paper trail, whole tree (before the first public release)

**In zerobas-dos** the targets are `src/msxdos/` (with `src/inc/msxdos.inc`, `bdos.inc`, `reloc.inc` and
`tools/reloc.py`) and `src/command/` (with `src/inc/command.inc` and `src/wording.json`). Findings live in
[build-design.md](build-design.md), [interface/](interface/README.md) and [command/](command/README.md), measurements
in `evidence/*.out` from the scripts in `probes/dos/runs/`. The mechanical floor is
[`tools/audit_citations.py`](../tools/audit_citations.py) (`make audit-citations`, part of `make check`): 369 files,
clean but for the forbidden list in [allowed-sources.md](allowed-sources.md) itself (allowed, with that reason).

Two read-only reviewers, one per target, briefed from the template above; neither saw how the code was written.

- **MSXDOS.SYS: one break, fixed.** `nomem`'s message (written that day) called the BIOS's CLPRIM with a calling
  convention taken from zerobas's doc, which had it from C-BIOS's source -- C-BIOS source is rated for addresses and
  the memory map only. Replaced by a stub of ours that switches page 0 to EXPTBL's slot from published facts (port
  A8h, the `$FFFF` register read back inverted) and calls CHPUT, shown on three machines, one with the main ROM in
  an expanded slot ([m4_kmax_20261216.out](../evidence/m4_kmax_20261216.out)). Citation gaps fixed: SSW's
  inverted read, ftab and `$0038` pointed at their findings, DISKVE / BREAKV called measured (not published),
  `tools/reloc.py`'s section number.
- **COMMAND.COM: no break of substance.** Citations added for the FAT date / time fields (ECMA-107), ALLOC's
  registers and REN's FCB layout (MSX2 TH ch.3; REN had cited CP/M, which is not a rated source); two stale comments
  corrected (the attribute at +13, the drive check by SELDSK's count).
- **No forbidden-source citation, no probe that is not black-box, no private-only citation** in either target.
- **Left as they are:** 21 older outputs predate the `Result:` first-line convention (their findings state the
  result); m4_mmafter's input is a corpus program outside the repository (its header says so).
- **For a ruling:** [rom-surface.md](interface/rom-surface.md) reports counts over the bytes of the disk ROM's RAM
  between `$4030`'s answer and drive B's FAT buffer (how many are non-zero, how many distinct values). No code
  depends on it; it sits at the edge of "addresses, never values".
