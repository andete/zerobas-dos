# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
#
# zerobas-dos. `make dos` assembles build/MSXDOS.SYS and build/COMMAND.COM (docs/build-design.md section 2);
# `make check` runs the static checks.

PYTHON ?= python3
PASMO ?= pasmo

.DELETE_ON_ERROR:

.PHONY: all dos dos2 release check audit-citations evidence-check machines-check temp-root-check todo-check doc-links msg-catalogue comparator-test session2-test capture-check capture-test capture-live transplant-selftest

all: check dos dos2

# our two files, from src/msxdos/*.asm and src/command/*.asm (the first file of each includes the rest)
dos: build/MSXDOS.SYS build/COMMAND.COM

# the resident part is assembled for $D606 on its own; msxdos.asm includes its symbols and its bytes
build/restext.bin: src/msxdos/restext.asm src/inc/*.inc
	@mkdir -p build
	cd src/msxdos && $(PASMO) restext.asm ../../$@ ../../build/restext.sym > ../../build/restext.log 2>&1 || { cat ../../build/restext.log; exit 1; }

build/restext.lbl: build/restext.bin
	grep -E '^(rt|t)_' build/restext.sym > $@

build/resident.bin: src/msxdos/resident.asm src/inc/*.inc build/restext.lbl
	@mkdir -p build
	cd src/msxdos && $(PASMO) resident.asm ../../$@ ../../build/resident.sym > ../../build/resident.log 2>&1 || { cat ../../build/resident.log; exit 1; }
	@$(PYTHON) -c "import re,sys; s={l.split()[0]:int(l.split()[2].rstrip('H'),16) for l in open('build/resident.sym') if ' EQU ' in l.replace(chr(9),' ')}; \
	  e=s['r_fend']; v=s['r_vend']; t=s['rt_end']; sys.exit('resident part ends at %04X (CODEEND %04X), variables at %04X (RTBASE %04X), texts at %04X (LDFCB %04X)' % (e, s['CODEEND'], v, s['RTBASE'], t, s['LDFCB'])) if e > s['CODEEND'] or v > s['RTBASE'] or t > s['LDFCB'] else print('resident part: %04X-%04X; variables to %04X, texts to %04X' % (s['r_base'], e, v, t))"

# each file again one and two pages lower, the bytes that differ its relocation table (tools/reloc.py, D-M4RELOC)
build/MSXDOS.SYS: src/msxdos/msxdos.asm src/inc/reloc.inc tools/reloc.py build/resident.bin build/restext.bin
	@printf '\0\0' > build/msxdos.rel
	cd src/msxdos && $(PASMO) msxdos.asm ../../$@ ../../build/msxdos.sym > ../../build/msxdos.log 2>&1 || { cat ../../build/msxdos.log; exit 1; }
	$(PYTHON) -u tools/reloc.py msxdos

# the shell is assembled for CBASE on its own (its code is the area MSXDOS.SYS checks); command.asm, the loader at
# $0100, includes its symbols and its bytes. Two stack checks (m2_stack_20261216.out): 160 bytes below STKTOP free of
# variables -- FORMAT, whose ROM dialogue runs on our stack, takes 154 on the NMS 8250, every other command at most
# 114 (MODE through the BIOS) -- and the line buffer, the one variable that must outlive anything (the next BUFIN's
# template), 192 bytes clear
build/shell.bin: src/command/*.asm src/inc/*.inc
	@mkdir -p build
	cd src/command && $(PASMO) shell.asm ../../$@ ../../build/shell.sym > ../../build/shell.log 2>&1 || { cat ../../build/shell.log; exit 1; }
	@$(PYTHON) -c "import sys; s={l.split()[0]:int(l.split()[2].rstrip('H'),16) for l in open('build/shell.sym') if ' EQU ' in l.replace(chr(9),' ')}; \
	  e=s['c_end']; v=s['VARBASE']; sys.exit('shell code ends at %04X, past VARBASE %04X' % (e, v)) if e > v else None; \
	  sys.exit('shell variables end at %04X, within 160 bytes of the stack top %04X' % (s['varend'], s['STKTOP'])) if s['varend'] > s['STKTOP'] - 160 else None; \
	  sys.exit('the line buffer ends at %04X, within 192 bytes of the stack top %04X' % (s['cmdfcb'], s['STKTOP'])) if s['cmdfcb'] > s['STKTOP'] - 192 else print('shell: %04X-%04X (%d bytes checked, %d spare below VARBASE); variables %04X-%04X' % (s['CBASE'], e - 1, e - s['CBASE'], v - e, v, s['varend'] - 1))"

build/COMMAND.COM: src/command/command.asm src/inc/reloc.inc tools/reloc.py build/shell.bin
	@printf '\0\0' > build/command.rel
	cd src/command && $(PASMO) command.asm ../../$@ ../../build/command.sym > ../../build/command.log 2>&1 || { cat ../../build/command.log; exit 1; }
	$(PYTHON) -u tools/reloc.py command

# MSX-DOS 2 (docs/dos2-plan.md): the resident part is assembled for $DB00 on its own, as DOS 1's
TOOLS2 = XCOPY XDIR CHKDSK DISKCOPY FIXDISK UNDEL
dos2: build/MSXDOS2.SYS build/COMMAND2.COM $(TOOLS2:%=build/%.COM)

build/resident2.bin: src/msxdos2/resident.asm src/inc/msxdos2.inc Makefile
	@mkdir -p build
	cd src/msxdos2 && $(PASMO) resident.asm ../../$@ ../../build/resident2.sym > ../../build/resident2.log 2>&1 || { cat ../../build/resident2.log; exit 1; }
	@$(PYTHON) -c "import os; s={l.split()[0]:int(l.split()[2].rstrip('H'),16) for l in open('build/resident2.sym') if ' EQU ' in l.replace(chr(9),' ')}; \
	  os.truncate('$@', s['r_fend']-s['RBASE'])"  # the variables behind it: the start clears them

build/MSXDOS2.SYS: src/msxdos2/msxdos2.asm build/resident2.bin src/inc/msxdos2.inc
	cd src/msxdos2 && $(PASMO) msxdos2.asm ../../$@ ../../build/msxdos2.sym > ../../build/msxdos2.log 2>&1 || { cat ../../build/msxdos2.log; exit 1; }
	@$(PYTHON) -c "import os; s={l.split()[0]:int(l.split()[2].rstrip('H'),16) for l in open('build/resident2.sym') if ' EQU ' in l.replace(chr(9),' ')}; \
	  print('MSXDOS2.SYS: %d bytes; resident %04X-%04X, variables and stacks to %04X' % (os.path.getsize('build/MSXDOS2.SYS'), s['RBASE'], s['r_fend'], s['r_vend']))"

# COMMAND2.COM (docs/command2-build.md): the resident part for $D600 and for $D500, what differs its relocation table;
# the file, with both in it, without the variables behind it
build/c2res.bin: src/command2/resident.asm src/inc/command2.inc tools/reltab.py
	@mkdir -p build
	@printf 'RORG equ 0D600h\n include "resident.asm"\n' > build/c2res_d6.asm
	@printf 'RORG equ 0D500h\n include "resident.asm"\n' > build/c2res_d5.asm
	cd src/command2 && for p in d6 d5; do $(PASMO) -I . -I ../inc ../../build/c2res_$$p.asm ../../build/c2res_$$p.bin ../../build/c2res_$$p.sym > ../../build/c2res.log 2>&1 || { cat ../../build/c2res.log; exit 1; }; done
	@$(PYTHON) tools/reltab.py build/c2res_d6.bin build/c2res_d5.bin build/c2res.rel
	@cp build/c2res_d6.bin $@

build/COMMAND2.COM: src/command2/*.asm src/inc/command2.inc build/c2res.bin
	cd src/command2 && $(PASMO) shell.asm ../../$@ ../../build/command2.sym > ../../build/command2.log 2>&1 || { cat ../../build/command2.log; exit 1; }
	@$(PYTHON) -c "import os; s={l.split()[0]:int(l.split()[2].rstrip('H'),16) for l in open('build/command2.sym') if ' EQU ' in l.replace(chr(9),' ')}; \
	  os.truncate('$@', s['tr_top']-s['TR']); assert s['VARSEND']<=s['CREC'] and s['CBUF']+s['STKGAP']+s['TRLEN']<0x7E00; print('COMMAND2.COM: %d bytes; variables %04X-%04X' % (os.path.getsize('$@'), s['VARS'], s['VARSEND']))"

# the MSX-DOS 2 tools (docs/tools2-build.md): one program each
$(TOOLS2:%=build/%.COM): build/%.COM: src/tools2/*.asm src/inc/tools2.inc
	cd src/tools2 && f=$$(echo $* | tr A-Z a-z) && $(PASMO) $$f.asm ../../$@ ../../build/$$f.sym > ../../build/$$f.log 2>&1 || { cat ../../build/$$f.log; exit 1; }
	@echo "$*.COM: $$(wc -c < $@ | tr -d ' ') bytes"

release: dos
	$(PYTHON) -u tools/make_release.py

check: temp-root-check todo-check doc-links msg-catalogue comparator-test session2-test capture-check capture-test audit-citations evidence-check machines-check

audit-citations:
	$(PYTHON) -u tools/audit_citations.py

evidence-check:
	$(PYTHON) -u tools/check_evidence.py

temp-root-check:
	$(PYTHON) -u tools/check_temp_root.py

todo-check:
	$(PYTHON) -u tools/todo_items.py --check

# docs/machines.md is generated from the machine sweep's evidence, with every difference sorted (D-MSWEEP)
machines-check:
	$(PYTHON) -u tools/machines_page.py --check

# every row of every recorded reference screen is a catalogued message class or a named non-message (C12), with a
# control row that must be caught
msg-catalogue:
	$(PYTHON) -u tools/message_catalogue.py

# the comparator (tools/compare_recorded.py) on mutations of a recorded answer: presentation must agree, information
# and effects must differ
comparator-test:
	$(PYTHON) -u tools/test_comparator.py

# the MSX-DOS 2 session recorder (probes/dos/session2_probe.py), offline: its clean-room guard, its comparison, and
# every recording belongs to its script
session2-test:
	$(PYTHON) -u tools/test_session2.py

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
