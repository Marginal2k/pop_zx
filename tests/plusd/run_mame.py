"""The MGT +D version (tools/build_mgt.py) in MAME: spec128 with the +D, G+DOS and Uni-DOS ROMs.

    python tests/plusd/run_mame.py [gdos] [unidos] [--scramble]

env MAME (default D:/Emulators/MAME), MGT_KIT (the mgt_disciple kit: tests/mame_sd.lua),
POP_DISK (default build/prince.mgt; the intro is compared with build/obj/intro.bin, so test
an image right after building it).
On a fresh copy of build/prince.mgt: 128 BASIC, RUN (the DOS, then "auto", then the
monoblock).  The intro's entry (32000) must be fetched with the intro in memory as built
(build/obj/intro.bin); then snapshots of the intro and the menu, and a game started (P,
right) go to tests/plusd/out/<dos>/.
--scramble: the monoblock is written again with gaps first (as a file copier leaves it on
a used disk): the driver takes the sectors from the file's sector map then.
"""
import os
import random
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / 'tools'))
import mgt                        # noqa: E402

MAME = Path(os.environ.get('MAME', r'D:\Emulators\MAME'))
KIT = Path(os.environ.get('MGT_KIT', Path.home() / 'Documents' / 'GitHub' / 'mgt_disciple'))
HERE = Path(__file__).resolve().parent
DISK = Path(os.environ.get('POP_DISK', ROOT / 'build' / 'prince.mgt'))
INTRO = ROOT / 'build' / 'obj' / 'intro.bin'


def run(image, bios, tag, after='', hold=4, seconds=150):
    out = Path(tempfile.gettempdir()) / 'mame_pop_result.txt'
    if out.exists():
        out.unlink()
    env = dict(os.environ, SD_MAIN=str(INTRO), SD_ORG=str(26000), SD_DEV='0', SD_START=str(32000),
               SD_OUT=str(out), SD_AFTER=after, SD_HOLD=str(hold), SD_KEYHOLD='0.15',
               SD_PRESS='CAPS SHIFT;6 ', SD_PRESS_AT='5', SD_KEYS='{ENTER}', SD_KEYS_AT='6',
               SD_KEYS2='RUN{ENTER}', SD_KEYS2_AT='8')
    snaps = HERE / 'out' / bios / tag
    shutil.rmtree(snaps, ignore_errors=True)
    cmd = [str(MAME / 'mame.exe'), 'spec128', '-exp', f'plusd,bios={bios}', '-flop1', str(image),
           '-video', 'none', '-sound', 'none', '-nothrottle', '-skip_gameinfo', '-seconds_to_run', str(seconds),
           '-script', str(KIT / 'tests' / 'mame_sd.lua'), '-snapshot_directory', str(snaps),
           '-rompath', str(MAME / 'roms')]
    r = subprocess.run(cmd, cwd=MAME, env=env, capture_output=True, text=True)
    if out.exists():
        return out.read_text().strip()
    return 'not reached: %s' % (r.stderr.strip().splitlines() or ['?'])[-1]


def scramble(path):
    """Write "Prince" again as a file copier does on a used disk: in allocation order,
    but around sectors another file holds (every fifth free one is left out), so the
    file is not one run of sectors any more."""
    disk = mgt.MGT(str(path))
    f = disk.find('Prince')
    chain = disk.chain(f)
    data = b''.join(bytes(disk.sector(t, s)[:510]) for t, s in chain)      # the whole monoblock
    disk.erase('Prince')
    free = disk.free_sectors()
    pick = [ts for i, ts in enumerate(free) if i % 5 != 4][:len(chain)]
    disk.add('Prince', 1, data, f['hdr'], slot=f['slot'], sectors=pick)
    g = disk.find('Prince')
    assert b''.join(bytes(disk.sector(t, s)[:510]) for t, s in disk.chain(g)) == data
    disk.save(str(path))


def case(bios, scr):
    work = Path(tempfile.gettempdir()) / f'mame_pop_{bios}.mgt'
    shutil.copy(DISK, work)
    if scr:
        scramble(work)
    tag = 'scrambled' if scr else 'boot'
    res = run(work, bios, tag, ';3:SNAP;10:SNAP;25:@SPACE;27:SNAP;29:SNAP;31:SNAP;' + ';'.join(f'{32 + k / 4}:@p ' for k in range(48)) + ';40:SNAP;50:SNAP;60:SNAP', hold=62)
    print(f'{bios:7} {tag:9} {res}  (snapshots: tests/plusd/out/{bios}/{tag}/)')
    return res.startswith('START')


if __name__ == '__main__':
    args = [a for a in sys.argv[1:] if not a.startswith('--')]
    scr = '--scramble' in sys.argv
    results = [case(b, scr) for b in (args or ['gdos', 'unidos'])]
    print('ALL OK' if all(results) else 'FAILED')
    sys.exit(0 if all(results) else 1)
