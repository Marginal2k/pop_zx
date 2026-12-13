#!/usr/bin/env python3
"""Prince of Persia for the Timex FDD 3000 (TOS), ZX Spectrum 128: build/prince_tos.dsk, in English.

    python tools/build_tos.py [--raw] [-v]      English (res_en): build/prince_tos.dsk
    python tools/build_tos.py --ru              Russian (res): build/prince_tos_ru.dsk
    python tools/build_tos.py --base DISK.dsk   another TOS system disk to build on
    python tools/build_tos.py --two [--ru]      two 40 track single sided disks, no General Sound:
                                                build/prince_tos_40t_disk1.dsk and _disk2.dsk

Runs build.py (programs, resources, packing, the TR-DOS disk map) and puts the map into one
BASIC file "START" (TOS runs it at power on), with the TOS driver (src/tos/) instead of TR-DOS:

  [BASIC part: 10 REM stub, installer, driver + loader : 20 RANDOMIZE USR]
  then, from the next sector of the file, the TR-DOS disk map from its sector 0:
  General Sound bank and all blocks, at the same sector numbers as on the TR-DOS disk.

No track or sector of the disk is stored anywhere. The disk is a copy of a TOS system disk
(--base, default: the blank TOS A.2 disk, double sided, in $TOS_BLANK) with its other files erased;
TOS A.1, A.2, A.4 and Q.2 are supported.
The file takes about 270K (108K of it the General Sound bank): an 80 track double sided disk.

--two: without General Sound the game is 176K, a 40 track disk holds 140K. Every block except the
levels and the ending is on both disks, at the same place of the file; levels 1-7 are on disk 1
(file "PRINCE", started by START: 10 LOAD *"PRINCE"), levels 8-13 and the ending on disk 2 (file
"PRINCE2"). The loader asks for the other disk when a block is only there: after level 7, and for
a new game after that. --base names a single sided disk then.
"""
import json
import os
import struct
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, ROOT)
sys.path.insert(0, os.path.join(ROOT, 'tools'))


def take(flag):
    if flag not in sys.argv:
        return None
    i = sys.argv.index(flag)
    v = sys.argv[i + 1]
    del sys.argv[i:i + 2]
    return v


BASE_DISK = take('--base')
TWO = '--two' in sys.argv
if TWO:
    sys.argv.remove('--two')
RUSSIAN = '--ru' in sys.argv
if RUSSIAN:
    sys.argv.remove('--ru')
elif '--res' not in sys.argv:
    sys.argv += ['--res', os.path.join(ROOT, 'res_en')]
sys.argv += ['--out', os.path.join(ROOT, 'build', 'obj', 'tos_trd_unused.trd')]
import build                                    # noqa: E402  (reads sys.argv)
import tosdisk                                  # noqa: E402

TOSSRC = os.path.join(build.SRC, 'tos')
BLANK = os.path.join(os.environ.get('TOS_BLANK', r'C:\Users\User\Documents\GitHub\Data storage systems for the ZX Spectrum'
                                    r'\Disk Images\TIMEX\Timex FDD3000\Blank'),
                     'fdd3000_tos_a2_sssd.dsk' if TWO else 'fdd3000_tos_a2_dsdd.dsk')
DEFS = ['-DTWODISK'] if TWO else []
DISK2 = ['LEVEL%d' % n for n in range(8, 14)] + ['ENDING', 'ENDFILE', 'FONT1', 'OMUSIC']
DISK1 = ['LEVEL%d' % n for n in range(1, 8)]

trds = []
_finish = build.Trd.finish


def finish(self, label):
    trds.append(self)
    return _finish(self, label)


build.Trd.finish = finish
packed = []                                     # (org, data) as build.main packs them
if TWO:
    _pack = build.pack

    def pack(org, data):
        packed.append((org, data))
        return _pack(org, data)

    build.pack = pack
    build.BLOCKS['GSLOAD'] = build.BLOCKS['GSLOAD'][:3] + ({'NO_GS': 1},)
build.main()
trd = trds[-1]
obj = os.path.join(build.OUT, 'obj')


def sjasm(args):
    r = subprocess.run([build.SJASM, '--nologo', '--msg=war', '-Wno-opkeyword', '-I' + TOSSRC, '-I' + build.SRC, '-I' + obj] + args,
                       capture_output=True, text=True)
    msgs = (r.stdout + r.stderr).strip()
    if msgs:
        print(msgs)
    if r.returncode != 0 or 'error' in msgs.lower():
        build.die('assembling %s failed' % args[-1])


def src(name):
    return os.path.join(TOSSRC, name).replace(os.sep, '/')


diskio = build.bsym_org()
sjasm(DEFS + ['--raw=' + os.path.join(obj, 'tos_resident.bin'), '--sym=' + os.path.join(obj, 'tos_resident.sym'),
              src('resident.asm')])


def one_disk_map():
    end = max(trd.used) + 1                             # the map: TR-DOS sectors MAP_BASE .. end
    stream = bytearray(trd.img[build.MAP_BASE * 256:end * 256])
    stream[:build.BOOT_SECTORS * 256] = bytes(build.BOOT_SECTORS * 256)     # the driver is in the BASIC part here
    return [stream]


def two_disk_maps():
    """-> [map of disk 1, map of disk 2]; writes the driver's table (obj/disk_table.inc) for them"""
    order = build.diskmap()[0]
    blocks = dict(zip(order, packed[-len(order):]))     # the General Sound bank is packed first: not used
    maps = [bytearray(), bytearray()]
    entries = {}

    def put(name, disks, flag):
        org, data = blocks[name]
        body, delta, pad = build.pack(org, data)
        nsec = (len(body) + 255) // 256
        sector = len(maps[disks[0]]) // 256
        for k in disks:
            maps[k] += body.ljust(nsec * 256, b'\0')
        line = build.entry(build.MAP_BASE + sector, body, delta, len(data), pad, name)
        assert ',0   ;' in line
        entries[name] = line.replace(',0   ;', ',%s   ;' % flag)

    for name in order:
        if name not in DISK1 + DISK2:
            put(name, [0, 1], '0')
    for name in DISK1:
        put(name, [0], '"1"')
    for name in DISK2:
        put(name, [1], '"2"')
    with open(os.path.join(obj, 'tos_two_blocks.json'), 'w') as f:       # for tests/tos/run_two.mjs
        json.dump([(n, blocks[n][1].hex()) for n in order], f)
    with open(os.path.join(obj, 'disk_table.inc'), 'w', newline='\n') as f:
        f.write('; generated by build_tos.py --two\n' + '\n'.join(entries[n] for n in order) + '\n')
    return maps


def image():
    """-> the game file of each disk (7-byte header + BASIC part + the disk map)"""
    maps = two_disk_maps() if TWO else one_disk_map()
    bbin, bsym = build.assemble('tos_boot', 'tos/boot.asm', diskio, 0x400, {'TWODISK': 1} if TWO else None)
    blen = bsym['BOOT_END'] - diskio
    loader = bytearray(bbin[:blen])
    more = []
    if TWO:
        res = dict(l.split(':', 1) for l in open(os.path.join(obj, 'tos_resident.sym')) if l.startswith('SW_CDP:'))
        more = ['-DSW_VARS=%d' % (int(res['SW_CDP'].split()[1], 16) - 0x2060)]
    sjasm(DEFS + more + ['-DLOADER_LEN=%d' % blen, '-DBOOT=%d' % bsym['BOOT'],
                         '--raw=' + os.path.join(obj, 'tos_install.bin'), src('install.asm')])
    inst = open(os.path.join(obj, 'tos_install.bin'), 'rb').read()

    def head(base):
        at = bsym['TOSBASE'] - diskio
        loader[at:at + 2] = struct.pack('<H', base)
        payload = inst + bytes(loader)
        stub = bytes([0xF3, 0x21, 16, 0, 0x09, 0x11, 0x00, 0x80, 0x01]) + struct.pack('<H', len(payload)) + \
            bytes([0xED, 0xB0, 0xC3, 0x00, 0x80])       # di: ld hl,16: add hl,bc: ld de,#8000: ld bc: ldir: jp #8000
        assert len(stub) == 16
        return tosdisk.basic_file(tosdisk.loader_program(stub + payload), 20)

    base = (len(head(0)) + 255) // 256
    basic = head(base)
    if 23755 + len(basic) + 600 >= 0x8000:
        build.die('the BASIC part of START reaches the installer address')
    print('TOS: BASIC part %d bytes, driver + loader %d bytes at #%04X, disk map from sector %d' % (len(basic), blen, diskio, base))
    # the map starts at the same sector of both game files (disk 2 is not started: zeros there)
    return [(basic if k == 0 else b'').ljust(base * 256, b'\0') + bytes(m) for k, m in enumerate(maps)]


def write(out, files):
    d = tosdisk.Disk(BASE_DISK or BLANK)
    cat = d.directory()                                 # keep the label and the system, erase the other files
    for off in range(0, len(cat), 32):
        n = bytes(c & 0x7F for c in cat[off + 1:off + 12])
        if cat[off] != 0xFF and n.lower() != b'system  tos':
            cat[off:off + 32] = b'\xe5' * 32
    d.write_directory(cat)
    free = (d.blocks - d.dir_blocks) * d.spb * 256
    size = sum(-(-len(data) // (d.spb * 256)) * d.spb * 256 for _, data in files)
    print('TOS: %s, the disk holds %d' % (', '.join('file %s %d bytes' % (n, len(data)) for n, data in files), free))
    if size > free:
        build.die('the game does not fit on this disk%s' % ('' if TWO else ' (an 80 track double sided one is needed)'))
    for name, data in files:
        d.add(name, data)
    out = os.path.join(build.OUT, out)
    d.save(out)
    print('written %s' % os.path.relpath(out, build.ROOT))


games = image()
ru = '_ru' if RUSSIAN else ''
if TWO:
    start = tosdisk.basic_file(tosdisk.basic_line(10, b'\xef*"PRINCE"'), 10)
    write('prince_tos%s_40t_disk1.dsk' % ru, [('START', start), ('PRINCE', games[0])])
    write('prince_tos%s_40t_disk2.dsk' % ru, [('PRINCE2', games[1])])
else:
    write('prince_tos%s.dsk' % ru, [('START', games[0])])
