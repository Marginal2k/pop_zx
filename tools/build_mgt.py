#!/usr/bin/env python3
"""Prince of Persia for the MGT +D (128K): build/prince.mgt, in English.

    python tools/build_mgt.py [--raw] [-v]      English (res_en): build/prince.mgt
    python tools/build_mgt.py --ru              Russian (res): build/prince_ru.mgt
    python tools/build_mgt.py --res DIR         other resources: build/prince_<DIR suffix>.mgt

Runs build.py (programs, resources, packing, the TR-DOS disk map) and puts the map into
one MGT file, the monoblock "Prince", with the +D driver (src/plusd/) instead of TR-DOS:

  +SYS 2a, Uni-Dos  the DOS system files (G+DOS and Uni-DOS for the +D), copied from the
                    template disk $POP_MGT_SYS (default: the mgt_disciple kit's
                    work/img/dk-spectrum.mgt); RUN loads the DOS, then "auto"
  auto              10 LOAD d1"Prince"
  Prince            BASIC line 0 RANDOMIZE USR VAL "PEEK 23627+256*PEEK 23628"; the
                    variables hold the boot stub and the +D part of the driver
                    (src/plusd/stub.asm, drv.asm); after the BASIC part, in the same file,
                    the TR-DOS disk map from its sector 0 (the main-memory driver + loader,
                    src/plusd/boot.asm, in place of the TR-DOS one), General Sound bank
                    and all blocks: the same sector numbers as on the TR-DOS disk

No DISCiPLE system: the game needs a 128K, and the DISCiPLE works only with a 48K.
"""
import os
import struct
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, ROOT)
sys.path.insert(0, os.path.join(ROOT, 'tools'))
RUSSIAN = '--ru' in sys.argv
if RUSSIAN:
    sys.argv.remove('--ru')
elif '--res' not in sys.argv:
    sys.argv += ['--res', os.path.join(ROOT, 'res_en')]
sys.argv += ['--out', os.path.join(ROOT, 'build', 'obj', 'mgt_trd_unused.trd')]
import build                                    # noqa: E402  (reads sys.argv)
import mgt                                      # noqa: E402

PLUSD = os.path.join(build.SRC, 'plusd')
NAME = 'Prince'

trds = []
_finish = build.Trd.finish


def finish(self, label):
    trds.append(self)
    return _finish(self, label)


build.Trd.finish = finish
build.main()
trd = trds[-1]
end = max(trd.used) + 1                         # the map: TR-DOS sectors MAP_BASE .. end
stream = bytearray(trd.img[build.MAP_BASE * 256:end * 256])

# the main-memory driver + loader in place of the TR-DOS one (map sectors 0..BOOT_SECTORS-1)
diskio = build.bsym_org()
bbin, bsym = build.assemble('plusd_boot', 'plusd/boot.asm', diskio, 0x400)
blen = bsym['BOOT_END'] - diskio
if blen > build.BOOT_SECTORS * 256:
    build.die('+D driver + loader do not fit into BOOT_SECTORS sectors')
stream[:build.BOOT_SECTORS * 256] = bbin[:blen].ljust(build.BOOT_SECTORS * 256, b'\0')

# the +D part of the driver and the boot stub in the variables of line 0
obj = os.path.join(build.OUT, 'obj')
drv = os.path.join(obj, 'drv.bin')
import subprocess                               # noqa: E402


def sjasm(args):
    r = subprocess.run([build.SJASM, '--nologo', '--msg=war'] + args, capture_output=True, text=True)
    msgs = (r.stdout + r.stderr).strip()
    if msgs:
        print(msgs)
    if r.returncode != 0 or 'error' in msgs.lower():
        build.die('assembling %s failed' % args[-1])


sjasm(['-I' + PLUSD, '-I' + build.SRC, '-DLOADER_LEN=%d' % blen, '-DBOOT=%d' % bsym['BOOT'],
       '--raw=' + drv, '--sym=' + os.path.join(obj, 'drv.sym'), os.path.join(PLUSD, 'drv.asm').replace(os.sep, '/')])
body = b'\xf9\xc0\xb0"\xbe23627+256*\xbe23628"\r'         # RANDOMIZE USR VAL "PEEK ..+256*PEEK .."
line0 = struct.pack('>H', 0) + struct.pack('<H', len(body)) + body
stub = os.path.join(obj, 'stub.bin')
sjasm(['-I' + obj, '-DVARS_ORG=%d' % (23755 + len(line0)), '--raw=' + stub, os.path.join(PLUSD, 'stub.asm').replace(os.sep, '/')])
variables = open(stub, 'rb').read() + b'\x80'
print('+D driver %d bytes at $2000; main-memory driver + loader %d bytes at #%04X' % (
    len(open(drv, 'rb').read()), blen, diskio))


def system_files():
    """+SYS* (G+DOS) and Uni-Dos* from the template disks in $POP_MGT_SYS (os.pathsep
    between them); the step rate of G+DOS at least 12 ms."""
    env = os.environ.get('POP_MGT_SYS')
    if env is None:
        kit = os.path.join(os.path.expanduser('~'), 'Documents', 'GitHub', 'mgt_disciple', 'work', 'img', 'dk-spectrum.mgt')
        env = kit if os.path.exists(kit) else ''
    found = []
    for path in filter(None, env.split(os.pathsep)):
        disk = mgt.MGT(path)
        for f in disk.files():
            name = f['name'].upper()
            if f['type'] != 4 or not name.startswith(('+SYS', 'UNI-DOS')) or \
                    any(r[0].upper() == name for r in found):
                continue
            data = bytearray(disk.file_bytes(f))
            if name.startswith('+SYS') and data[9 + 3] < 12:
                data[9 + 3] = 12
            found.append((f['name'], bytes(data), f['hdr'], f['entry'][210:211]))
    return found


systems = system_files()
image = mgt.MGT(tracks=80)
for name, data, hdr, high in systems:
    image.add(name, 4, data, hdr, extra={210: high})
image.add_basic('auto', mgt.tokenize('10 LOAD d1{0E0000010000}"%s"' % NAME), 10)
image.add_basic(NAME, line0 + variables, 0, len(variables), bytes(stream))
lang = 'ru' if RUSSIAN else os.path.basename(build.RES_ALT).split('_')[-1]
path = os.path.join(build.OUT, 'prince.mgt' if lang == 'en' else 'prince_%s.mgt' % lang)
image.save(path)
size = 9 + len(line0) + len(variables) + len(stream)
print('written %s: "%s" %d bytes (%d sectors)%s' % (
    os.path.relpath(path, ROOT), NAME, size, (size + 509) // 510,
    ', with ' + ', '.join(n for n, *_ in systems) if systems else ', NO system files ($POP_MGT_SYS)'))
