# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
#
# zerobas-dos. Nothing is built yet (specification phase); `make check` runs the static checks.

PYTHON ?= python3
PASMO ?= pasmo

.PHONY: all check temp-root-check todo-check

all: check

check: temp-root-check todo-check

temp-root-check:
	$(PYTHON) -u tools/check_temp_root.py

todo-check:
	$(PYTHON) -u tools/todo_items.py --check
