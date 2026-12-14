#!/usr/bin/env python3
# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
"""dmk -- a 720 KB .dsk layout of ours as a DMK raw-track image, with chosen faults, so the emulated WD2793 gives the
disk errors a real drive gives (CRC, record not found, a wrong track) that a .dsk image never can.

The DMK layout is the one openMSX's DMKDiskImage reads (src/fdc/DMKDiskImage.cc, GPL; the published DMK format): a
16-byte header (write protect 00h / FFh, tracks, track length incl. the table, flags: 10h single-sided, reserved and
format all 0), then per track and side a 128-byte table of 64 little-endian pointers (track offset of each sector
header's FEh mark, + 128, bit 15 set for MFM, 0 ends) and the raw MFM track. Each track is the IBM System 34 layout
(the WD2793's format): gap 4a, index mark, gap 1, then per sector 12 x 00h, A1h A1h A1h FEh C H R N CRC, gap 2,
12 x 00h, A1h A1h A1h FBh, 512 data bytes, CRC, gap 3; filled with 4Eh to 6250 bytes. CRC: CCITT, init FFFFh, over
the three A1h and the mark, big-endian.

faults: a dict logical sector -> "dcrc" (a wrong data CRC), "idcrc" (a wrong header CRC), "gone" (no header: record
not found); and track -> ("track", c) (every header on both sides of that track says track c)."""

import struct

SPT, SIDES, TRACKS, TLEN = 9, 2, 80, 6250


def crc16(data, crc=0xFFFF):
    for b in data:
        crc ^= b << 8
        for _ in range(8):
            crc = ((crc << 1) ^ 0x1021) if crc & 0x8000 else crc << 1
            crc &= 0xFFFF
    return crc


def track(img, t, side, faults):
    raw = bytearray(b"\x4E" * 80 + b"\x00" * 12 + b"\xC2" * 3 + b"\xFC" + b"\x4E" * 50)
    idam = []
    tf = faults.get(("track", t))
    for r in range(1, SPT + 1):
        lsec = (t * SIDES + side) * SPT + (r - 1)
        f = faults.get(lsec)
        raw += b"\x00" * 12
        if f != "gone":
            idam.append(len(raw) + 3)
            hdr = b"\xA1\xA1\xA1\xFE" + bytes([tf[1] if tf else t, side, r, 2])
            c = crc16(hdr) ^ (0x5555 if f == "idcrc" else 0)
            raw += hdr + struct.pack(">H", c)
        else:
            raw += b"\x4E" * 10                      # no header at all: the sector cannot be found
        raw += b"\x4E" * 22 + b"\x00" * 12
        data = b"\xA1\xA1\xA1\xFB" + bytes(img[lsec * 512:(lsec + 1) * 512])
        c = crc16(data) ^ (0x5555 if f == "dcrc" else 0)
        raw += data + struct.pack(">H", c) + b"\x4E" * 84
    assert len(raw) <= TLEN, len(raw)
    raw += b"\x4E" * (TLEN - len(raw))
    table = bytearray(128)
    for i, off in enumerate(idam):
        struct.pack_into("<H", table, 2 * i, (off + 128) | 0x8000)
    return bytes(table) + bytes(raw)


def from_dsk(img, faults=None, protect=False):
    """img: a 737280-byte .dsk layout (80 tracks, 2 sides, 9 x 512); returns the DMK image's bytes"""
    assert len(img) == TRACKS * SIDES * SPT * 512
    faults = faults or {}
    out = bytearray(16)
    out[0] = 0xFF if protect else 0x00
    out[1] = TRACKS
    struct.pack_into("<H", out, 2, TLEN + 128)
    for t in range(TRACKS):
        for side in range(SIDES):
            out += track(img, t, side, faults)
    return bytes(out)


if __name__ == "__main__":                            # self-check: the CRC of the standard example
    assert crc16(b"123456789") == 0x29B1
    print("dmk ok")
