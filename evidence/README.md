<!--
Copyright (c) 2026 Joost Yervante Damad
SPDX-License-Identifier: BSD-2-Clause
-->

# evidence/

The run outputs the rest of the repository cites as proof: probe runs on the reference machines, the judging of our
files against Microsoft's, the corpus runs. A file is here because a doc, a TODO item, a run script's header or a tool
names it; `make evidence-check` ([check_evidence.py](../tools/check_evidence.py)) fails on one that nothing names.

Each file is the output of a kept script under [probes/dos/runs/](../probes/dos/runs/) or a probe under
[probes/](../probes/), and its name ends in the date it was run (`what_YYYYMMDD.out`), apart from some of the first, of 2026-12-03. Newer files start with a
`Result:` line that says what the run found; the script that made a file names it in its header ("Output as
committed: ...").

New output does not land here first. A run is written outside the repository, and the output is copied in only when
something cites it, in the same commit as the citation.

The files keep the exact bytes that were cited, so they are never edited afterwards. Until 2026-12-18 this directory
was called `scratchpad/`, and paths inside the older files still use that name: read `scratchpad/X` as `evidence/X`.
Commit messages before that date also use the old name.

What is never here: a byte of Microsoft's MSXDOS.SYS or COMMAND.COM or of ASCII's MSXDOS2.SYS, COMMAND2.COM and tools, a disk image, or anything that names a file of
the reference disk we did not write or of the corpus (program ids only). The runs record screens, addresses and
outcomes.
