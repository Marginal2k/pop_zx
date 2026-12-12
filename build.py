#!/usr/bin/env python3
"""Prince of Persia (ZX Spectrum 128, TR-DOS) - build script.

    python build.py            assemble everything, write build/prince.trd
    python build.py --list     also keep sjasmplus listings in build/lst/
    python build.py --raw      store all blocks unpacked (fast build, no ZX0 needed)
    python build.py -v         print the free space of every program
    python build.py --name boot            catalogue name of the game (default Prince); boot = starts by itself
    python build.py --res DIR [--out FILE]
                               take resources from DIR first (alternative graphics
                               made with tools/gfx.py), then from res/

Needs sjasmplus (https://github.com/z00m128/sjasmplus) in PATH
(or set the SJASMPLUS environment variable).
"""
import hashlib, math, os, re, shutil, struct, subprocess, sys

ROOT = os.path.dirname(os.path.abspath(__file__))
SRC = os.path.join(ROOT, 'src')
RES = os.path.join(ROOT, 'res')
OUT = os.path.join(ROOT, 'build')
SJASM = os.environ.get('SJASMPLUS', 'sjasmplus')
LISTING = '--list' in sys.argv
VERBOSE = '-v' in sys.argv
RAW = '--raw' in sys.argv              # do not pack the blocks


def _opt(name, default):
    return sys.argv[sys.argv.index(name) + 1] if name in sys.argv else default


RES_ALT = _opt('--res', None) and os.path.abspath(_opt('--res', None))
IMAGE = os.path.abspath(_opt('--out', os.path.join(OUT, 'prince.trd')))
NAME = _opt('--name', 'Prince')[:8]          # catalogue name of the monoblock (TR-DOS starts a file called boot by itself)


def resfile(name):
    if RES_ALT and os.path.exists(os.path.join(RES_ALT, name)):
        return os.path.join(RES_ALT, name)
    return os.path.join(RES, name)

# block name (D_xxx / N_xxx in src/disk.inc) -> what goes there
#   ('res', file, load address)            binary resource (LENGTH: bytes really used)
#   ('asm', source, org, {defines})        assembled program
BLOCKS = {
    'PRINCE':   ('res', 'prince.bin',   0xC000),
    'HIGH':     ('res', 'high.bin',     57458),
    'PRINCE1':  ('res', 'prince1.bin',  0xC000),
    'PRINCE2':  ('res', 'prince2.bin',  0xC000),
    'LONGGATE': ('res', 'longgate.bin', 61200),
    'LONGGATA': ('res', 'longgata.bin', 61200),
    'PRINCE2A': ('res', 'prince2a.bin', 0xC000),
    'LOADING':  ('res', 'loading.bin',  0x4000),
    'LOADING26': ('res', 'loading.bin', 0x4000),
    'PRINCE2C': ('res', 'prince2c.bin', 0xC000),
    'STEELMIR': ('res', 'steelmir.bin', 58608),
    'MUSIC':    ('asm', 'sndbank.asm',  0xC000, {}),
    'TILES':    ('res', 'tiles.bin',    0xD800),
    'TILESA':   ('res', 'tilesa.bin',   0xD800),
    'ENDFILE':  ('res', 'endfile.bin',  0xC000),
    'FONT1':    ('res', 'font1.bin',    59282),
    'OMUSIC':   ('res', 'omusic.bin',   0xC000),
    'PRINCE2B': ('res', 'prince2b.bin', 0xC000),
    'LONGGATB': ('res', 'longgatb.bin', 61200),
    'CUT1':     ('res', 'cut1.bin',     39000),
    'CUT2':     ('res', 'cut2.bin',     39000),
    'CUT3':     ('res', 'cut3.bin',     39000),
    'CUT4':     ('res', 'cut4.bin',     39000),
    'KERNEL':   ('asm', 'kernel.asm',   25000, {}),
    'GSLOAD':   ('asm', 'gsload.asm',   0x8000, {}),
    'INTRO':    ('asm', 'intro.asm',    26000, {}),
    'MENU':     ('asm', 'menu.asm',     29300, {}),
    'DEMO':     ('asm', 'demo.asm',     29300, {}),
    'ENDING':   ('asm', 'ending.asm',   29300, {}),
}
# Lengths that differ from the file: the files are whole sectors off the master disk.
LENGTH = {
    'LOADING26': 26 * 256,      # the game mostly loads the screen without its last 256 attribute bytes
    'PRINCE': 78 * 210, 'PRINCE1': 78 * 210,          # 78 sprites of 210 bytes
    'LONGGATE': 4100, 'LONGGATA': 4100, 'LONGGATB': 4100,   # 17 sectors at 61200 would run past #FFFF
}
for _n in range(1, 14):
    BLOCKS['LEVEL%d' % _n] = ('asm', 'game.asm', 29300, {'LVL': _n})


def die(msg):
    print('ERROR:', msg)
    sys.exit(1)


def symbols(path):
    s = {}
    for l in open(path):
        m = re.match(r'(\S+): EQU 0x([0-9A-F]+)', l)
        if m:
            s[m.group(1)] = int(m.group(2), 16)
    return s


def assemble(name, source, org, size, defines=None, extra=()):
    """Assemble src/<source> in a 128K device, save <size> bytes from <org>."""
    wrap = os.path.join(OUT, 'obj', '_build_' + name + '.asm').replace(os.sep, '/')
    binf = os.path.join(OUT, 'obj', name + '.bin')
    symf = os.path.join(OUT, 'obj', name + '.sym')
    with open(wrap, 'w', newline='\n') as f:
        f.write('        DEVICE  ZXSPECTRUM128\n')
        f.write('        INCLUDE "%s"\n' % source)
        f.write('        SAVEBIN "%s",%d,%d\n' % (binf.replace('\\', '/'), org, size))
    cmd = [SJASM, '--nologo', '--msg=war', '-Wno-opkeyword', '-I' + SRC, '-I' + os.path.join(OUT, 'obj'), '-I' + RES, '--sym=' + symf]
    if RES_ALT:                         # sjasmplus looks in the folder given last first
        cmd.insert(cmd.index('-I' + RES) + 1, '-I' + RES_ALT)
    cmd += ['-D%s=%s' % kv for kv in (defines or {}).items()]
    if LISTING:
        cmd.append('--lst=' + os.path.join(OUT, 'lst', name + '.lst'))
    cmd += list(extra) + [wrap]
    r = subprocess.run(cmd, capture_output=True, text=True)
    msgs = (r.stdout + r.stderr).strip()
    if msgs:
        print(msgs)
    if r.returncode != 0 or 'error' in msgs.lower():
        die('assembling %s failed' % name)
    return open(binf, 'rb').read(), symbols(symf)


MONO_START = 16                # the monoblock starts at track 1: first the BASIC part (one sector),
BOOT_SECTORS = 4               # then the driver + loader, then everything else; tables count sectors from MAP_BASE
MAP_BASE = MONO_START + 1


def basic_boot(entry, addr, nsec):
    """0 RANDOMIZE USR VAL "nnnnn": REM <machine code>
    One line, number 0, started automatically. The code in the REM reads the driver +
    loader from the sectors right after the BASIC part (TR-DOS keeps "the sector after
    the last one read" in #5CF4) and jumps to BOOT with DE = that place. PROG is 23867
    with TR-DOS present; the stub must end below DISKIO, where the block is read to."""
    code = bytes([0xED, 0x5B, 0xF4, 0x5C,              # LD DE,(#5CF4)
                  0xD5,                                # PUSH DE
                  0x21, addr & 255, addr >> 8,         # LD HL,DISKIO
                  0x01, 0x05, nsec,                    # LD BC,nsec*256+5
                  0xCD, 0x13, 0x3D,                    # CALL #3D13
                  0xD1,                                # POP DE
                  0xC3, entry & 255, entry >> 8])      # JP BOOT
    assert 0x0D not in code
    head = bytes([0xF9, 0xC0, 0xB0]) + b'"%05d":' + bytes([0xEA])      # RANDOMIZE USR VAL "n": REM
    usr = 23867 + 4 + len(head % 0)
    if usr + len(code) > addr:
        die('the BASIC stub runs into the driver it loads')
    body = head % usr + code + bytes([0x0D])
    p = struct.pack('>H', 0) + struct.pack('<H', len(body)) + body
    return p, p + bytes([0x80, 0xAA]) + struct.pack('<H', 0)    # program, file body with autostart line 0


class Trd:
    def __init__(self):
        self.img = bytearray(2560 * 256)
        self.files = []
        self.used = {}                        # sector -> owner

    @staticmethod
    def sector(ts):
        return (ts >> 8) * 16 + (ts & 255)

    def put(self, name, typ, start, length, ts, data, nsec=None, catalog=True):
        s = self.sector(ts)
        nsec = nsec or (len(data) + 255) // 256
        if len(data) > nsec * 256:
            die('%s: %d bytes do not fit into %d sectors' % (name, len(data), nsec))
        for k in range(s, s + nsec):
            if k in self.used:
                die('disk map: %s overlaps %s at track %d sector %d' % (name, self.used[k], k // 16, k % 16))
            if k < 9 or k >= 2560:
                die('disk map: %s is outside the disk / in the catalogue' % name)
            self.used[k] = name
        self.img[s * 256:s * 256 + len(data)] = data
        if catalog:
            self.files.append((name, typ, start, length, nsec, ts))

    def finish(self, label):
        if len(self.files) > 128:
            die('too many catalogue entries')
        for i, (name, typ, start, length, nsec, ts) in enumerate(self.files):
            e = name.ljust(8)[:8].encode('ascii') + typ.encode() + struct.pack('<HHB', start & 0xFFFF, length & 0xFFFF, nsec & 255)
            e += bytes([ts & 255, ts >> 8])
            self.img[i * 16:i * 16 + 16] = e
        last = max(self.used) + 1
        info = 8 * 256
        self.img[info + 0xE1] = last % 16
        self.img[info + 0xE2] = last // 16
        self.img[info + 0xE3] = 0x16                       # 80 tracks, double sided
        self.img[info + 0xE4] = len(self.files)
        struct.pack_into('<H', self.img, info + 0xE5, 2560 - last)   # free sectors
        self.img[info + 0xE7] = 0x10                       # TR-DOS id
        self.img[info + 0xEA:info + 0xF3] = b' ' * 9
        self.img[info + 0xF5:info + 0xFD] = label.ljust(8)[:8].encode('ascii')
        return bytes(self.img)


TITLE_CYR = 'ЮАБЦДЕФГХИЙКЛМНОПЯРСТУЖВЬЫЗШЭЩЧЪ'       # the titles font has these in place of #60..#7F


def intro_parts():
    """what intro.asm includes: its four pictures as ZX0 streams (bitmap, attributes) and the titles text"""
    obj = os.path.join(OUT, 'obj')
    for name in ('intro_title', 'intro_story1', 'intro_story2', 'intro_palace'):
        scr = open(resfile(name + '.scr'), 'rb').read()
        if len(scr) != 6912:
            die('%s.scr must be a 6912-byte screen' % name)
        open(os.path.join(obj, name + '.bmp.zx0'), 'wb').write(zx0(scr[:6144])[0])
        open(os.path.join(obj, name + '.atr.zx0'), 'wb').write(zx0(scr[6144:])[0])
    out = bytearray()
    lines = [x.rstrip() for x in open(resfile('intro_titles.txt'), encoding='utf-8').read().split('\n')]
    while lines and not lines[-1]:      # the empty tail is not stored: the intro adds 14 empty lines itself
        lines.pop()
    if len(lines) > 128:
        die('intro_titles.txt: %d lines of text, the room is for 128' % len(lines))
    for n, line in enumerate(lines, 1):
        if len(line) > 32:
            die('intro_titles.txt, line %d: longer than 32 characters' % n)
        for ch in line.ljust(32):
            if ch.upper() in TITLE_CYR:
                out.append(0x60 + TITLE_CYR.index(ch.upper()))
            elif 32 <= ord(ch) < 0x60:
                out.append(ord(ch))
            else:
                die('intro_titles.txt, line %d: no such character in the titles font: %r (see gfx/intro_font.png)' % (n, ch))
    open(os.path.join(obj, 'intro_titles.bin'), 'wb').write(bytes(out) + b'\0')


def diskmap():
    """-> block names in D_xxx order, {name: N_xxx}"""
    d, n = {}, {}
    for l in open(os.path.join(SRC, 'disk.inc')):
        m = re.match(r'^([DN])_(\w+)\s+EQU\s+(\d+)', l)
        if m:
            (d if m.group(1) == 'D' else n)[m.group(2)] = int(m.group(3))
    order = sorted(d, key=lambda k: d[k])
    if [d[k] for k in order] != list(range(len(order))):
        die('disk.inc: D_xxx numbers must be 0,1,2,... without gaps')
    return order, n


# ---------------------------------------------------------------- ZX0
def zx0_exe():
    for c in (os.environ.get('ZX0'), os.path.join(ROOT, 'tools', 'bin', 'zx0.exe'), os.path.join(ROOT, 'tools', 'bin', 'zx0')):
        if c and os.path.isfile(c):
            return c
    return shutil.which('zx0')


def zx0(data):
    """-> (packed bytes, delta). Results are cached in build/zx0cache."""
    cache = os.path.join(OUT, 'zx0cache')
    os.makedirs(cache, exist_ok=True)
    key = os.path.join(cache, hashlib.sha1(data).hexdigest())
    if os.path.exists(key + '.zx0'):
        return open(key + '.zx0', 'rb').read(), int(open(key + '.delta').read())
    exe = zx0_exe()
    if exe:
        src = key + '.in'
        open(src, 'wb').write(data)
        r = subprocess.run([os.path.abspath(exe), '-f', src, key + '.zx0'], capture_output=True, text=True)
        os.remove(src)
        m = re.search(r'\(delta (\d+)\)', r.stdout)
        if r.returncode or not m:
            die('zx0 failed: ' + r.stdout + r.stderr)
        delta = int(m.group(1))
    else:
        if not zx0.warned:
            print('zx0 compressor not found (tools/bin/zx0.exe, %ZX0% or PATH): using the Python port, this takes minutes')
            zx0.warned = True
        sys.path.insert(0, os.path.join(ROOT, 'tools', 'third_party'))
        from zx0 import zx0_compress
        packed, stats = zx0_compress(bytearray(data))
        open(key + '.zx0', 'wb').write(bytes(packed))
        delta = stats['delta']
    open(key + '.delta', 'w').write(str(delta))
    return open(key + '.zx0', 'rb').read(), delta


zx0.warned = False


def pack(org, data):
    """-> (bytes for the disk, delta (0 = stored), padding in front of the packed stream)"""
    if not RAW:
        packed, d = zx0(data)
        nsec = (len(packed) + 255) // 256
        # in place: the stream must end `delta` bytes past the block and fit below #10000,
        # and the sectors that hold it must not start below the block
        if d <= 8 and org + len(data) + d <= 0x10000 and nsec * 256 <= len(data) + d and nsec < (len(data) + 255) // 256:
            pad = nsec * 256 - len(packed)
            return bytes(pad) + packed, d, pad
    return data, 0, 0


def entry(sector, body, delta, ulen, pad, note):
    """a table entry; the first word is the sector counted from MAP_BASE - the loader turns it
    into sector, track once it knows where the monoblock lies"""
    return '        DEFW    %4d : DEFB %3d,%d : DEFW %5d : DEFB %3d,0   ; %s' % (
        sector - MAP_BASE, (len(body) + 255) // 256, delta, ulen, pad, note)


GS_CHUNK = 62 * 256            # the sample bank is read in pieces of whole sectors to #C000
GS_NOTE60 = 16574              # Hz a GS sample plays at with note 60


def sound_bank(trd, sector):
    """General Sound effects: res/sfx/sfx.csv -> chunks on the disk, gs_bank.inc (for gsload.asm)
    and sfx_ids.inc (effect numbers for the game). Returns the next free sector."""
    sounds = []; files = []
    for l in open(resfile('sfx/sfx.csv'), encoding='utf-8'):
        if l.strip() and not l.startswith('#'):
            name, fn, rate = [x.strip() for x in l.split(',')]
            sounds.append((name, open(resfile('sfx/' + fn), 'rb').read(), int(rate))); files.append(fn)
    ids = ['; generated by build.py from res/sfx/sfx.csv: effect numbers (GS sample handles)']
    recs = ['GS_RECS                 ; note, priority, length (24 bit)']
    stream = b''
    for i, (name, data, rate) in enumerate(sounds, 1):
        note = round(60 + 12 * math.log2(rate / GS_NOTE60))
        ids.append('SFX_%-18s EQU %d' % (name, i))
        recs.append('        DEFB    %d,#80 : DEFW %d : DEFB %d      ; %2d %s, %d Hz' % (note, len(data) & 0xFFFF, len(data) >> 16, i, name, rate))
        stream += data
    recs.append('        DEFB    0')
    chunks = ['GS_CHUNKS               ; disk entries of the bank, as in DSK_TABLE']
    for k in range(0, len(stream), GS_CHUNK):
        part = stream[k:k + GS_CHUNK]
        part += bytes(-len(part) % 256)            # whole sectors: no use of the driver's sector buffer
        body, delta, pad = pack(0xC000, part)
        ts = (sector // 16) << 8 | sector % 16
        trd.put('gsfx%d' % (k // GS_CHUNK), 'C', 0xC000, len(body), ts, body, catalog=False)
        chunks.append(entry(sector, body, delta, len(part), pad, 'chunk %d' % (k // GS_CHUNK)))
        sector += (len(body) + 255) // 256
    chunks.append('        DEFW    0')
    with open(os.path.join(OUT, 'obj', 'gs_bank.inc'), 'w', newline='\n') as f:
        f.write('; generated by build.py\nGS_NEED EQU %d\n' % (len(stream) + 8192) + '\n'.join(recs + chunks) + '\n')
    with open(os.path.join(OUT, 'obj', 'sfx_ids.inc'), 'w', newline='\n') as f:
        f.write('\n'.join(ids) + '\n')
    print('GS bank   %d effects, %d bytes' % (len(sounds), len(stream)))
    # the same effects for the AY (res/sfx/ay.csv), part of the music bank (sndbank.asm)
    sys.path.insert(0, os.path.join(ROOT, 'tools'))
    import aybank
    text, jids, size, count, njing, _j = aybank.build(resfile, {n: i for i, (n, _d, _r) in enumerate(sounds, 1)},
                                                      {n: (fn, r) for (n, _d, r), fn in zip(sounds, files)})
    with open(os.path.join(OUT, 'obj', 'ay_sfx.inc'), 'w', newline='\n') as f:
        f.write(text)
    with open(os.path.join(OUT, 'obj', 'sfx_ids.inc'), 'a', newline='\n') as f:
        f.write('; jingles (res/sfx/jingles.csv)\n' + jids)
    print('AY bank   %d effects, %d jingles, %d bytes' % (count, njing, size))
    return sector


def main():
    for sub in ('obj', 'lst'):
        os.makedirs(os.path.join(OUT, sub), exist_ok=True)
    order, N = diskmap()
    trd = Trd()

    # 1. kernel first: it exports the API (kernel_api.inc) the programs include
    api = os.path.join(OUT, 'obj', 'kernel_api.inc')
    kbin, ksym = assemble('kernel', 'kernel.asm', 25000, 29300 - 25000, extra=['--exp=' + api])
    print('kernel    %5d bytes, %d exported symbols' % (ksym['KERNEL_END'] - 25000, sum(1 for _ in open(api))))

    # 2. the General Sound effects go first on the disk: gsload.asm needs to know where they are
    sector = sound_bank(trd, MAP_BASE + BOOT_SECTORS)

    # the music bank (author's tunes + our AY effect player): the game needs its entry points
    mbin, msym = assemble('music', 'sndbank.asm', 0xC000, 0x4000)
    with open(os.path.join(OUT, 'obj', 'snd_bank.inc'), 'w', newline='\n') as f:
        f.write('; generated by build.py: entries of the sound bank (sndbank.asm)\nSNDTICK EQU %d\nJTUNE   EQU %d\nJNGPTR  EQU %d\n' % (msym['SNDTICK'], msym['JTUNE'], msym['SLJ']))
    print('music     %5d bytes, %d free in the page' % (msym['SNDBANK_END'] - 0xC000, 0x10000 - msym['SNDBANK_END']))

    # 3. contents of every block
    blocks = []                                   # (name, load address, data)
    for name in order:
        if name not in BLOCKS:
            die('disk.inc has D_%s but build.py does not know what to put there' % name)
        spec = BLOCKS[name]
        org = spec[2]
        if spec[0] == 'res':
            data = open(resfile(spec[1]), 'rb').read()
            data = data[:LENGTH.get(name, len(data))]
            if name.startswith('CUT'):            # skipping a cutscene: fire (Space, 0, the joystick) through the kernel's INJOY
                key = bytes([0x3E, 0x7F, 0xDB, 0xFE, 0x1F])             # LD A,#7F: IN A,(#FE): RRA
                if data.count(key) != 1:
                    die('%s: the key check is not where it was' % spec[1])
                injoy = ksym['INJOY']
                data = data.replace(key, bytes([0xCD, injoy & 255, injoy >> 8, 0x1F, 0]))   # CALL INJOY: RRA: NOP
        elif name == 'KERNEL':
            data = kbin[:ksym['KERNEL_END'] - org]
        elif name == 'MUSIC':
            data = mbin[:msym['SNDBANK_END'] - org]
        else:
            size = N[name if name in N and not name.startswith('LEVEL') else 'LEVELPRG'] * 256
            if name == 'INTRO':
                intro_parts()
            data, sym = assemble(name.lower(), spec[1], org, size, spec[3])
            if name == 'GSLOAD':
                if sym['GSLOAD_END'] > org + size:
                    die('gsload.asm does not fit into N_GSLOAD sectors')
                data = data[:sym['GSLOAD_END'] - org]
            if 'LEVELE' in sym and 'LENGHT' in sym:   # programs with a level map
                limit = min(sym.get('FIREGFX', sym['LEVELE']), 39000)    # 39000 = DSK_SCRBUF, the screen scratch area
                if sym.get('UNDO', 0) > limit:
                    die('%s: code (ends at %d) runs into the data at %d' % (name, sym['UNDO'], limit))
                end = sym['LEVELE'] + (sym['HEIGHT'] + 1) * (sym['LENGHT'] + 1)
                if end > org + size and name != 'ENDING':
                    die('%s: level map ends at %d, block is loaded only up to %d' % (name, end, org + size))
                if 'UNDO' in sym and VERBOSE:
                    print('%-9s code %5d..%5d  (%d bytes free)' % (name, org, sym['UNDO'], limit - sym['UNDO']))
        if org + len(data) > 0x10000:
            die('%s: %d bytes at %d run past #FFFF' % (name, len(data), org))
        blocks.append((name, org, data))

    # 4. pack, place one after another, write the driver's table
    table = []
    raw_total = disk_total = 0
    for name, org, data in blocks:
        ulen = len(data)
        body, delta, pad = pack(org, data)
        nsec = (len(body) + 255) // 256
        ts = (sector // 16) << 8 | sector % 16
        trd.put(name.lower(), 'C', org, len(body), ts, body, nsec, catalog=False)
        table.append(entry(sector, body, delta, ulen, pad, '%2d %-9s %s' % (len(table), name, 'ZX0' if delta else 'stored')))
        if name in ('LOADING26', 'GSLOAD', 'INTRO') and not delta and ulen % 256:
            die('%s must be packed or a whole number of sectors: the boot loader sits in the sector buffer' % name)
        raw_total += (ulen + 255) // 256
        disk_total += nsec
        sector += nsec
    with open(os.path.join(OUT, 'obj', 'disk_table.inc'), 'w', newline='\n') as f:
        f.write('; generated by build.py: sector from the start of the map, sectors, delta (0 = stored), length, padding\n' + '\n'.join(table) + '\n')

    # 5. boot: disk driver (with the table) + loader
    bbin, bsym = assemble('boot', 'boot.asm', bsym_org(), 0x400)
    blen = bsym['BOOT_END'] - bsym['DISKIO']
    if blen > BOOT_SECTORS * 256:
        die('driver + loader do not fit into BOOT_SECTORS sectors')
    prog, body = basic_boot(bsym['BOOT'], bsym['DISKIO'], (blen + 255) // 256)
    if len(body) > 256:
        die('the BASIC part must fit one sector')
    ts = lambda n: (n // 16) << 8 | n % 16
    trd.put('boot', 'B', len(prog), len(prog), ts(MONO_START), body, catalog=False)
    trd.put('diskio', 'C', bsym['DISKIO'], blen, ts(MAP_BASE), bbin[:blen], BOOT_SECTORS, catalog=False)
    # The catalogue shows the monoblock: "Prince" covers the first 255 sectors (TR-DOS loads
    # only the BASIC part of it), the rest goes on in Prince.0, Prince.1, ... right behind it.
    total = sector - MONO_START
    trd.files.append((NAME, 'B', len(prog), len(prog), min(total, 255), ts(MONO_START)))
    for i, first in enumerate(range(255, total, 255)):
        n = min(255, total - first)
        trd.files.append((NAME, str(i), 0, (n * 256) & 0xFFFF, n, ts(MONO_START + first)))

    img = trd.finish('PRINCE')
    open(IMAGE, 'wb').write(img)
    print('written %s  (%d blocks, %d sectors of data%s, %d of 2560 sectors used)' % (
        os.path.relpath(IMAGE, ROOT), len(blocks), disk_total,
        '' if RAW else ', %d unpacked' % raw_total, len(trd.used)))


def bsym_org():
    for l in open(os.path.join(SRC, 'disk.inc')):
        m = re.match(r'^DISKIO\s+EQU\s+#([0-9A-Fa-f]+)', l)
        if m:
            return int(m.group(1), 16)
    die('disk.inc: DISKIO not found')


if __name__ == '__main__':
    main()
