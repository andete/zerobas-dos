#!/usr/bin/env bash
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
#
# Review pass 1 / build-design section 6: does page 0 decide the CF-3300's absolute-sector hang (phase0-f37d rule 18)?
# The 2026-12-03 transplant never included page 0; bdosmap_split shows the disk ROM's RAM code calling a page-0
# address that is not a published entry. One openMSX process, addresses and outcomes only (rulings 2026-12-03).
# Output as committed: scratchpad/transplant_page0_20261214.out
set -u
cd "$(dirname "$0")/../../.."
python3 -u probes/dos/absbridge_transplant.py CF --ranges 0x0000-0x0100 > scratchpad/transplant_page0_20261214.out 2>&1
