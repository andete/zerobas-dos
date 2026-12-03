#!/usr/bin/env python3
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
"""bootwatch_probe -- how far a DOS boot gets, and whether an MSXDOS.SYS of ours is entered (kept versions of two
session checks: phase0-f37d.md rule 10, phase0-surface.md's zerobas finding).

  --oracle         boot an unmodified COPY of the oracle disk (Microsoft's MSXDOS.SYS / COMMAND.COM)
  --standin PAD    boot a copy with MSXDOS.SYS replaced in place by our probes/dos/bootin.asm (PAD bytes of padding)

It logs at 3, 8, 15, 30 and 60 s of emulated time: page 0's and page 3's slots, ($0006) (published), and the text
screen; and, with --standin, every arrival of the PC at OUR file's entry addresses ($0100, and $0300 at the end of its
NOP slide) while page 0 shows RAM -- our own code's addresses, through a breakpoint that reads nothing.

    python3 -u probes/dos/bootwatch_probe.py VG --oracle
    python3 -u probes/dos/bootwatch_probe.py ZB CF --standin 1500 [--order 321] [--zb ZBDOS_91afb407d]
"""
import os
import signal
import subprocess
import sys
import time

REPO = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(REPO, "probes", "lib"))
sys.path.insert(0, HERE)
import omsx_preflight  # noqa: E402
import probe_tmp  # noqa: E402
import dos_capture as DC  # noqa: E402
import bootin_probe as B  # noqa: E402
from absbridge_probe import replace_file  # noqa: E402
from absbuf_probe import screen_text  # noqa: E402


def main():
    args = sys.argv[1:]
    pad = None
    if "--standin" in args:
        i = args.index("--standin")
        pad = int(args[i + 1])
        del args[i:i + 2]
    if "--oracle" in args:
        args.remove("--oracle")
    order = "231"
    if "--order" in args:                     # the stand-in's test order (bootin_probe.py --order)
        i = args.index("--order")
        order = args[i + 1]
        del args[i:i + 2]
    if "--zb" in args:                        # ZB: a machine of our own (probes/dos/zb_machine.py)
        i = args.index("--zb")
        B.MACHINES["ZB"] = ["-machine", args[i + 1]]
        del args[i:i + 2]
    keys = args or ["VG"]
    binary = B.assemble(pad, order)[0] if pad is not None else None
    print(f"ZB = {B.MACHINES['ZB'][1]}; stand-in order {order}")
    for key in keys:
        img = bytearray(open(B.DOS, "rb").read())          # a copy: the original is never attached
        if binary:
            replace_file(img, "MSXDOS.SYS", binary)
        dsk = probe_tmp.tmp(f"bw_{key}.dsk")
        open(dsk, "wb").write(img)
        out = probe_tmp.tmp(f"bw_{key}.txt")
        sc = probe_tmp.tmp(f"bw_{key}.tcl")
        bps = ["debug set_bp 0x0100 {[get_selected_slot 0] eq [get_selected_slot 3]} {hit 0100}",
               "debug set_bp 0x0300 {[get_selected_slot 0] eq [get_selected_slot 3]} {hit 0300}"] if binary else []
        open(sc, "w").write("\n".join([
            "set throttle off", DC.tcl_prelude(),
            f"proc say {{s}} {{ set f [open {{{out}}} a]; puts $f $s; close $f }}",
            "proc hit {w} { say \"HIT $w t=[machine_info time]\" }",
            *bps,
            "proc shot {t} { say \"T$t slots0=[get_selected_slot 0] slots3=[get_selected_slot 3] "
            "tpatop=[cap::word 6] SCREEN [cap::screen]\" }",
            "foreach t {3 8 15 30 60} { after time $t \"shot $t\" }", "after time 61 exit", ""]))
        p = subprocess.Popen(omsx_preflight.guarded(
            [B.OMSX] + B.MACHINES[key] + ["-diska", dsk, "-command", "set renderer none; set sound_driver null",
                                          "-script", sc]),
            stdout=subprocess.DEVNULL, stderr=subprocess.PIPE, start_new_session=True)
        deadline = time.time() + 180
        while p.poll() is None and time.time() < deadline:
            time.sleep(0.5)
        if p.poll() is None:
            os.killpg(os.getpgid(p.pid), signal.SIGTERM)
        print(f"\n===== {key} ({'our stand-in, ' + str(len(binary)) + ' bytes' if binary else 'oracle disk'})")
        lines = open(out).read().splitlines() if os.path.exists(out) else ["NO OUTPUT"]
        hits = [l for l in lines if l.startswith("HIT")]
        if binary:
            print(f"   arrivals at our entry: {len(hits)}")
            for h in hits[:10]:
                print(f"     {h}")
        for l in lines:
            if l.startswith("T") and " SCREEN " in l:
                head, scr = l.split(" SCREEN ", 1)
                print(f"   {head}")
                for r in screen_text(scr)[-3:]:
                    print(f"     |{r}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
