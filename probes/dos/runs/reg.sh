#!/usr/bin/env bash
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
#
# contract D: our block registered with each checksum algorithm (regshell.asm ALG 1-5)
# Output as committed: scratchpad/regshell_CF_20261203.out / regshell_words_CF_20261203.out
# Run from the repository root:  bash probes/dos/runs/reg.sh > scratchpad/<that file>
set -u
cd "$(dirname "$0")/../../.."
D="${ZEROBAS_DOS_TMP:-/tmp/zerobas-dos}/regbuild"; mkdir -p $D; cp probes/dos/regshell.asm $D/
for alg in ${ALGS:-1 2 3 4 5}; do
  echo "ALG equ $alg" > $D/regshell_v.inc; printf "%b" "${REGINC:-}" >> $D/regshell_v.inc
  (cd $D && pasmo regshell.asm REG$alg.COM >/dev/null) || { echo "pasmo failed $alg"; continue; }
  echo "######## ALG $alg ($(wc -c < $D/REG$alg.COM) bytes)"
  python3 -u probes/dos/commandcom_probe.py CF --file REG.COM=@$D/REG$alg.COM --cmd tiny=REG ${REG_OPTS:-} 2>&1 | awk '/PHASE tiny/{p=1} /PHASE clobber/{p=0} p' | grep -E "PHASE|IN |RET|KRD|\|" | cut -c1-${REG_CUT:-200}
done
