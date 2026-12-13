"""Every level of the MGT +D version in MAME, one after another (tests/plusd/levels.lua).

    python tests/plusd/run_levels.py [gdos] [unidos] [--skip] [--idle | --password]

The disk boots, a game starts, and each level is left through its own exit a few seconds
after it starts: every cutscene, loading screen and level load runs, then the ending.
--skip: SPACE is pressed after each exit, so the cutscenes are skipped (they return by
another way: the third one with interrupts off). Without it they play to the end.
--idle: no game; nothing is pressed, the intro runs the demo, and the test ends when the
demo gives way to the intro.
--password: levels 2..12 one by one, each started with its password (tools/password.py)
from the menu (which plays the cutscene before levels 2, 4, 6, 8, 12 itself), then one
exit into the next level.
Fails on a HALT with interrupts off (a hang) or a program that never ends.
env MAME, POP_DISK as in run_mame.py; build/obj/*.bin/*.sym must be those of the disk.
"""
import os
import re
import shutil
import subprocess
import sys
import tempfile
import threading
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
MAME = Path(os.environ.get('MAME', r'D:\Emulators\MAME'))
HERE = Path(__file__).resolve().parent
DISK = Path(os.environ.get('POP_DISK', ROOT / 'build' / 'prince.mgt'))
OBJ = ROOT / 'build' / 'obj'
sys.path.insert(0, str(ROOT / 'tools'))
import password                   # noqa: E402

LOCK = threading.Lock()


def sym(name):
    s = {}
    for line in open(OBJ / (name + '.sym')):
        m = re.match(r'(\w+): EQU 0x([0-9A-F]+)', line)
        if m:
            s[m.group(1)] = int(m.group(2), 16)
    return s


def progs():
    out = []
    for name in ['menu', 'demo', 'ending'] + ['level%d' % n for n in range(1, 14)]:
        s = sym(name) if name.startswith('level') else {}
        out.append('%s 29300 %d %d %s' % (name, s.get('REXIT', 0), s.get('STACK', 0), (OBJ / (name + '.bin')).as_posix()))
    out.append('intro 26000 0 0 %s' % (OBJ / 'intro.bin').as_posix())
    return ';'.join(out)


def run(bios, skip=False, idle=False, level=0):
    tag = ('levels_idle' if idle else 'levels') + ('_skip' if skip else '') + ('_pw%d' % level if level else '')
    work = Path(tempfile.gettempdir()) / f'mame_pop_{bios}_{tag}.mgt'
    shutil.copy(DISK, work)
    out = Path(tempfile.gettempdir()) / f'mame_pop_{bios}_{tag}.txt'
    if out.exists():
        out.unlink()
    snaps = HERE / 'out' / bios / tag
    shutil.rmtree(snaps, ignore_errors=True)
    env = dict(os.environ, PL_PROGS=progs(), PL_OUT=str(out), PL_SKIP='1' if skip else '0',
               PL_IDLE='1' if idle else '0', PL_LIMIT='300' if idle else '120',
               PL_PASS=password.password(level) if level else '', PL_WAITK=str(sym('menu')['WAITK']),
               PL_SCREEN=str(sym('menu')['SCREEN']))
    cmd = [str(MAME / 'mame.exe'), 'spec128', '-exp', f'plusd,bios={bios}', '-flop1', str(work),
           '-video', 'none', '-sound', 'none', '-nothrottle', '-skip_gameinfo', '-seconds_to_run', '1500',
           '-script', str(HERE / 'levels.lua'), '-snapshot_directory', str(snaps),
           '-rompath', str(MAME / 'roms')]
    subprocess.run(cmd, cwd=MAME, env=env, capture_output=True, text=True)
    text = out.read_text() if out.exists() else 'no report\n'
    if level:
        ok = text.rstrip().endswith('END') and f'in level{level}\n' in text and f'in level{level + 1}\n' in text
    elif idle:
        ok = text.rstrip().endswith('END') and 'in demo' in text
    else:
        ok = text.rstrip().endswith('END') and len(set(re.findall(r'in (level\d+|ending)', text))) == 14
    with LOCK:
        print(f'--- {bios} {tag}: {"ok" if ok else "FAILED"} (snapshots: {snaps.relative_to(ROOT).as_posix()}/)\n{text}', end='')
    return ok


if __name__ == '__main__':
    dos = [a for a in sys.argv[1:] if not a.startswith('--')] or ['gdos', 'unidos']
    skip, idle = '--skip' in sys.argv, '--idle' in sys.argv
    if '--password' in sys.argv:
        jobs = [(b, n) for b in dos for n in range(2, 13)]
        with ThreadPoolExecutor(4) as pool:
            results = list(pool.map(lambda j: run(j[0], skip, level=j[1]), jobs))
    else:
        results = [run(b, skip, idle) for b in dos]
    print('ALL OK' if all(results) else 'FAILED')
    sys.exit(0 if all(results) else 1)
