#!/usr/bin/env python3
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
"""capture_live -- probes/lib/capture.tcl inside a real openMSX (D-P0MASK).

tools/test_capture.py proves the masking against stubs; this run proves the stubs' assumptions hold in openMSX:
`get_selected_slot`'s form, the debugger's block read of memory, and the slot rule. The machine is C-BIOS_MSX1_EU (open, no
Microsoft code anywhere), so the run itself cannot leak a reference byte.

At 4 s of emulated time it plants a marker at $C000 (masked RAM) and a known pattern at $D000-$D00F (declared the
probe's own), then captures all 64 KB and the text screen. Checks:
  - pages 0 and 1 hold C-BIOS's ROM there: one N segment each, no data, no hash;
  - the marker is in no D segment; $C000's block has a hash;
  - $D000-$D00F come back exactly; the work area $F3AE-$FD99 comes back; the code ranges are M;
  - the screen is 32 or 40 columns by 24 rows of name-table bytes.

    python3 -u probes/dos/capture_live.py      # exit 0 all as predicted, 1 a miss, 2 no reading
"""
import os
import shutil
import signal
import subprocess
import sys
import time

REPO = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path.insert(0, os.path.join(REPO, "probes", "lib"))
import omsx_preflight  # noqa: E402
import probe_tmp  # noqa: E402
import dos_capture as DC  # noqa: E402

OMSX = os.environ.get("OPENMSX") or shutil.which("openmsx") or "/opt/homebrew/bin/openmsx"
MACHINE = os.environ.get("CAPTURE_LIVE_MACHINE", "C-BIOS_MSX1_EU")
MARK = "d1e2c3b4a5968778"
OWN = bytes(range(0x30, 0x40))


def main():
    out = probe_tmp.tmp("capture_live.txt")
    if os.path.exists(out):
        os.unlink(out)
    tcl = probe_tmp.tmp("capture_live.tcl")
    open(tcl, "w").write("\n".join([
        "set throttle off",
        DC.tcl_prelude(own=[(0xD000, 0xD010, "capture_live: the probe's planted pattern")]),
        "proc go {} {",
        f"  debug write_block memory 0xC000 [binary format H* {MARK}]",
        f"  debug write_block memory 0xD000 [binary format H* {OWN.hex()}]",
        f"  set f [open {{{out}}} w]",
        "  puts $f \"SLOTS [get_selected_slot 0] | [get_selected_slot 1] | [get_selected_slot 2] | "
        "[get_selected_slot 3]\"",
        "  puts $f \"READ [cap::read 0 65536]\"",
        "  puts $f \"SCREEN [cap::screen]\"",
        "  close $f; exit }",
        "after time 4 go", ""]))
    proc = subprocess.Popen(omsx_preflight.guarded(
        [OMSX, "-machine", MACHINE, "-command", "set renderer none; set sound_driver null", "-script", tcl]),
        stdout=subprocess.DEVNULL, stderr=subprocess.PIPE, start_new_session=True)
    deadline = time.time() + 90
    while proc.poll() is None and time.time() < deadline:
        time.sleep(0.2)
    if proc.poll() is None:
        os.killpg(os.getpgid(proc.pid), signal.SIGTERM)
    if not os.path.exists(out):
        print(f"NO READING: {proc.stderr.read().decode(errors='replace')[-800:]}")
        return 2
    lines = {l.split(" ", 1)[0]: l.split(" ", 1)[1] for l in open(out).read().splitlines()}
    print("slots", lines["SLOTS"])
    segs = DC.segments(lines["READ"])
    for s in segs:
        extra = (f"{len(s['data'])} bytes" if s["kind"] == "D" else
                 f"blocks {sum(h is not None for h in s['blocks'].values())}/{len(s['blocks'])} hashed"
                 if s["kind"] == "M" else "")
        print(f"  {s['kind']} ${s['addr']:04X}-${s['addr'] + (len(s['data']) if s['kind'] == 'D' else s['len']) - 1:04X}"
              f"  {extra}")
    data = {s["addr"]: s["data"] for s in segs if s["kind"] == "D"}
    w, hx = DC._tcl_split(lines["SCREEN"])
    checks = [
        ("pages 0-1 are ROM: N, nothing read", segs[0]["kind"] == "N" and segs[0]["addr"] == 0
         and segs[0]["len"] >= 0x4000),
        ("the marker is in no D segment", bytes.fromhex(MARK) not in b"".join(data.values())),
        ("$C000's block is hashed", any(s["kind"] == "M" and s["blocks"].get(0xC0) for s in segs)),
        ("own $D000-$D00F exact", data.get(0xD000) == OWN),
        ("work area $F3AE-$FD99 read", len(data.get(0xF3AE, b"")) == 0xFD9A - 0xF3AE),
        ("code ranges masked: no D byte inside them",
         not any(a < e and s < a + len(d) for a, d in data.items() for s, e, *_ in DC.CODE)),
        ("screen is a name table", int(w) in (32, 40) and len(hx) == int(w) * 24 * 2),
    ]
    for name, ok in checks:
        print(f"{'PASS' if ok else 'MISS'}  {name}")
    bad = sum(not ok for _, ok in checks)
    print(f"\n{'ALL AS PREDICTED' if not bad else f'{bad} MISS(ES)'}")
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
