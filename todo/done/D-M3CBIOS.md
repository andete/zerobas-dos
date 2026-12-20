- [x] **SEVEN RECORDED SCRIPTS WAIT OUT OF CI FOR A NEWER ZEROBAS DISK ROM THAN C-BIOS 0.34'S (D-M3CBIOS).**
      🎚️ TIER 2 — M3 ([build-design.md](../../docs/build-design.md) 5). Filed 2026-12-16.
      Microsoft's answers on C-BIOS 0.34 (zerobas's disk ROM) are recorded ([tests/recorded_cb/](../../tests/recorded_cb/),
      [recorded_cb.sh](../../probes/dos/runs/recorded_cb.sh)); our two files agree on 13 of 22 scripts there (17 since 2026-12-17: cmd_open_misc, cmd_drive, cmd_more and session_ctrl, below), which CI replays
      ([ci_scripts.txt](../../tests/recorded_cb/ci_scripts.txt)). The other nine
      ([m3_cbios_judge_20261216.out](../../evidence/m3_cbios_judge_20261216.out)):
      **zerobas's side, the disk-error handler** -- session_errors, cmd_open_wp, cmd_progenv: zerobas calls DISKVE's
      handler with its BIOS window open (page 0 on the main ROM; the references: every page RAM), and its console
      bodies save `$A8` in one cell (PG_SV_A8, br_mainin / pg0_mainrom_out). Our handler prints through the ROM's
      CONOUT / CONIN (as Microsoft's handler's crossings show: BREAKX, CHSNS, CHPUT per character, the ROM's held key --
      [m3_handler_20261216.out](../../evidence/m3_handler_20261216.out)), so the nested call overwrites the cell and Retry
      never comes back. Printing through the BIOS instead fixed C-BIOS but broke the held key on the references
      (session_errors: typed-ahead keys), so it was not kept. Reported to zerobas's inbox 2026-12-16: a re-entrant save,
      or the handler called outside the window.
      **zerobas's side, SFIRST's DTA drive byte** -- cmd_reload_drive: with B> current, SFIRST for an FCB naming drive A
      leaves 2 (B) at the DTA's first byte on zerobas's ROM, 1 on the CF-3300's; Microsoft's COMMAND.COM FOPENs that DTA
      entry to run a program, so the C-BIOS recording asks for drive B at A:TINY (the references never do). Ours FOPENs
      the FCB it searched with, as every Microsoft ROM behaves: kept. Halves: M1 asks as recorded, M2 not
      ([m3_reload_drive_20261216.out](../../evidence/m3_reload_drive_20261216.out)). Reported to zerobas's inbox
      2026-12-16.
      **zerobas's side, device names** -- cmd_copy: zerobas's FCB functions know no `CON` (FOPEN A = FFh; the CF-3300:
      A = 00h and an RDBLK that reads the keys), so `COPY T1.TXT CON` / `NUL` write disk files `CON.` / `NUL.` there and
      `COPY CON C6.TXT` copies that file, reading no key, under either pair; which typed keys then reach the command line
      differs ([m3_con_20261216.out](../../evidence/m3_con_20261216.out)). Reported to zerobas's inbox 2026-12-16.
      **Timing, not behaviour** -- cmd_more (Ctrl-C during TYPE not taken), session_ctrl (one command line fewer around
      Ctrl-S): each half of the swap agrees on C-BIOS, only both ours together differ: when the key lands (a Ctrl-C during
      a disk read is lost by chance under Microsoft's too) ([m3_halves_20261216.out](../../evidence/m3_halves_20261216.out));
      cmd_open_misc: only where a picture splits the stream (`BASIC A:HI.B` / `.BAS`). **Left:** cmd_drive, COPY's stale
      Write error (COPY.md), as on the references; making cmd_more / session_ctrl timing-proof means recording their
      answers again on all five machines.
      ➕ 2026-12-17, cmd_open_misc was not timing: `BASIC A:HI.B` is Microsoft's 12-character answer at the start's
      date prompt (C-BIOS reboots on `BASIC HI`, so the typed-ahead line lands there). Measured on the CF-3300 and the
      VG-8020 + HBD-F1 ([date_answer_20261217.out](../../evidence/date_answer_20261217.out),
      [date_answer.sh](../../probes/dos/runs/date_answer.sh)): DATE's / TIME's answer takes 12 characters, the ROM's BUFIN
      rings the bell past that; and a line that leaves a state spoils the next answer whatever it is (a valid date is
      set, then "Invalid date"), not only an empty one (DATE.md). Both fixed in our COMMAND.COM (cmddate.asm). All recorded
      scripts again ([date_regress_20261217.out](../../evidence/date_regress_20261217.out)): the references as before; on
      C-BIOS cmd_open_misc agrees (into CI), 16 of 22 this run (cmd_more and session_ctrl by timing, kept out of CI).
      ➕ 2026-12-17, cmd_drive's stale Write error ([copy_stale_20261217.out](../../evidence/copy_stale_20261217.out),
      [copy_stale.sh](../../probes/dos/runs/copy_stale.sh)): only the first COPY after COMMAND.COM was loaded, and only
      with the TPA past the last program still holding what the load left there (after six programs of ours that
      overwrite `$0100`-`$0184`: no FOPEN, no message). Microsoft's bytes decide it, so the search stops; ours does not
      reproduce it (COPY.md). Joost 2026-12-17: the comparator accepts it, counted by its reason; cmd_drive then agrees
      on all five machines and joins CI ([copy_accept_20261217.out](../../evidence/copy_accept_20261217.out)).
      ➕ 2026-12-17, cmd_more / session_ctrl were not timing alone: Microsoft's TYPE reads one buffer (`$0100`-`$C2FF`, one
      27h of C200h bytes) and then prints; ours read 128 bytes at a time, printing between reads, where a typed Ctrl-C
      could be lost to a disk read (the comparator does not judge the calls of a line with Ctrl-C, so it never showed).
      Ours now reads as Microsoft's ([type_read_20261217.out](../../evidence/type_read_20261217.out), TYPE.md). Both
      scripts then agreed on C-BIOS in four runs of four and join CI; the NMS 8255's cmd_more showed a new scroll-tear
      form, which the comparator's untorn now drops ([type_regress_20261217.out](../../evidence/type_regress_20261217.out)).
      Left on C-BIOS: the five scripts on zerobas's side.
      ➕ 2026-12-17, zerobas's fixes (device names in the FCB functions; the disk-error handler entered with page 1 on
      RAM) re-run on a machine built from zerobas 9bd48674c, Microsoft's pair recorded there
      ([m3_zbfix_20261217.out](../../evidence/m3_zbfix_20261217.out), [m3_zbfix.sh](../../probes/dos/runs/m3_zbfix.sh)):
      cmd_copy and cmd_reload_drive agree; Retry comes back. Left: Microsoft's handler on zerobas's ROM ends no row
      after its answer (0.34 too; never on the four references, where ours agrees) -- reported to zerobas's inbox; and
      cmd_progenv's PROGENV 4 (DIRIO polled, Ctrl-C) gives R=FF under ours after PROGENV 2 and 3, R=03 alone: ours to
      look at. The fixes reach C-BIOS's own machine with the next disk-ROM tag; CI stays on 0.34 until then.
      ➕ 2026-12-17, zerobas d11245c65 (its `$5183` prints the CR LF Microsoft's handler calls it for):
      session_errors and cmd_open_wp agree ([m3_zbfix2_20261217.out](../../evidence/m3_zbfix2_20261217.out)). Left on
      zerobas's side: PROGENV 4, below. Left on ours: none.
      ➕ 2026-12-18, cmd_progenv's PROGENV 4 is zerobas's ([m3_progenv4_20261218.out](../../evidence/m3_progenv4_20261218.out),
      [m3_progenv4.sh](../../probes/dos/runs/m3_progenv4.sh)): it differs alone too (BREAK), and returns R=FF at once after
      PROGENV 2 or 3. Ours sends DIRIO to `$5454` (rom-surface.md), which on the references reads a key when E = FFh;
      zerobas's `$5454` is CONOUT only, so E = FFh is written and the write's Ctrl-C check gives BREAK. Reported to
      zerobas's inbox.
      ➕ 2026-12-18, zerobas c51fbd5e6 (`$5454` with E = FFh reads a key, as the references): cmd_progenv agrees
      ([m3_zbfix3_20261218.out](../../evidence/m3_zbfix3_20261218.out)). Every script left on zerobas's side now agrees on
      its current ROM; what remains is C-BIOS's next disk-ROM tag, which CI waits for.
      zerobas's Retry repeats the transfer (Microsoft's ROMs retry with media byte 0 and fail, code 0Ch / 0Dh): a
      deliberate difference of theirs; our handler prints from the code it gets, so it shows the right text either way.
      ➕ 2026-12-18, a new one on zerobas's side, older than the batch markers that showed it
      ([m3_conin_20261218.out](../../evidence/m3_conin_20261218.out)): a Ctrl-C typed while CONIN (01h) waits comes back
      as a key -- PAUSE in a batch goes on, with no "^C" and no "Terminate batch file" -- on C-BIOS 0.34 and on
      c51fbd5e6, under Microsoft's pair as under ours; the four references break. The recorded C-BIOS answers hold it
      (cmd_batch's and cmd_open_files' Terminate / batch-end markers time out there), so CI agrees today and will differ
      once zerobas's ROM breaks: record those two again then. Reported to zerobas's inbox.
      ➕ 2026-12-18, another on zerobas's side, older than today's waits that showed it
      ([wait_audit_20261218.out](../../evidence/wait_audit_20261218.out)): FORMAT's choice question takes no
      out-of-range key -- `9` is not echoed and the next key is the choice, where the references end with "Bad
      parameter" -- on C-BIOS 0.34 and c51fbd5e6, under Microsoft's pair as under ours; cmd_format2's C-BIOS answer
      holds it (its later steps land in that format). Reported to zerobas's inbox.
      ➕ 2026-12-18, zerobas 227888223: CONIN (and 08h) break on Ctrl-C; cmd_batch and cmd_open_files agree there
      ([m3_conin_20261218.out](../../evidence/m3_conin_20261218.out)). Still theirs (D-CTLCBREAKV): the break
      warm-boots instead of going through BREAKV, so a batch is not asked about and goes on.
      ➕ 2026-12-18, cmd_copyab (new, zerobas's ask: COPY across A: / B: on one drive, two diskettes;
      [cross_copy_20261218.out](../../evidence/cross_copy_20261218.out)): on 0.34 Microsoft's pair reads the copy
      back's source from the wrong diskette (zerobas's fault, fixed in 9757c52bc); ours copies it right there, so M3
      differs on 0.34 and the script is not in CI's list. Both agree on 9757c52bc and 227888223. When C-BIOS takes the
      fix: record cmd_copyab, cmd_batch, cmd_open_files and cmd_format2 again on it, and add cmd_copyab to CI.
      ➕ 2026-12-18, Microsoft's pair on zerobas's ROM judged against the references (new
      [cb_vs_ref.py](../../tools/cb_vs_ref.py); before, a C-BIOS answer was only compared with ours on C-BIOS, so a
      fault both pairs share went unseen -- 08h's Ctrl-C was in cmd_progenv's 0.34 answer all along;
      [cb_vs_ref_20261218.out](../../evidence/cb_vs_ref_20261218.out)). On zerobas f8f3af07f ours agrees with Microsoft's
      on all 23 scripts. Microsoft's against the references, past the base disks and zerobas's open items: hidden and
      system files found by the FCB functions, BUFIN without template editing, the write-protect Abort's second
      question (`$50A9`'s write-back) missing, Ctrl-C at FORMAT's key question formatting anyway. Reported to
      zerobas's inbox. None is ours; when one is fixed, its C-BIOS answers move (record again with C-BIOS's next tag).
      ➕ 2026-12-18, zerobas e77e2f379 (FORMAT's choice takes 1..9, as the CF-3300; `$4025` itself prints "Bad
      parameter" on the references, not COMMAND.COM -- as FORMAT.md has it): cmd_format and cmd_open_wp agree;
      cmd_format2 stays out of step on zerobas's ROM (Ctrl-C at the drive question taken as a drive, C not asked again:
      zerobas's D-FMTKEYS), so it is not judged there yet ([zb_format_20261218.out](../../evidence/zb_format_20261218.out)).
      ➕ 2026-12-18, zerobas 3b1140630 (Ctrl-C through BREAKV's handler, D-OUTCTLC, D-FCBHIDDEN, D-FMAKEFREE): ours
      agrees with Microsoft's on 22 of the 23 scripts (cmd_format2 still D-FMTKEYS); Microsoft's pair there against the
      references now agrees on cmd_batch and cmd_open_files too -- two of this morning's findings gone. Left: zerobas's
      D-WPABORT2, D-FMTKEYS, D-BUFINTEMPLATE, CONST's B / H, and the base-disk differences
      ([zb_3b1140630_20261218.out](../../evidence/zb_3b1140630_20261218.out)).
      ➕ 2026-12-18, **cmd_attrs** (new: the FCB functions on hidden, system and read-only files, and the free clusters
      around FMAKE / COPY over a file -- zerobas's suggested rows; [cmd_attrs_20261218.out](../../evidence/cmd_attrs_20261218.out)):
      ours agrees on the four references and on C-BIOS 0.34, so it joins CI. Microsoft's pair on C-BIOS 0.34 shows
      zerobas's D-FCBHIDDEN and D-FMAKEFREE (the hidden file opened and renamed with drive byte 0; no cluster back after
      FMAKE over a file); on 3b1140630 it agrees with the references.
      ➕ 2026-12-18, zerobas 2803f6fb2 (D-WPABORT2: the warm start writes a changed FAT back): COPY onto a
      write-protected disk now asks the fourth time, as the references; ours agrees with Microsoft's on 23 of 24 (now
      cmd_format2 too). New on zerobas's side: DEL on the write-protected disk, answered A, asks once more at the warm
      start where the references return to A>; the next typed line lands in that question, so cmd_open_wp parts
      ([zb_2803f6fb2_20261218.out](../../evidence/zb_2803f6fb2_20261218.out)). Reported.
      ➕ 2026-12-18, zerobas da6527ab2 (D-WPDEL: FDEL writes the directory entry before it frees the chain): DEL on the
      write-protected disk returns to A> as the references; ours agrees with Microsoft's on all 24 scripts there
      ([zb_da6527ab2_20261218.out](../../evidence/zb_da6527ab2_20261218.out)). Left for 0.5: D-FMTKEYS,
      D-BUFINTEMPLATE, CONST's B / H.
      ➕ 2026-12-18, **cmd_wpdel** (new: DEL refused on a write-protected disk, then a write; zerobas's suggested test,
      [cmd_wpdel_20261218.out](../../evidence/cmd_wpdel_20261218.out)): ours agrees on the four references; on C-BIOS
      0.34 its prompt after the Abort comes a moment later than Microsoft's (one stream difference), so not in CI yet.
      Microsoft's pair on C-BIOS 0.34 and zerobas 3b1140630 writes the next file over the DEL'd one (D-WPDEL before
      its fix); on da6527ab2 it agrees with the references.
      ➕ 2026-12-18, zerobas 534c8e811 (D-WPFATONCE: COPY over a file on a write-protected disk asked twice): cmd_wpdel
      gains that row; the references ask once and keep the file; Microsoft's pair on 534c8e811 agrees, and ours with
      it ([cmd_wpdel2_20261218.out](../../evidence/cmd_wpdel2_20261218.out)). On C-BIOS 0.34 ours stops after that Abort
      with either file of ours (the disk layout; Microsoft's pair does not): cmd_wpdel waits for CI's ROM to be a
      current zerobas.
      ➕ 2026-12-19, zerobas f349b9a91 (**D-BUFINTEMPLATE**, WRBLK / RDBLK, VERIFY's FAT read-back): ours agrees with
      Microsoft's on all 25 C-BIOS scripts; cmd_edit against the references from 4 differences to 1 (^J inside a line,
      reported). cmd_edit's two new rows found our DIR taking `T2.` as `T2`: fixed, cmd_dir gains the dot rows
      ([zb_f349b9a91_20261219.out](../../evidence/zb_f349b9a91_20261219.out)). Left for 0.5: D-FMTKEYS, CONST's B / H,
      BUFIN's ^J.
      ➕ 2026-12-19, the count on C-BIOS 0.34 for the README: the 7 scripts out of CI all differ there, the 18 in CI
      agree ([cb034_out7_20261219.out](../../evidence/cb034_out7_20261219.out)).
      ➕ 2026-12-19, the docs review's measurements ([review_measure_20261219.out](../../evidence/review_measure_20261219.out)):
      three new scripts. cmd_fmtctlc and cmd_mode2 agree on C-BIOS 0.34 and join CI (20 scripts). cmd_wplower waits with
      cmd_open_wp: our Retry never comes back on 0.34 (the handler fault above); on zerobas f349b9a91 it agrees. Microsoft's
      pair on f349b9a91 does not abort at Ctrl-C at FORMAT's "?" (reported with D-FMTKEYS).
      ➕ 2026-12-19, zerobas 6786e4305 (**D-FMTKEYS**, **BUFIN's ^J**, D-WRPASTEOF, D-DIRKEEP): ours agrees with Microsoft's
      on all 28 C-BIOS scripts. Against the references: cmd_edit and cmd_fmtctlc agree, cmd_format2's Ctrl-C rows are
      gone (left: zerobas's start-key wording and "Bad parameter" rulings, and DIR on an all-zero disk: "File not found"
      against "Disk error" / "Unsupported media type", reported). CONST's B / H: zerobas reports Joost's call to leave
      them (D-F37DREGS). **New: D-DIRKEEP** -- FOPEN right after the disk is taken out returns FFh with no disk access
      where the references raise "Not ready" (cmd_progenv 2 -> 14 differences; 1731d4633, before it, still 2): reported
      ([zb_6786e4305_20261219.out](../../evidence/zb_6786e4305_20261219.out)). Joost 2026-12-19: **0.5 waits for the
      D-DIRKEEP fix**.
      ➕ 2026-12-19, D-DIRKEEP measured: five single-sided machines answer as zerobas does (D-MSWEEP), but under MSX-DOS
      the three references drop the held sector after only 23-27 interrupts -- not the ~60 of the media-check timer
      zerobas measured in Disk BASIC -- with only 1Ah / 09h / 08h between COMMAND.COM's load and FOPEN
      ([dirkeep_gap_20261219.out](../../evidence/dirkeep_gap_20261219.out)): reported. On d505cccc5 the all-zero-disk
      DIR is still "File not found" and cmd_progenv still 14 ([zb_d505cccc5_20261219.out](../../evidence/zb_d505cccc5_20261219.out)).
      Joost 2026-12-19: keep waiting.
      ➕ 2026-12-19, zerobas's second D-DIRKEEPDOS sweep (EJECTW 5 nn, the disk left in, two FOPENs nn interrupts
      apart): every MSX-DOS FOPEN reads the directory again, even 5 interrupts later; the FAT check comes first only
      on the CF-3300, from 60 interrupts on (55: not), and never on the HB up to 99
      ([dirkeep_second_20261219.out](../../evidence/dirkeep_second_20261219.out)): reported. zerobas reports
      D-DIRZERODOS fixed (C = 0Ah, the VG-8020's) and D-ZEROCMD filed -- cmd_format2 has no command-name step after
      that error (^C, then the built-in FORMAT), so it will not show it. To validate with D-DIRKEEP's fix.
      ➕ 2026-12-19, zerobas cd8668ff1 (D-DIRKEEPDOS closed, D-DIRZERODOS, D-DOSWALKS): ours agrees with Microsoft's
      pair on all 28 C-BIOS scripts. **D-DIRKEEP validated**: cmd_progenv's 14 differences are the base disk, not the
      ROM -- the CF-3300 booted from the CB base disk answers PROGENV A and EJECTW 1-4 as zerobas's ROM does (no FDC
      command; SIMPLE.BAS and KEEP.TXT sit in the held root sector or past its end there, past it on the reference
      disk). The all-zero-disk DIR now gives "Unsupported media type" (zerobas's split ruling)
      ([zb_cd8668ff1_20261219.out](../../evidence/zb_cd8668ff1_20261219.out)). FMAKE over a file with a freed slot
      before it keeps the file's own slot on all three references, ours and zerobas's
      ([fmkslot_20261219.out](../../evidence/fmkslot_20261219.out)). The fixes the release waited for are in.
      ⏸️ 2026-12-18, Joost: the next release is **0.5**, a full release (no longer a pre-release: genuinely useful
      in the emulation environment), once zerobas's pending fixes are in and validated here -- D-WPABORT2, D-FMTKEYS,
      D-BUFINTEMPLATE and CONST's B / H. No 0.2-preview.
      ➕ 2026-12-19, Joost: that release is called **1.0**, not 0.5 (the notes above say 0.5 as they were written).
      ⏸️ 2026-12-19, Joost: **1.0 waits for the new C-BIOS** (Joost's, in the next days). zerobas tags the disk ROM
      that goes into it; then CI moves from C-BIOS 0.34 to it (cbios_machine.py at the new version, Microsoft's
      answers recorded there again, all 28 scripts checked), the README's 8-of-28 limit is updated, and only then
      the 1.0 prep (wording, a fresh clean-room audit, the tag).
      ➕ 2026-12-20, **C-BIOS 0.35** (Joost's release; its cbios_disk.rom is zerobas's tag cbios-disk-rom-7,
      dc659e84c, byte for byte; FORMAT there writes the same blank base disk as 0.34:
      [cbios035_20261220.out](../../evidence/cbios035_20261220.out), [cbios035.sh](../../probes/dos/runs/cbios035.sh)).
      [pins/zerobas.pin](../../pins/zerobas.pin) and CI moved to it; Microsoft's answers recorded again there (1.03 +
      COMMAND.COM 1.11, all 28 scripts). Both ours agree on **all 28**
      ([cb035_ours_20261220.out](../../evidence/cb035_ours_20261220.out), [cb035_ours.sh](../../probes/dos/runs/cb035_ours.sh)),
      so the eight held back (cmd_copy, cmd_copyab, cmd_open_wp, cmd_progenv, cmd_reload_drive, session_errors,
      cmd_wpdel, cmd_wplower) join CI's list. Closed.
