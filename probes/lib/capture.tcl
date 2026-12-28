# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
#
# capture.tcl -- the ONLY road from a running machine's memory to a probe's output (D-P0MASK).
#
# Under MSX-DOS the reference's code lives in RAM: MSXDOS.SYS above the TPA, COMMAND.COM inside it, the disk ROM's
# resident routines in its work area, and the BIOS's own routines and hooks in the system area. A RAM capture would
# copy that code into our files. So every byte is MASKED unless it is on a readable list: a cell a published
# interface document names as data (probes/lib/dos_capture.py, READABLE, each with its source), or a range the probe
# declares as its own (its program, its buffers). A masked byte never leaves this interpreter: it is reported only as
# part of a salted block hash, which says "changed / unchanged" and nothing else.
#
# Rules this file enforces, not the probe's discipline:
#   1. CODE ranges (BIOS routines in RAM, hooks, pointers into ROM) are masked even when a probe declares them its own.
#   2. A byte in pages 0-2 is read only while that page shows the same slot as page 3 (RAM). Otherwise it is NOT RAM:
#      a ROM is mapped there, and its bytes are neither returned nor hashed.
#   3. A masked byte is hashed only as part of its whole 256-byte block (all masked RAM bytes of the block, whatever
#      the request covered), so no choice of window can single a byte out; a block with fewer than MINHASH masked
#      bytes gets no hash at all.
#   2b. With a memory mapper (MSX-DOS 2: cap::tpa set, tcl_prelude's `mapper`), RAM in pages 0-2 counts only while the
#      program's own segment is selected there: the kernel runs from a RAM segment in page 0, over the same addresses
#      as the published page-0 cells. Any other segment is "not RAM": neither returned nor hashed.
#   4. VRAM: only the current text screen's name table (cap::screen). The pattern tables hold the reference's font.
#
# Output of cap::read: one Tcl list per segment
#   {D <addr> <hex>}                 readable bytes
#   {M <addr> <len> <blk:hash ...>}  masked RAM; one hash per touched block ("-" when the block has too few)
#   {N <addr> <len>}                 not RAM (a ROM is mapped in that page)

namespace eval cap {
    variable pair_code 0
    variable salt ""
    variable readable {}   ;# {start end name}, end exclusive -- set by the Python side from READABLE
    variable code {}       ;# {start end name} -- masked always
    variable own {}        ;# {start end reason} -- the probe's own ranges
    variable MINHASH 16
    variable tpa {}        ;# {p0 p1 p2}: the segment numbers of the program's own 64K in pages 0-2; {} = no mapper rule
    variable segmask 255   ;# the register bits that count: the mapper's number of segments - 1
}

proc cap::_in {a ranges} {
    foreach r $ranges {
        if {$a >= [lindex $r 0] && $a < [lindex $r 1]} { return 1 }
    }
    return 0
}

# which of pages 0-3 show RAM; taken once per cap::read (the probe is paused while a Tcl callback runs)
proc cap::_slots {} {
    variable ramp {}
    variable tpa
    variable segmask
    for {set p 0} {$p < 4} {incr p} {
        set ok [expr {$p == 3 || [get_selected_slot $p] eq [get_selected_slot 3]}]
        if {$ok && $p < 3 && [llength $tpa]} {     ;# the mapper's page register, I/O port FCh + page
            set ok [expr {([debug read ioports [expr {0xFC + $p}]] & $segmask) == ([lindex $tpa $p] & $segmask)}]
        }
        lappend ramp $ok
    }
}

proc cap::_ram {page} {
    variable ramp
    return [lindex $ramp $page]
}

# 0 readable, 1 masked RAM, 2 not RAM
proc cap::class {a} {
    variable readable; variable code; variable own
    if {![cap::_ram [expr {$a >> 14}]]} { return 2 }
    if {[cap::_in $a $code]} { return 1 }
    if {[cap::_in $a $own] || [cap::_in $a $readable]} { return 0 }
    return 1
}

proc cap::_fnv {bytes} {
    variable salt
    set h 0xcbf29ce484222325
    foreach c [concat [split $salt ""] $bytes] {
        if {[string is integer -strict $c]} { set v $c } else { scan $c %c v }
        set h [expr {(($h ^ $v) * 0x100000001b3) & 0xFFFFFFFFFFFFFFFF}]
    }
    return [format %016llx $h]
}

proc cap::_blockhash {blk} {
    variable MINHASH
    set masked {}
    set base [expr {$blk << 8}]
    for {set a $base} {$a < $base + 256} {incr a} {
        if {[cap::class $a] == 1} { lappend masked $a [debug read memory $a] }
    }
    if {[llength $masked] / 2 < $MINHASH} { return - }
    return [cap::_fnv $masked]
}

proc cap::read {addr len} {
    cap::_slots
    set addr [expr {$addr}]
    set len [expr {$len}]
    set out {}
    set a $addr
    set end [expr {$addr + $len}]
    while {$a < $end} {
        set k [cap::class $a]
        set s $a
        while {$a < $end && [cap::class $a] == $k} { incr a }
        if {$k == 0} {
            binary scan [debug read_block memory $s [expr {$a - $s}]] H* hx
            lappend out [list D $s $hx]
        } elseif {$k == 1} {
            set hs {}
            for {set b [expr {$s >> 8}]} {$b <= (($a - 1) >> 8)} {incr b} {
                lappend hs [format %02x:%s $b [cap::_blockhash $b]]
            }
            lappend out [list M $s [expr {$a - $s}] $hs]
        } else {
            lappend out [list N $s [expr {$a - $s}]]
        }
    }
    return $out
}

# a 16-bit little-endian cell, or "" when either byte is not readable
proc cap::word {addr} {
    set segs [cap::read $addr 2]
    if {[llength $segs] != 1 || [lindex $segs 0 0] ne "D"} { return "" }
    scan [lindex $segs 0 2] %2x%2x lo hi
    return [expr {$lo + 256 * $hi}]
}

proc cap::byte {addr} {
    set segs [cap::read $addr 1]
    if {[lindex $segs 0 0] ne "D"} { return "" }
    scan [lindex $segs 0 2] %2x v
    return $v
}

# The text screen: {width hex} of the name table of SCREEN 0 or 1 (SCRMOD $FCAF; TXTNAM $F3B3 / T32NAM $F3BD, MSX2
# Technical Handbook appendix 4), 24 rows. SCREEN 0 with LINL40 ($F3AE) above 40 is MSX2's 80-column mode (its name
# table 80 a row: MODE 80 under COMMAND.COM 1.11, D-CMD111). The only VRAM read this library offers.
# is the program's own memory in page p (0-3)? the RAM's slot, and with a mapper the segment in cap::tpa: yes or no only
proc cap::own_page {p} {
    variable tpa
    variable segmask
    if {[get_selected_slot $p] ne [get_selected_slot 3]} { return 0 }
    return [expr {$p == 3 || ![llength $tpa] || ([debug read ioports [expr {0xFC + $p}]] & $segmask) == ([lindex $tpa $p] & $segmask)}]
}
proc cap::screen {} {
    set m [cap::byte 0xFCAF]
    if {$m == 0} {
        set base [cap::word 0xF3B3]
        set w [expr {[cap::byte 0xF3AE] > 40 ? 80 : 40}]
    } else { set base [cap::word 0xF3BD]; set w 32 }
    binary scan [debug read_block VRAM $base [expr {$w * 24}]] H* h
    return [list $w $h]
}

# ---- two machines (rulings 2026-12-03, docs/spec-plan.md): compare and transplant state, values never returned ----
# Both take machine ids (create_machine / list_machines) and act through their prefixed debug commands. Page 3 only
# ($C000-$FFFF: RAM on every machine measured), and never a CODE range -- unless cap::pair_code is set (ruling
# 2026-12-03): then code too, and pages 0-2 where cap::pair_ram found RAM on both machines. cap::diff returns ADDRESSES that differ;
# cap::transplant copies the bytes at the given addresses from machine A to machine B and returns how many.

# code areas only with cap::pair_code set (ruling 2026-12-03, "code areas too"); $FFFF (the slot register) never
# pages 0-2 only with cap::pair_code too, and only where both machines show the same slot as their page 3 (RAM):
# cap::pair_pages is set by cap::diff from the two machines' slot maps
variable pair_pages {0 0 0 1}
proc cap::_pair_ok {a} {
    variable code
    variable pair_code
    variable pair_pages
    variable tpa
    if {$a < 0xC000 && [llength $tpa]} { return 0 }     ;# no pair work below page 3 with a mapper in use
    if {$a < 0 || $a >= 0xFFFF} { return 0 }
    if {$a < 0xC000 && !($pair_code && [lindex $pair_pages [expr {$a >> 14}]])} { return 0 }
    return [expr {$pair_code || ![cap::_in $a $code]}]
}
proc cap::pair_ram {ma mb} {
    # which pages show RAM (page 3's slot) on BOTH machines; switches the active machine and back
    variable pair_pages
    set was [activate_machine]
    set ram {1 1 1 1}
    foreach m [list $ma $mb] {
        activate_machine $m
        for {set p 0} {$p < 3} {incr p} {
            if {[get_selected_slot $p] ne [get_selected_slot 3]} { lset ram $p 0 } } }
    activate_machine $was
    set pair_pages $ram
    return $ram
}

proc cap::diff {ma mb ranges} {
    set out {}
    foreach r $ranges {
        lassign $r s e
        set s [expr {$s}]; set e [expr {$e}]
        if {$s < 0xC000 && !$::cap::pair_code} { error "cap::diff: page 3 only ($s)" }
        binary scan [${ma}::debug read_block memory $s [expr {$e - $s}]] cu* va
        binary scan [${mb}::debug read_block memory $s [expr {$e - $s}]] cu* vb
        for {set i 0} {$i < $e - $s} {incr i} {
            set a [expr {$s + $i}]
            if {[lindex $va $i] != [lindex $vb $i] && [cap::_pair_ok $a]} { lappend out $a }
        }
    }
    return $out
}

proc cap::transplant {ma mb addrs} {
    set n 0
    foreach a $addrs {
        if {![cap::_pair_ok $a]} { error "cap::transplant: $a is outside page 3 or in a code range" }
        ${mb}::debug write memory $a [${ma}::debug read memory $a]
        incr n
    }
    return $n
}

# cap::snap / cap::changed -- ruling 2026-12-03 ("addresses only"): which RAM addresses changed on ONE machine between
# two moments, e.g. across a ROM call. The snapshot's bytes stay inside this interpreter and are dropped when
# cap::changed answers; cap::changed returns address RANGES {start end-exclusive}, never a value. An address counts
# only when its page showed RAM (page 3's slot) at both moments; $FFFF (the slot register) never. Code areas count:
# an address is not a byte. A probe that wants a value calls cap::read, with its masking, as always.
namespace eval cap { variable snaps; array set snaps {} }
proc cap::snap {name s e} {
    variable snaps
    variable ramp
    cap::_slots
    set s [expr {$s}]; set e [expr {$e}]
    if {$s < 0 || $e > 0x10000 || $s >= $e} { error "cap::snap: bad range $s $e" }
    set snaps($name) [list $s $e $ramp [debug read_block memory $s [expr {$e - $s}]]]
    return {}
}
proc cap::changed {name} {
    variable snaps
    lassign $snaps($name) s e ramp0 b0
    unset snaps($name)
    cap::_slots
    binary scan $b0 cu* v0
    binary scan [debug read_block memory $s [expr {$e - $s}]] cu* v1
    set out {}; set from -1
    for {set i 0} {$i <= $e - $s} {incr i} {
        set hit 0
        if {$i < $e - $s} {
            set a [expr {$s + $i}]; set p [expr {$a >> 14}]
            set hit [expr {$a != 0xFFFF && [lindex $ramp0 $p] && [cap::_ram $p] && [lindex $v0 $i] != [lindex $v1 $i]}]
        }
        if {$hit && $from < 0} { set from [expr {$s + $i}] }
        if {!$hit && $from >= 0} { lappend out [list $from [expr {$s + $i}]]; set from -1 }
    }
    return $out
}

# cap::fcbarg -- ruling 2026-12-16 (Joost: "Yes, record the FCB"; docs/spec-plan.md): the 37 bytes of the FCB an
# SFIRST call passes (C = 11h, at DE), read at the $0005 / $F37D crossing, as its registers are. Only there: called
# when C is not 11h it returns "" and reads nothing. The answer is the bytes in hex, upper case.
proc cap::fcbarg {} {
    if {([reg bc] & 255) != 0x11} { return "" }
    binary scan [debug read_block memory [reg de] 37] H* h
    return [string toupper $h]
}

# cap::onreturn -- ruling 2026-12-26 (Joost: "Allow it"; docs/spec-plan.md): COMMAND2.COM's system calls with the registers
# at the call and at its return. At the $0005 crossing only, and only for a caller below `limit`: runs `script` once, when
# that call has come back. 1 if it will, else 0. The return address stays in here: it is neither answered nor written.
proc cap::onreturn {limit script} {
    if {[reg pc] != 5} { return 0 }
    set sp [reg sp]
    set back [expr {[debug read memory $sp] | [debug read memory [expr {($sp + 1) & 0xFFFF}]] << 8}]
    if {$back >= $limit} { return 0 }
    debug set_bp -once $back "\[reg sp\] == [expr {($sp + 2) & 0xFFFF}]" $script
    return 1
}
