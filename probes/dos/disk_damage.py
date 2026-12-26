# Copyright (c) 2026 Joost Yervante Damad
# SPDX-License-Identifier: BSD-2-Clause
"""disk_damage -- a FAT12 image of ours, changed on purpose for CHKDSK, FIXDISK and UNDEL (session2_probe's Z: lines).

    dir PATH              a directory; PATH as SUB or SUB\\DEEP, its parent is there
    file PATH="text"      a file in a directory
    big PATH N            a file of N clusters, each filled with its own number
    fat C V               the entry of cluster C in every FAT becomes V; fat2 C V: in the second FAT only
    size PATH N           the size in the directory
    start PATH C          the first cluster in the directory
    data PATH OFF HEX     bytes in the file's or directory's first cluster (ours)
    lost N                N free clusters become one chain that no file has
    noid                  the boot sector has no volume id (published: DPARM's -1), as on an MSX-DOS 1 disk
    wipe                  no file is left
    boot OFF HEX          bytes of ours in the boot sector
    id XXXXXXXX           the volume id's four bytes
C is a number, PATH, PATH+n (the n-th cluster behind its first) or free+n; V the same, 0, or `end`, `bad`.
"""
import hashlib
import re
import struct

from dos2_lib import DC

VOL = 0x20                                          # "VOL_ID", 0, then the 4 bytes of the id (dos2del_probe)


class Disk:
    def __init__(self, img):
        self.b, self.p = img, DC.bpb(bytes(img))
        p = self.p
        self.clus = p["sectors_per_cluster"] * p["bytes_per_sector"]
        self.max = 1 + (p["total_sectors"] * p["bytes_per_sector"] - p["data_off"]) // self.clus

    def get(self, c, copy=0):
        o = self.p["fat_off"] + copy * self.p["sectors_per_fat"] * self.p["bytes_per_sector"] + c * 3 // 2
        v = struct.unpack_from("<H", self.b, o)[0]
        return v >> 4 if c & 1 else v & 0xFFF

    def put(self, c, v, copies=None):
        for f in copies or range(self.p["fats"]):
            o = self.p["fat_off"] + f * self.p["sectors_per_fat"] * self.p["bytes_per_sector"] + c * 3 // 2
            w = struct.unpack_from("<H", self.b, o)[0]
            struct.pack_into("<H", self.b, o, (w & 0xF) | v << 4 if c & 1 else (w & 0xF000) | v)

    def chain(self, c):
        out = []
        while 2 <= c <= self.max and c not in out:
            out.append(c)
            c = self.get(c)
        return out

    def at(self, c):
        return self.p["data_off"] + (c - 2) * self.clus

    def free(self):
        return [c for c in range(2, self.max + 1) if self.get(c) == 0]

    def slots(self, path):
        """the offsets of a directory's entries; "" the root"""
        if not path:
            return [self.p["root_off"] + 32 * i for i in range(self.p["root_entries"])]
        c = struct.unpack_from("<H", self.b, self.entry(path) + 26)[0]
        return [self.at(k) + i for k in self.chain(c) for i in range(0, self.clus, 32)]

    def entry(self, path):
        up, _, name = path.rpartition("\\")
        want = self.raw(name)
        return next(o for o in self.slots(up) if bytes(self.b[o:o + 11]) == want)

    @staticmethod
    def raw(name):
        base, _, ext = name.upper().partition(".")
        return (base.ljust(8) + ext.ljust(3)).encode()

    def add(self, path, attr, data, clusters):
        up, _, name = path.rpartition("\\")
        o = next(o for o in self.slots(up) if self.b[o] in (0, 0xE5))
        cs = self.free()[:clusters]
        for i, c in enumerate(cs):
            self.put(c, cs[i + 1] if i + 1 < len(cs) else 0xFFF)
            self.b[self.at(c):self.at(c) + self.clus] = data[i * self.clus:(i + 1) * self.clus].ljust(self.clus, b"\0")
        self.b[o:o + 32] = struct.pack("<11sB10xHHHI", self.raw(name), attr, 0x5000, 0x5D81, cs[0] if cs else 0,
                                       0 if attr & 0x10 else len(data))
        return cs[0] if cs else 0

    def cluster(self, s):
        if s in ("end", "bad"):
            return {"end": 0xFFF, "bad": 0xFF7}[s]
        if re.fullmatch(r"\d+", s):
            return int(s)
        name, _, n = s.partition("+")
        if name == "free":
            return self.free()[int(n or 0)]
        return self.chain(struct.unpack_from("<H", self.b, self.entry(name) + 26)[0])[int(n or 0)]


def apply(img, lines):
    d = Disk(img)
    for l in lines:
        what, _, rest = l.partition(" ")
        if what == "dir":
            up = struct.unpack_from("<H", d.b, d.entry(rest.rpartition("\\")[0]) + 26)[0] if "\\" in rest else 0
            c = d.add(rest, 0x10, bytes(d.clus), 1)
            for i, (n, k) in enumerate(((b".", c), (b"..", up))):
                d.b[d.at(c) + 32 * i:d.at(c) + 32 * i + 32] = struct.pack("<11sB10xHHHI", n.ljust(11), 0x10, 0x5000, 0x5D81, k, 0)
        elif what == "file":
            path, v = rest.split("=", 1)
            data = v.strip('"').encode().decode("unicode_escape").encode("latin-1")
            d.add(path, 0x20, data, -(-len(data) // d.clus))
        elif what == "big":
            path, n = rest.split()
            d.add(path, 0x20, b"".join(bytes([65 + i]) * d.clus for i in range(int(n))), int(n))
        elif what in ("fat", "fat2"):
            c, v = (d.cluster(x) for x in rest.split())
            d.put(c, v, [1] if what == "fat2" else None)
        elif what == "size":
            path, n = rest.split()
            struct.pack_into("<I", d.b, d.entry(path) + 28, int(n))
        elif what == "start":
            path, c = rest.split()
            struct.pack_into("<H", d.b, d.entry(path) + 26, d.cluster(c))
        elif what == "data":
            path, off, v = rest.split()
            at = d.at(d.cluster(path)) + int(off)
            d.b[at:at + len(v) // 2] = bytes.fromhex(v)
        elif what == "lost":
            cs = d.free()[:int(rest)]
            for i, c in enumerate(cs):
                d.put(c, cs[i + 1] if i + 1 < len(cs) else 0xFFF)
        elif what == "wipe":
            n = d.p["sectors_per_fat"] * d.p["bytes_per_sector"]
            for f in range(d.p["fats"]):
                d.b[d.p["fat_off"] + f * n + 3:d.p["fat_off"] + (f + 1) * n] = bytes(n - 3)
            d.b[d.p["root_off"]:d.p["root_off"] + 32 * d.p["root_entries"]] = bytes(32 * d.p["root_entries"])
        elif what == "boot":
            off, v = rest.split()
            d.b[int(off):int(off) + len(v) // 2] = bytes.fromhex(v)
        elif what == "id":
            d.b[VOL + 7:VOL + 11] = bytes.fromhex(rest)
        elif what == "noid":
            assert bytes(d.b[VOL:VOL + 6]) == b"VOL_ID", "no volume id to take away"
            d.b[VOL:VOL + 11] = bytes(11)
        else:
            raise SystemExit(f"Z:{l}: unknown")


def facts(img):
    """what disk_tree does not say, of a disk with files of ours: the boot sector's parameters, the volume id there or not
    (never which) and the byte behind its name; the cells of both FATs; what the deleted entries still hold; where each file starts; the hash of the boot
    sector without its volume id"""
    d = Disk(bytearray(img))
    cells = [" ".join("%03X" % d.get(c, f) for c in range(d.max + 1)).rstrip("0 ") for f in range(d.p["fats"])]
    gone = [f"{chr(d.b[o + 12]) if d.b[o + 12] > 32 else '.'}{bytes(d.b[o + 1:o + 11]).decode('latin-1')} "
            f"{struct.unpack_from('<H', d.b, o + 26)[0]} {struct.unpack_from('<I', d.b, o + 28)[0]}" for o in d.slots("") if d.b[o] == 0xE5]
    has = bytes(d.b[VOL:VOL + 6]) == b"VOL_ID"
    return {"vol_id": has, "dirty": d.b[VOL + 6] if has else None, "bpb": {k: v for k, v in d.p.items() if not k.endswith("_off")},
            "fat": cells[0], "fat2": "same" if cells[1] == cells[0] else cells[1], "deleted": gone,
            "starts": " ".join(f"{bytes(d.b[o:o + 11]).decode('latin-1').replace(' ', '')}:{struct.unpack_from('<H', d.b, o + 26)[0]}"
                               for o in d.slots("") if d.b[o] not in (0, 0xE5)),
            "boot": hashlib.sha256(bytes(d.b[:VOL + 7]) + bytes(d.b[VOL + 11:512])).hexdigest()[:16]}
