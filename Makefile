# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
#
# zerobas-dos. `make dos` assembles build/MSXDOS.SYS and build/COMMAND.COM (docs/build-design.md section 2);
# `make check` runs the static checks.

PYTHON ?= python3
PASMO ?= pasmo

.PHONY: all dos check temp-root-check todo-check doc-links msg-catalogue comparator-test capture-check capture-test capture-live transplant-selftest

all: check dos

# our two files, from src/msxdos/*.asm and src/command/*.asm (the first file of each includes the rest)
dos: build/MSXDOS.SYS build/COMMAND.COM

build/MSXDOS.SYS: src/msxdos/*.asm src/inc/*.inc
	@mkdir -p build
	cd src/msxdos && $(PASMO) msxdos.asm ../../$@ ../../build/msxdos.sym

build/COMMAND.COM: src/command/*.asm src/inc/*.inc
	@mkdir -p build
	cd src/command && $(PASMO) command.asm ../../$@ ../../build/command.sym

check: temp-root-check todo-check doc-links msg-catalogue comparator-test capture-check capture-test

temp-root-check:
	$(PYTHON) -u tools/check_temp_root.py

todo-check:
	$(PYTHON) -u tools/todo_items.py --check

# every row of every recorded reference screen is a catalogued message class or a named non-message (C12), with a
# control row that must be caught
msg-catalogue:
	$(PYTHON) -u tools/message_catalogue.py

# the comparator (tools/compare_recorded.py) on mutations of a recorded answer: presentation must agree, information
# and effects must differ
comparator-test:
	$(PYTHON) -u tools/test_comparator.py

# every relative link in the docs points at a file that exists
doc-links:
	$(PYTHON) -u tools/check_doc_links.py

# D-P0MASK: every memory read goes through probes/lib/capture.tcl ...
capture-check:
	$(PYTHON) -u tools/check_captures.py

# ... and its masking holds, each check with a control that must fail (tclsh, no emulator)
capture-test:
	$(PYTHON) -u tools/test_capture.py

# the same library inside a real openMSX (C-BIOS_MSX1_EU: no Microsoft code), one emulator run
capture-live:
	$(PYTHON) -u probes/dos/capture_live.py

# the two-machine transplant method on C-BIOS (seconds, no Microsoft code): it must find exactly the planted cell
transplant-selftest:
	TP_WALL=90 $(PYTHON) -u probes/dos/absbridge_transplant.py --selftest | tee /dev/stderr | grep -q "^MIN 1: \$$D123"
