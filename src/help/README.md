<!--
Copyright (c) 2026 Joost Yervante Damad
SPDX-License-Identifier: BSD-2-Clause
-->

# The help files of MSX-DOS 2

What `HELP COPY` shows is the file COPY.HLP. These texts are our own, made from the user part of the [command pages](../../docs/command2/README.md), and have
the same licence as the rest of the project (BSD-2-Clause). ASCII's help files were not read for them.

- One file for each command, each separate program and a few subjects (BATCH, ENV, ERRORS, FILES, IO, KEYS). A command with two names has one file here;
  the release gets a copy under each name.
- At most 38 characters on a line, for a 40-column screen. Plain ASCII; the release gives the lines their CR LF.
- At most 21 lines: then it fits on one screen, and HELP does not wait for a key.
- The first line is `NAME - what it is for`.

[help_files.py](../../tools/help_files.py) checks this in `make check`, and that no command is without its file.
