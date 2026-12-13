#!/usr/bin/env python3
"""Build and inspect Timex FDD 3000 (TOS) disk images.

  mkdisk.py BLANK.dsk OUT.dsk [--code NAME FILE ADDR] [--basic NAME FILE LINE]
                              [--mono NAME LOADER.bin DATA...] [--raw NAME FILE]
  mkdisk.py --list IMAGE.dsk
  mkdisk.py --wipe SYSTEM.dsk OUT.dsk    the same disk with all files erased
                        except the system ones, so it still boots its TOS
                        (needed for A.4, which keeps the TOS in a file on
                        specially formatted tracks); 40 tracks SS only

BLANK.dsk is a formatted TOS disk (system tracks 0-3, directory on track 4).
NAME is "NAME.EXT". --raw stores FILE bytes as they are (no TOS header).
--mono makes one BASIC file: a short BASIC program holding LOADER.bin, padded
to a sector boundary, followed by every DATA file, each from a new sector.
"""
import sys

SKEW = 7


class Disk:
    def __init__(self, path):
        self.img = bytearray(open(path, 'rb').read())
        d = self.img
        self.sides = d[0x31]
        ext = d[:8] == b'EXTENDED'
        self.pos = {}                       # (logical track, phys sector) -> offset
        off = 0x100
        for i in range(d[0x30] * self.sides):
            size = d[0x34 + i] << 8 if ext else d[0x32] + 256 * d[0x33]
            if not size:
                continue
            h = d[off:off + 256]
            p = off + 256
            for j in range(h[0x15]):
                info = h[0x18 + j * 8:0x20 + j * 8]
                self.pos[(h[0x10] * self.sides + h[0x11], info[2])] = p
                p += 128 << info[3]
            off += size
        boot = self.sector(0, 0)
        if boot[:4] == b'\xdd\x21\x00\x00':   # TOS A.4: boot code here, the format
            self.ds = self.sector(0, 9)[9] != 0 # flag is byte 9 of sector 9
        else:
            self.ds = boot[0x0E] != 0
        self.spb = 16 if self.ds else 4     # sectors per allocation block
        self.tracks = 160 if self.ds else 40
        self.blocks = (self.tracks - 4) * 16 // self.spb
        self.dir_blocks = 4096 // (self.spb * 256)

    def save(self, path):
        open(path, 'wb').write(self.img)

    def sector(self, track, phys):
        p = self.pos[(track, phys)]
        return bytes(self.img[p:p + 256])

    def lsector(self, track, ls):
        return self.sector(track, ls * SKEW % 16)

    def put_lsector(self, track, ls, data):
        p = self.pos[(track, ls * SKEW % 16)]
        self.img[p:p + 256] = data.ljust(256, b'\0')

    # block b, sector n inside it -> (logical track, logical sector)
    def where(self, block, n):
        ls = block * self.spb + n
        return 4 + ls // 16, ls % 16

    def directory(self):
        return bytearray(b''.join(self.lsector(4, s) for s in range(16)))

    def write_directory(self, d):
        for s in range(16):
            self.put_lsector(4, s, bytes(d[s * 256:s * 256 + 256]))

    @staticmethod
    def name11(name):
        base, _, ext = name.upper().partition('.')
        return (base[:8].ljust(8) + ext[:3].ljust(3)).encode('ascii')

    def entries(self):
        d = self.directory()
        for i in range(128):
            e = d[i * 32:i * 32 + 32]
            if e[0] != 0xE5:
                yield i, e

    def add(self, name, data, dirno=0):
        """Store data as file NAME. Returns [(track, logical sector)] per sector."""
        n11 = self.name11(name)
        used = set(range(self.dir_blocks))
        d = self.directory()
        for i in range(128):
            e = d[i * 32:i * 32 + 32]
            if e[0] == 0xE5:
                continue
            if e[0] == dirno and bytes(c & 0x7F for c in e[1:12]) == n11:
                raise SystemExit(f'{name}: already on the disk')
            if e[0] != 0xFF and e[9:12] != b'DIR':
                used.update(b for b in e[16:32] if b)
        free = [b for b in range(self.blocks) if b not in used]
        nsec = (len(data) + 255) // 256
        nblk = (nsec + self.spb - 1) // self.spb
        if nblk > len(free):
            raise SystemExit(f'{name}: disk full')
        blocks = free[:nblk]
        where = []
        for s in range(nsec):
            t, ls = self.where(blocks[s // self.spb], s % self.spb)
            self.put_lsector(t, ls, data[s * 256:s * 256 + 256])
            where.append((t, ls))
        per_entry = 16 * self.spb           # sectors described by one entry
        for ext in range(max(1, (nsec + per_entry - 1) // per_entry)):
            secs = min(per_entry, nsec - ext * per_entry)
            last = nsec <= (ext + 1) * per_entry
            records = secs * 2
            blk = blocks[ext * 16:(ext + 1) * 16]
            entry = bytes([dirno]) + n11 + bytes([ext, len(data) & 0xFF if last else 0,
                                                  records >> 8, records & 0xFF])
            entry += bytes(blk).ljust(16, b'\0')
            slot = next((i for i in range(128) if d[i * 32] == 0xE5), None)
            if slot is None:
                raise SystemExit('directory full')
            d[slot * 32:slot * 32 + 32] = entry
        self.write_directory(d)
        return where

    def read(self, name):
        n11 = self.name11(name)
        ents = sorted((e for _, e in self.entries()
                       if bytes(c & 0x7F for c in e[1:12]) == n11), key=lambda e: e[12])
        out = bytearray()
        for e in ents:
            secs = (e[14] * 256 + e[15] + 1) // 2
            blk = [b for b in e[16:32] if b]
            for s in range(secs):
                t, ls = self.where(blk[s // self.spb], s % self.spb)
                out += self.lsector(t, ls)
        if ents and ents[-1][13]:
            del out[len(out) - 256 + ents[-1][13]:]
        return bytes(out)


def word(v):
    return bytes([v & 0xFF, v >> 8])


def code_file(data, addr):
    return bytes([3]) + word(len(data)) + word(addr) + data


def basic_file(prog, line):
    return bytes([0]) + word(line) + word(len(prog)) + word(len(prog)) + prog


def basic_line(number, body):
    body += b'\r'
    return bytes([number >> 8, number & 0xFF]) + word(len(body)) + body


def num(n):
    """VAL "n" - keeps the program free of the 5-byte number form."""
    return b'\xB0"' + str(n).encode() + b'"'


def loader_program(code):
    """10 REM <code> : 20 RANDOMIZE USR (PEEK 23635+256*PEEK 23636+5)
    The code is entered with BC = its own address."""
    line10 = basic_line(10, b'\xEA' + code)
    usr = (b'\xF9\xC0(\xBE' + num(23635) + b'+' + num(256) + b'*\xBE' + num(23636) +
           b'+' + num(5) + b')')
    return line10 + basic_line(20, usr)


def mono_file(loader, blocks):
    """One BASIC file; returns (bytes, [(first sector, sectors)] per data block)."""
    head = basic_file(loader_program(loader), 20)
    out = bytearray(head.ljust((len(head) + 255) // 256 * 256, b'\0'))
    table = []
    for b in blocks:
        first = len(out) // 256
        n = (len(b) + 255) // 256
        out += b.ljust(n * 256, b'\0')
        table.append((first, n))
    return bytes(out), table


def main(argv):
    if argv[:1] == ['--list']:
        d = Disk(argv[1])
        print('format:', '80 tracks DS' if d.ds else '40 tracks SS')
        for i, e in d.entries():
            name = bytes(c & 0x7F for c in e[1:12]).decode('ascii', 'replace')
            print(f'{i:3} dir={e[0]:3} {name[:8]}.{name[8:]} ext={e[12]} last={e[13]:3} '
                  f'records={e[14] * 256 + e[15]:4} blocks={[b for b in e[16:32] if b]}')
        return
    if argv[:1] == ['--wipe']:
        d = Disk(argv[1])
        if d.ds:
            raise SystemExit('--wipe: 40 track single sided disks only')
        cat = d.directory()
        for off in range(0, len(cat), 32):
            name = bytes(c & 0x7F for c in cat[off + 1:off + 12])
            if cat[off] != 0xFF and name.lower() != b'system  tos':
                cat[off:off + 32] = b'\xe5' * 32
        d.write_directory(cat)
        d.save(argv[2])
        return
    if len(argv) < 2:
        raise SystemExit(__doc__)
    d = Disk(argv[0])
    args = argv[2:]
    while args:
        kind = args.pop(0)
        name = args.pop(0)
        if kind == '--code':
            path, addr = args.pop(0), int(args.pop(0), 0)
            where = d.add(name, code_file(open(path, 'rb').read(), addr))
        elif kind == '--basic':
            path, line = args.pop(0), int(args.pop(0), 0)
            where = d.add(name, basic_file(open(path, 'rb').read(), line))
        elif kind == '--raw':
            where = d.add(name, open(args.pop(0), 'rb').read())
        elif kind == '--mono':
            loader = open(args.pop(0), 'rb').read()
            blocks = []
            while args and not args[0].startswith('--'):
                blocks.append(open(args.pop(0), 'rb').read())
            data, table = mono_file(loader, blocks)
            where = d.add(name, data)
            for i, (first, n) in enumerate(table):
                t, ls = where[first]
                print(f'  block {i}: file sector {first}, {n} sectors, track {t} logical sector {ls}')
        else:
            raise SystemExit(f'unknown option {kind}')
        print(f'{name}: {len(where)} sectors, starts at track {where[0][0]} logical sector {where[0][1]}')
    d.save(argv[1])


if __name__ == '__main__':
    main(sys.argv[1:])
