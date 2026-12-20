<!--
Copyright (c) 2026 Joost Yervante Damad
SPDX-License-Identifier: BSD-2-Clause
-->

# How a page is made — the spec method

Developer documentation: how the pages in [command/](command/README.md) and [interface/](interface/README.md) are
written, reviewed and kept true. It was adapted from zerobas's `docs/spec-method.md` (commit `3b64ff46f`,
2026-12-03), where the method was made for zerobas's BIOS and BDOS call pages; what is specific to zerobas has been
replaced by this repository's equivalents, and its lessons on probe design are kept where they apply here.

The method comes from the *elephant and goldfish* model ([egm.dev](https://egm.dev/)):
- an author who knows everything (the **elephant**, the long-running session) drafts;
- reviewers who know nothing but the page (**goldfish**, fresh agents) report what is missing, unsupported or
  ambiguous.

## How this turned out (2026-12-16)

zerobas's method makes every page a specification: each rule is executable over the page's measured cases
(`*_rules.py`), a page goes FINAL after a clean review, and FINAL pages feed the gate. [spec-plan.md](spec-plan.md)
took that over for zerobas-dos. It is not what happened here:

- **The acceptance bar is the recorded-answer comparator.** Scripted sessions are run under Microsoft's MSXDOS.SYS
  and COMMAND.COM on the reference machines and their answers recorded ([tests/recorded/](../tests/recorded/));
  [compare_recorded.py](../tools/compare_recorded.py) judges our files against them, by the exactness levels of
  [spec-plan.md](spec-plan.md) ([dev-workflow.md](dev-workflow.md), "Test strategy").
- **The pages are reference descriptions of Microsoft's behaviour**, each sentence with its evidence tag (§3). No
  rules file was written and no page was marked FINAL. The interface pages had three review passes (§6,
  [spec-completeness.md](spec-completeness.md)).
- What the rules files' controls were for is done by the checks in `make check`: the comparator's own controls
  (`make comparator-test`), the message catalogue over every recorded screen (`make msg-catalogue`), the capture
  library's masking (`make capture-check`, `make capture-test`).

`tools/spec_rules.py` and `tools/spec_live.py` were copied from zerobas and are not used here (they still name
zerobas's paths; [dev-workflow.md](dev-workflow.md), "Copied tooling").

## 1. Where things go

- **One page per internal command** in [command/](command/README.md) (`DIR.md`, `COPY.md`, ...), plus concept pages
  for what several commands share: [command-line.md](command/command-line.md), [batch.md](command/batch.md),
  [messages.md](command/messages.md) (the message catalogue).
- **One page per contract** in [interface/](interface/README.md): boot-in (A), the ROM surface (B), the program
  environment (C), the shell (D); the address map is in its README.
- **A fact lives in one place.** A page LINKS to the page that holds a shared fact, never restates it: two copies
  drift.
- **Evidence** -- probe programs and session scripts -- lives in [probes/dos/](../probes/dos/) (the kept run scripts
  in [probes/dos/runs/](../probes/dos/runs/)); their outputs (the newer ones with a `Result:` line first) in
  [evidence/](../evidence/); the recorded answers in [tests/recorded/](../tests/recorded/). Pages cite them.
- **No state banner.** A page carries no DRAFT / REVIEWED / FINAL line; what is not known is in its Open list, and
  its review history is in git.
- **This method** lives here and nowhere else.

## 2. The page

1. **Title** and a **summary**: plain prose for a reader, no evidence tags. A command page is usage first: what the
   command does, its syntax and examples on top; BDOS calls, addresses and buffers in a marked implementation part;
   provenance in a footer.
2. **The specification**: tables and rules, each sentence carrying an evidence tag (§3).
3. **Machine differences**: per rule, whether it holds on every reference machine (§4), and each machine's reading
   where it does not, with its run file. Nothing is inherited from one machine to another, MSX1 to MSX2 included. A
   difference that is not the command's behaviour (screen width, date format, the clock chip) is said once, as such.
4. **Differences from Microsoft's**: what our files do differently NOW, with the TODO item that covers each.
5. **Open (not measured)**: every `[A]`.
6. **Related pages.**

**The page describes behaviour, not history (Joost, 2026-11-18, in zerobas).** A page states what Microsoft's files
do, and what ours do differently now. It never says what ours used to do: when a difference is fixed, its sentence
is deleted, not moved elsewhere on the page. The history lives in git and [todo/done/](../todo/done/). What a
finding MEASURED stays when it is evidence for a rule, phrased as the reference's behaviour with its citation; a
run's date is provenance and may stay.

## 3. Evidence tags and the one rule that matters

Every sentence of the specification carries one tag:
- **[M ...]** a measured row or case, naming its run file or recorded answer;
- **[P]** a published interface document's statement ([allowed-sources.md](allowed-sources.md));
- **[A]** assumed: not measured.

**A sentence the author DERIVED -- summarised, generalised, "therefore" -- still needs a row or an [A].** In
zerobas's pilot review every factual error sat in such a sentence; none sat in a cited row. The three review passes
on the interface pages here found the same.

Clean room (unchanged, see [allowed-sources.md](allowed-sources.md)): registers, RAM through the capture library
(which masks Microsoft's code and the ROMs' RAM code), VRAM, I/O ports, slot state and disk contents are readable. A
reference ROM byte, a byte of Microsoft's files read as code, a hook target or a disassembly never is.

## 3a. Probe design -- lessons carried over from zerobas

zerobas learnt these writing probes for its BIOS pages; each cost a wrong rule there. They hold for any probe here.

- **A setup must SEPARATE, not only be neutral.** Give every input a distinctive value, and put garbage unlike the
  expected result into every output. Otherwise "the call uses this input" and "the call writes a constant" look the
  same. One garbage value is itself a constant: give each input at least two values, chosen so the candidate rules
  disagree on them.
- **A sum of equal bytes pins only part of the byte.** 2048 equal bytes sum to 2048·x, which a 16-bit sum keeps only
  mod 32. Read bytes, or make the garbage address-dependent so a sum fits one layout only.
- **Set entry flags independently.** `cp 1` makes "Z set", "A = 1" and "carry clear" coincide; load A and F
  separately (`push` / `pop af`).
- **"Left as found" needs garbage that no plausible write produces,** and two garbage sets, so "untouched" differs
  from "rewrote the same constant".
- **A capture ends with a sentinel byte, and the decoder refuses when it is missing:** a short capture padded with
  zeros reads as real zero outputs.
- **Read the interrupt state twice.** An interrupt accepted DURING `ld a,i` makes P/V read 0 although interrupts were
  on (the NMOS erratum; openMSX emulates it). Follow a reading of "off" with `jp pe, $+5` / `ld a, i`: the second
  read decides.
- **A probe's setup must not use the call under test.** Set the state through other means, or the differences found
  may be the setup's.
- **No self-relative expectations.** Expected values come from the REFERENCE, never from our own other cases.
- **The probe's own registers are inputs too.** Load every register with garbage unlike the inputs just before the
  call (the alternate set and IX / IY included), and record them all after it.
- **A sentence may only claim what its check reads.** "Nothing else changes" needs a read of everything else, not of
  two neighbouring bytes.
- **When the reference itself does not reproduce an output, say so** and cite the two runs; a rule then states only
  what both agree on.
- **Every check has a control:** a mutation that must make it fail. Here: the comparator's controls
  ([test_comparator.py](../tools/test_comparator.py)), the catalogue's control row, the capture library's controls
  ([test_capture.py](../tools/test_capture.py)), `make transplant-selftest`.

## 4. References

- **The reference machines:** National CF-3300 (MSX1, the primary), Philips VG-8020 with a Sony HBD-F1 (MSX1),
  Philips NMS 8250 and NMS 8255 (MSX2; the 8255 has two drives), each with its own disk ROM. The openMSX machine
  names are in [dev-workflow.md](dev-workflow.md), "References". The VG-8020 with a Philips NMS 1200 was the first
  second MSX1 reference, dropped for an openMSX extension bug ([phase0-f37d.md](phase0-f37d.md) rule 6).
- **zerobas's disk ROM** is a fifth machine, C-BIOS's disk machine (0.35; 0.34 until 2026-12-20): Microsoft's answers are recorded there too
  ([tests/recorded_cb/](../tests/recorded_cb/)).
- **When the references differ,** the page records each. Oddities every reference shows are matched; a quirk of one
  machine is documented as not reproduced ([build-design.md](build-design.md) section 7e).

## 5. The loop for one command or contract

1. **Gather.** Read what is already measured: the page, the recorded answers that touch it, the runs in
   [evidence/](../evidence/), and zerobas's own measurements (its RAM map, its done items) where they cover the same disk-ROM cell.
2. **Measure** on Microsoft's pair, from a kept script in [probes/dos/runs/](../probes/dos/runs/). Prefer a MATRIX
   to a list: every input value, from a state built so that rival rules give DIFFERENT answers. Record every output
   the command could plausibly touch: screen, the calls into `$0005`, the disk afterwards, the cells.
3. **Write** the page (§2, §3).
4. **Record** what has lasting value as a session script and its recorded answer
   ([dev-workflow.md](dev-workflow.md), "What earns a place").
5. **Code** to the page, and judge our files against the recorded answers with
   [subject.sh](../probes/dos/runs/subject.sh). A difference is either our bug, or a rule the page did not state:
   measure, fix the page, then the code.
6. **File** each difference left as a TODO item ([dev-workflow.md](dev-workflow.md), "TODO items").

## 6. Review — depth and prompts

**Depth is adaptive** (Joost, 2026-11-17, in zerobas): rich pages get two reviewers per pass, small ones one; a
reviewer run costs on the order of 100k tokens.

Each reviewer is a FRESH agent that may read only the page(s) under review and the evidence files they cite: no
other repository file, no search, no runs. The two roles below are reading perspectives given to reviewer agents,
not people: the code is written by the maintainer alone for now ([README.md](../README.md)). The roles, verbatim:

**Implementer.** "Your role: you are the engineer who must IMPLEMENT the behaviour these pages
describe, with nothing but them. Report:
1. anything you would need that they do not say, or say ambiguously (the question you would ask,
   and why it blocks);
2. any claim its own cited data does not support (name the row and what it shows);
3. inconsistencies;
4. cases a reasonable implementation would hit that are neither specified nor listed as open.
A numbered list, most important first, one to three sentences each; no style, no praise; 'none'
for an empty category."

**Test writer.** "Your role: you must write the ACCEPTANCE TEST that decides whether an
implementation matches the reference, using only these pages. Report:
1. rules NOT pinned by any measured case, and the measurement that would pin each;
2. rules the measured cases could ALSO explain with a different rule — both rules, and the case
   that separates them;
3. citations that do not match the tables;
4. gaps in the open lists.
Same format."

For a page past its first pass, add to both: "Items the page already lists as not measured count
only if the list is wrong."

Score each finding -- real / already known / wrong -- and answer a real one by MEASURING, not by arguing.

## 7. When a review stops

zerobas's stopping test: a pass is CLEAN when it finds no rule pair the evidence cannot separate and no factual error
about the core rule; the page then goes FINAL. Here, as the comparator is the acceptance bar, a review's job is the
page's truth: factual errors are fixed, and rule pairs the cases cannot separate go to the page's Open list as `[A]`,
to be measured when the code meets them. The interface pages stopped after three passes on that basis
([spec-completeness.md](spec-completeness.md)). Findings that belong to another page move to that page.

## 8. Tests

A page does not replace a test: only a run notices that OUR code drifted. Here the tests are the recorded answers:
each session script's answer from Microsoft's pair on each reference machine, replayed against our files and judged
by the comparator. On every push, CI replays the C-BIOS answers our files agree on ([dev-workflow.md](dev-workflow.md),
"Three runs"). A page's Open list (`[A]`) is where a measurement, and often a script, is still missing.
