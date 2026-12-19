<!--
Copyright (c) 2026 Joost Yervante Damad
SPDX-License-Identifier: BSD-2-Clause
-->

# Messages

Every message MSX-DOS 1.03 prints at the command line: when it appears, and which keys it then takes. The wording column is what Microsoft's files print (digits as `#`). zerobas-dos prints the same words, except the copyright line under MSXDOS.SYS's banner, which is its own ([src/wording.json](../../src/wording.json)). The tests check the situation, the moment and the keys exactly; the words are checked only as far as the comparator's accepted own wording allows, so a message of our own would still pass.

## The messages

| message | printed by | when | keys it takes | Microsoft's wording | seen in |
| --- | --- | --- | --- | --- | --- |
| BANNER_DOS | MSXDOS.SYS | MSXDOS.SYS's banner at a cold start | - | `MSX-DOS version #.##` | cmd_attrs, cmd_batch, cmd_copy, cmd_copy2 ... (CF-3300, VG-8020 + HBD-F1, NMS 8250, NMS 8255) |
| BANNER_COPYRIGHT | MSXDOS.SYS | the banner's second line | - | `Copyright #### by Microsoft` | cmd_attrs, cmd_basic, cmd_batch, cmd_copy ... (CF-3300, VG-8020 + HBD-F1, NMS 8250, NMS 8255) |
| BANNER_COMMAND | COMMAND.COM | COMMAND.COM's banner at its first start (and after a reload with $D61A = 0) | - | `COMMAND version #.##` | cmd_attrs, cmd_batch, cmd_copy, cmd_copy2 ... (CF-3300, VG-8020 + HBD-F1, NMS 8250, NMS 8255) |
| DATE_CURRENT | COMMAND.COM | DATE, and the cold-start date prompt: weekday and date in the machine's format ($F30E) and width | - | `Current date is Fri  #-##-####`<br>`Current date is Fri ##-##-##`<br>`Current date is Fri ##-##-####`<br>`Current date is Sat  #-##-####` ... | cmd_attrs, cmd_batch, cmd_copy, cmd_copy2 ... (CF-3300, VG-8020 + HBD-F1, NMS 8250, NMS 8255) |
| DATE_ENTER | COMMAND.COM | DATE's input prompt | a date, or Enter to keep it | `Enter new date:` | cmd_attrs, cmd_batch, cmd_copy, cmd_copy2 ... (CF-3300, VG-8020 + HBD-F1, NMS 8250, NMS 8255) |
| DATE_INVALID | COMMAND.COM | a date refused: DATE_ENTER follows | - | `Invalid date` | cmd_misc, cmd_open_date (CF-3300, VG-8020 + HBD-F1, NMS 8250, NMS 8255) |
| TIME_CURRENT | COMMAND.COM | TIME | - | `Current time is  #:##:##.##a`<br>`Current time is  #:##:##.##p`<br>`Current time is ##:##:##.##a` | cmd_misc, cmd_open_misc (CF-3300, VG-8020 + HBD-F1, NMS 8250, NMS 8255) |
| TIME_ENTER | COMMAND.COM | TIME's input prompt | a time, or Enter to keep it | `Enter new time:` | cmd_misc, cmd_open_misc (CF-3300, VG-8020 + HBD-F1, NMS 8250, NMS 8255) |
| TIME_INVALID | COMMAND.COM | a time refused: TIME_ENTER follows | - | `Invalid time` | cmd_misc, cmd_open_misc (CF-3300, VG-8020 + HBD-F1, NMS 8250, NMS 8255) |
| BAD_COMMAND | COMMAND.COM | neither an internal command nor a .COM / .BAT | - | `Bad command or file name` | cmd_edit, cmd_misc, session_ctrl (CF-3300, VG-8020 + HBD-F1, NMS 8250, NMS 8255) |
| FILE_NOT_FOUND | COMMAND.COM | no file matches (DIR, TYPE, COPY, DEL; after BASIC NAME, BASIC prints its own) | - | `File not found` | cmd_attrs, cmd_basic, cmd_copy, cmd_copy2 ... (CF-3300, VG-8020 + HBD-F1, NMS 8250, NMS 8255) |
| FILES_COPIED | COMMAND.COM | COPY's count | - | `# file copied`<br>`# files copied` | cmd_attrs, cmd_copy, cmd_copy2, cmd_copyab ... (CF-3300, VG-8020 + HBD-F1, NMS 8250, NMS 8255) |
| COPY_ONTO_ITSELF | COMMAND.COM | COPY of a file onto itself (COMMAND.COM 1.11; 1.08 copies it: D-CMD111). The CF-3300 wraps "self" to the next row | - | `File cannot be copied onto it`<br>`File cannot be copied onto itself` | cmd_copy, cmd_copy2 (CF-3300, VG-8020 + HBD-F1, NMS 8250, NMS 8255) |
| DIR_COUNT | COMMAND.COM | DIR's count (and the free bytes on the same line from width 34) | - | `# file`<br>`# file   ###### bytes free`<br>`# files`<br>`# files   ###### bytes free` ... | cmd_attrs, cmd_basic, cmd_copy, cmd_copy2 ... (CF-3300, VG-8020 + HBD-F1, NMS 8250, NMS 8255) |
| DIR_FREE | COMMAND.COM | DIR's free bytes on their own line (width 33 or less) | - | `###### bytes free` | cmd_attrs, cmd_basic, cmd_copy, cmd_copy2 ... (CF-3300, VG-8020 + HBD-F1, NMS 8250, NMS 8255) |
| RENAME_ERROR | COMMAND.COM | REN: the new name exists or the file is missing | - | `Rename error` | cmd_delren, cmd_drive (CF-3300, VG-8020 + HBD-F1, NMS 8250, NMS 8255) |
| INVALID_DRIVE | COMMAND.COM | a drive that is not there (below SELDSK FFh's count): X: alone, X:PROG, DIR, TYPE, DEL, REN's first name, COPY's any name (then COPY's count on the same row; the first COPY after COMMAND.COM loads also "Write error", from leftover memory: COPY.md) | - | `Invalid drive specification` | cmd_drive (CF-3300, VG-8020 + HBD-F1, NMS 8250, NMS 8255) |
| INVALID_PARAMETER | COMMAND.COM | MODE outside 1-40 or no number; VERIFY with no or another word than ON / OFF | - | `Invalid parameter` | cmd_misc (CF-3300, VG-8020 + HBD-F1, NMS 8250, NMS 8255) |
| BAD_PARAMETER | the disk ROM (FORMAT, $4025) | FORMAT: a choice not in the ROM's list | - | `Bad parameter` | cmd_format2 (CF-3300, VG-8020 + HBD-F1, NMS 8250, NMS 8255) |
| DEL_ALL | COMMAND.COM | DEL *.* | Y deletes, N keeps, other keys ask again | `Are you sure (Y/N)?`<br>`Are you sure (Y/N)? N`<br>`Are you sure (Y/N)? Y`<br>`Are you sure (Y/N)? n` ... | cmd_copy2, cmd_delren, cmd_open_files (CF-3300, VG-8020 + HBD-F1, NMS 8250, NMS 8255) |
| PAUSE | COMMAND.COM | PAUSE, DIR /P's full screen (FORMAT's own, after its choice, is the disk ROM's) | any key; Ctrl-C in a batch: BATCH_TERMINATE | `Strike a key when ready`<br>`Strike a key when ready ^C` | cmd_batch, cmd_dir, cmd_format, cmd_format2 ... (CF-3300, VG-8020 + HBD-F1, NMS 8250, NMS 8255) |
| BATCH_TERMINATE | MSXDOS.SYS (its Ctrl-C handler) | Ctrl-C inside a batch file | Y or y ends, N or n goes on, other keys ask again | `Terminate batch file (Y/N)?`<br>`Terminate batch file (Y/N)? N`<br>`Terminate batch file (Y/N)? Y`<br>`Terminate batch file (Y/N)? x` | cmd_batch, cmd_open_files (CF-3300, VG-8020 + HBD-F1, NMS 8250, NMS 8255) |
| BREAK | COMMAND.COM / the BDOS | Ctrl-C (or CTRL+STOP) taken: the command ends | - | `.^C`<br>`A>FORMAT try, Ignore? ^C`<br>`A>^C`<br>`Abort, Retry, Ignore? ^C` ... | cmd_dir, cmd_format2, cmd_more, cmd_progenv ... (CF-3300, VG-8020 + HBD-F1, NMS 8250, NMS 8255) |
| FORMAT_DRIVE | the disk ROM (FORMAT, $4025) | FORMAT's first question | A or B; other letters ask again; Ctrl-C: FORMAT_ABORTED | `Drive name? (A,B)`<br>`Drive name? (A,B) A`<br>`Drive name? (A,B) B`<br>`Drive name? (A,B) C` | cmd_fmtctlc, cmd_format, cmd_format2, cmd_open_wp ... (CF-3300, VG-8020 + HBD-F1, NMS 8250, NMS 8255) |
| FORMAT_DONE | the disk ROM (FORMAT, $4025) | FORMAT finished | - | `Format complete` | cmd_format, cmd_format2, cmd_twodrive (CF-3300, VG-8020 + HBD-F1, NMS 8250, NMS 8255) |
| FORMAT_ABORTED | the disk ROM (FORMAT, $4025) | Ctrl-C at one of FORMAT's questions | - | `Aborted` | cmd_fmtctlc, cmd_format2, cmd_open_wp (CF-3300, VG-8020 + HBD-F1, NMS 8250, NMS 8255) |
| FORMAT_CHOICE_ITEM | the disk ROM | the disk ROM's own list of formats (its CHOICE): per ROM | - | `# - # side`<br>`# - # side, double track`<br>`# - # sides`<br>`# - # sides,double track` ... | cmd_fmtctlc, cmd_format, cmd_format2, cmd_open_wp ... (CF-3300, VG-8020 + HBD-F1, NMS 8250, NMS 8255) |
| FORMAT_CHOICE_PROMPT | the disk ROM | the list's prompt | a digit; Ctrl-C: FORMAT_ABORTED | `?`<br>`? #` | cmd_fmtctlc, cmd_format, cmd_format2, cmd_open_wp ... (CF-3300, VG-8020 + HBD-F1, NMS 8250, NMS 8255) |
| DISK_ERROR | the disk ROM / MSXDOS.SYS | a disk error; DISK_ERROR_ASK follows, except "Unsupported media type" on the Philips machines (back to the prompt) | - | `Disk error reading drive A`<br>`Not ready error reading drive`<br>`Not ready error reading drive A`<br>`Not ready error reading drive B` ... | cmd_format2, cmd_open_wp, cmd_progenv, cmd_twodrive ... (CF-3300, VG-8020 + HBD-F1, NMS 8250, NMS 8255) |
| DISK_ERROR_ASK | the disk ROM / MSXDOS.SYS | after DISK_ERROR | A ends the command or program, R retries, I goes on (a program's call returns A = FFh); other keys ask again | `Abort, Retry, Ignore?`<br>`Abort, Retry, Ignore? A`<br>`Abort, Retry, Ignore? D`<br>`Abort, Retry, Ignore? I` ... | cmd_format2, cmd_open_wp, cmd_progenv, cmd_twodrive ... (CF-3300, VG-8020 + HBD-F1, NMS 8250, NMS 8255) |
| SWAP_DISK | the disk ROM | a one-drive machine changing between logical drives A and B; SWAP_KEY follows | - | `Insert diskette for drive A:`<br>`Insert diskette for drive B:` | cmd_copyab, cmd_dir, cmd_reload_drive (CF-3300, VG-8020 + HBD-F1, NMS 8250) |
| SWAP_KEY | the disk ROM | after SWAP_DISK | any key | `and strike a key when ready` | cmd_copyab, cmd_dir, cmd_reload_drive (CF-3300, VG-8020 + HBD-F1, NMS 8250) |
| RELOAD_DISK | MSXDOS.SYS | COMMAND.COM must be reloaded and is not on the default drive; RELOAD_KEY follows | - | `Insert DOS disk in default drive` | cmd_reload_drive, cmd_twodrive, session_reload (CF-3300, VG-8020 + HBD-F1, NMS 8250, NMS 8255) |
| RELOAD_KEY | MSXDOS.SYS / COMMAND.COM | after RELOAD_DISK or BATCH_DISK | any key: try again | `and strike any key when ready` | cmd_reload_drive, cmd_twodrive, session_reload (CF-3300, VG-8020 + HBD-F1, NMS 8250, NMS 8255) |
| BATCH_DISK | COMMAND.COM | a batch file is running ($D619) and its disk is gone; RELOAD_KEY's wording follows | - | - | the cell probe: $D619 = FFh written, then a command ([shell.md](../interface/shell.md)) |

## Not messages

Rows the checker accepts as not messages: the prompt with what was typed after it, DIR's rows, our own files' contents, our own programs' output, BASIC's screen (after the BASIC command), and typed text that stands alone (template-editing echoes, MODE 1's one-column text). See NON_MESSAGES in [messages.py](../../probes/lib/messages.py).

## Open

- Messages no recorded session reaches yet (a full disk, a FAT error, a missing batch disk at the prompt beyond BATCH_DISK) `[A]`.

## Related

[README.md](README.md), [command-line.md](command-line.md), [program-environment.md](../interface/program-environment.md).

Generated by [message_catalogue.py](../../tools/message_catalogue.py) from the classes in [messages.py](../../probes/lib/messages.py) and every recorded answer of Microsoft's MSXDOS.SYS 1.03 / COMMAND.COM 1.08 in [tests/recorded/](../../tests/recorded/) (the CF-3300, the VG-8020 + HBD-F1, the NMS 8250 and the NMS 8255); `make check` fails when a recorded screen shows a row that is neither a message here nor a named non-message.
