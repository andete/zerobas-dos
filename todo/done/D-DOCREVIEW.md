- [x] **THE DOCS REVIEW BEFORE THE FIRST PUBLIC RELEASE: SIX REVIEWERS' FINDINGS (D-DOCREVIEW).**
      🎚️ TIER 1 — release prep (paths, README, audit, **docs**, release). Filed 2026-12-16.
      Six fresh read-only reviewers, 2026-12-16 (spec-method.md §6 roles, plus two for the release):
      R1 the command pages as a new MSX user; R2 the command pages as test writer; R3 boot-in + rom-surface as
      implementer; R4 program-environment + shell as implementer; R5 all interface pages as test writer; R6 the
      contributor pages against today's code. The mechanical pass first: every link and every cited output resolves.
      Grouped by what fixing them takes. ✅ marks done.

      **A. Wrong or stale -- fix in the text (no new measurement).**
      - A1 boot-in.md:17,124,134 "Microsoft's MSXDOS.SYS never captured at entry": kcells:3 / m4_cmdplace:5 record
        it (BC = HL = its length). Close the open item to what is still missing (R3, R5).
      - A2 rom-surface.md:409 lists 03h-05h, 07h, 08h, 0Ah as unmeasured; the table at :217-219 has them (R3, R5).
      - A3 shell.md:34-35 and open :184 "whether the cells move with ($0006) not measured" -- :41 measures it (R4, R5).
      - A4 program-environment.md:39 IY = $DA40 fixed; it moves with ($0006). The interface address map
        (interface/README.md:36-65), :168 and rom-surface.md:321 give moving addresses as fixed: one sentence that
        all move by whole pages (R4, R5, R6).
      - A5 program-environment.md:35: "138 on the NMS 8250" is computed, not measured (137 / 142 were run); the
        CF-3300's base move is inferred from COMMAND.COM (no $50A9 line); say ours moves too (R4, R5).
      - A6 shell.md:56: the start writes $D613-$D6FF, not only to $D658; the batch FCB copy is 37 bytes,
        $D62F-$D653 (m4_cmdplace) (R4, R5).
      - A7 $4030's floor: m4_floor's result line says $DD08 on the NMS 8250, rom-surface.md:348 / m4_claim say
        $DD09 -- check and fix; and m4_floor shows $DD44 from a program: not "fixed per machine" (R5).
      - A8 rom-surface.md:349,390 "$50A9 changes no RAM" vs :326-329 (writes back a pending sector) (R3).
      - A9 command/README.md:30 CF-3300 "32 columns at start" -- 29 (DIR.md:52, DATE.md:17, MODE.md:15) (R1).
      - A10 "three machines" in command/README.md:30, interface/README.md:10, spec-completeness X1 -- four, plus
        C-BIOS; the NMS 1200 in spec-plan.md:19 / dev-workflow.md:58 -- the HBD-F1 (R1, R6).
      - A11 PAUSE_REM DRAFT 1 on the page, DRAFT 2 in the index (R1, R2).
      - A12 messages.md:34 INVALID_PARAMETER omits VERIFY; :37 "Strike a key" for FORMAT is the disk ROM's;
        :28 "File not found" in BASIC is BASIC's (R1, R2).
      - A13 BASIC.md:22-23 the NMS 8250 "no bytes-free line" and a figure for it (R1, R2).
      - A14 MODE.md:15-16 overlapping rows, [M] twice; MODE.md:29 / DIR.md:88 open lists name measured widths;
        DATE.md:79/83 and FORMAT.md:89-90 duplicates; TIME.md:40 seconds are set (D = 56); batch.md:39 Ctrl-C in a
        batch is measured (m1_brkreg); BASIC.md:39 vs :46 (R1, R2).
      - A15 citations: command-line.md:18-19 (m2_slice4 / m3_reload_drive show less than claimed), batch.md:26-30 and
        COPY.md:111 (SELDSK/CURDRV are in m2_copycalls, not m2_slice4), DATE.md:74 (HL differs too) (R2).
      - A16 build-design.md: milestone table (M2, M3 done; M4's "waits on $D606 + 3n" is D-M4RELOC, done); §6 heading;
        :38-40 future tense; :52 CODEEND $DB34 / stack $DB48; :97 03h-05h, 07h, 08h have entries; :229 $D6D4 (R6).
      - A17 spec-plan.md:8,44,149,165-175 "no code until..." and decided items still open; :77; :134 kernel extent
        (R6). spec-completeness.md:6,15,63,64 framed as before the code. phase0-surface.md:10,103-106,297,315-322 and
        phase0-f37d.md:210,216-220 stale. code-audit.md: fixed rows still listed, drifted line links (A2, A8, B2, B3).
      - A18 TODO.md: every item under "Phase 0"; D-P0BASELINE effectively done (R6).
      - A19 zerobas leftovers: clean-room-audit.md (disk/basic/tape targets, PROVENANCE.md, zerobas's tool links,
        history), allowed-sources.md:11-16,67-69,97,101,122 (MSX1-only scope, disk.asm), spec-method.md (docs/bios/,
        probes/bios/, make targets and tools that do not exist here), dev-workflow.md:58 (R6).
      - A20 contradictions: contract B and $4030 (allowed-sources.md:101,112 "walled" vs spec-plan.md:78 decided);
        phase0-f37d.md:211 "from zerobas's spec" vs spec-plan.md:78; clean-room-audit.md:18 "never automatic" vs
        make check (R6).

      **B. Missing text, from what is already known (our code or measurements).**
      - B1 one ordered start sequence for MSXDOS.SYS (boot-in / rom-surface), from build-design §3.2 and msxdos.asm (R3).
      - B2 a "writing a program: rely on / do not rely on" table at the top of program-environment.md, with the CP/M
        differences (HL = B,A, SFIRST's attribute at +13, $0003-$0004, drive byte FFh) (R4).
      - B3 command pages usage-first: a summary, syntax and examples on top; BDOS calls, addresses and buffers in a
        marked "Implementation notes" part; provenance in a footer. batch.md: how to make and run one, a sample (R1).
      - B4 command/README.md for users: the [M] / [P] / [A] legend; "MSX-DOS 1.03's behaviour; ours matches except
        where noted", with the exceptions; whether ours prints the same messages; a state line (not on real
        hardware yet) instead of DRAFT and dates (R1).
      - B5 a visible warning: COPY of a file onto itself cuts files over about 48 KB (COPY.md:26,83) (R1).
      - B6 a contributor's start: tools (tclsh too), the openMSX version, the ROMs and machine files (the HBD-F1
        machine file is zerobas's), C-BIOS / zerobas checkouts, the reference disk (DOSDISK) and what needs it, the
        evidence conventions (Result: line, kept scripts) (R6).

      **C. Rulings (the user, 2026-12-16).**
      - C1 contributors: **code by the maintainer only for now**; issues and reports welcome; revisit later (R6).
      - C2 **the recorded-answer comparator is the acceptance bar**: the pages are reference descriptions of
        Microsoft's behaviour; spec-plan / spec-method / spec-completeness are to say so (R6).
      - C3 **the DRAFT n banners go**, the review history stays in git (R1, R6).
      - B3 (usage-first command pages): **before the release**.

      **D. New measurements -- open items, not release blockers.** COPY's switch scope and a text source without
      Ctrl-Z; MODE 276 / 32X / 33; TIME 123 / 13p; VERIFY on / ONX; REN with a wildcard onto an existing name, and a
      missing drive; %0 as typed; [%]X; TYPE's wildcard choice on a disk with T2 before T1; DATE at MODE 10/20;
      FORMAT with a lower-case drive; AUTOEXEC's cold start; HL = B,A and $F306 = 01h for every function on all
      three ROMs; the relocation rule on the HBD-F1; IX at entry as the last ROM call's residue; a 31h-FEh sweep;
      $50A9's HL with three drives (R2, R3, R5). Each goes into its page's open list.
      ➕ 2026-12-16, the fixes: A1-A16, A18 and B1-B6 done (the command pages usage-first with Implementation notes
      and a provenance footer; command/README.md for users with the [M]/[P]/[A] legend; boot-in.md's ordered start;
      program-environment.md's rely-on table; COPY's onto-itself warning; README's setup list and Contributing);
      C1-C3 applied (no DRAFT banners on the user and interface pages; the comparator as the acceptance bar; code by
      the maintainer only); D's items in the pages' Open lists. Found on the way: m4_floor's result line named
      `$DD08` for the NMS 8250 (erratum added: `$DD09`); build-design's "our files take 3 March" for the NMS 8250's
      `DATE 3/3/85` was stale (ours shows 3 January there too, as Microsoft's).
      ➕ 2026-12-16, the release zip: `make release` ([make_release.py](../../tools/make_release.py)) writes
      build/release/zerobas-dos-msxdos1-0.1-preview.zip -- MSXDOS.SYS, COMMAND.COM, a bootable 720 KB disk (zerobas's
      blank base plus our two files, nothing of Microsoft's), README.TXT (MSX-DOS 1, not MSX-DOS 2 / Nextor),
      LICENSE.TXT; reproducible (fixed stamps). The disk boots on the four references and C-BIOS
      ([release_boot_20261216.out](../../scratchpad/release_boot_20261216.out)). ➕ 2026-12-16, published (the
      maintainer's go): the repository is public; tag v0.1-preview on 8baf6bc; GitHub prerelease
      https://github.com/andete/zerobas-dos/releases/tag/v0.1-preview with the zip (an anonymous download matches
      sha256 034388e1...790bf). Closed.
