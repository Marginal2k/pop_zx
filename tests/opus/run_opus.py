"""Prince of Persia on the Opus Discovery (tools/build_opus.py) in ZX-M8XXX, through the
opus_discovery harness (OPUS_DISCOVERY, default ~/Documents/GitHub/opus_discovery).

    python tests/opus/run_opus.py [--rom N ...] [--fmt 180k|720k ...] [--play] [--all] [--lang en]

128K, 128 BASIC, LOAD *"m";1;"run". Every DSK_READ is checked when it returns: the
memory at the destination equals the block as built (the bytes right before and after
it unchanged, except the blocks the game loads over a buffer of its own). Then SPACE
skips the intro, and --play goes from the menu into level 1. Screenshots: tests/opus/out/.
"""
import base64, json, os, sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
OD = Path(os.environ.get('OPUS_DISCOVERY', Path.home() / 'Documents' / 'GitHub' / 'opus_discovery'))
sys.path.insert(0, str(OD / 'tools'))
sys.path.insert(0, str(OD / 'tests'))
sys.path.insert(0, str(ROOT))
from zxharness import ZX                         # noqa: E402
from opdtool import OPD                          # noqa: E402
from run_libtest import ROMS                     # noqa: E402
from zx128 import enter_128basic, command_128    # noqa: E402

OUT = Path(__file__).resolve().parent / 'out'
OBJ = ROOT / 'build' / 'obj'
DISKIO = 0x5D68
LANG = '_' + sys.argv[sys.argv.index('--lang') + 1] if '--lang' in sys.argv else ''   # --lang en: prince_en_*.opd


def blocks():
    """[(name, org, data)] as tools/build_opus.py laid them out (build/obj/opus_blocks.json)"""
    j = json.loads((OBJ / 'opus_blocks.json').read_text())
    return [(n, org, bytes.fromhex(h)) for n, org, h in j]


def run(rom, fmt, play):
    o = OPD((ROOT / 'build' / f'prince{LANG}_{fmt}.opd').read_bytes())
    geom = (o.tps, o.sides, o.spt, o.bps)
    bl = blocks()
    ok = True
    with ZX(rom=rom, machine='128k') as zx:
        def ins():
            zx.insert(bytes(o.d), 0, 'prince.opd', geom=geom)
            if fmt == '720k':
                zx.js('window.zxDebug.spectrum.opus.setDriveTracks(0,80), true')
        zx.js('window._exp = %s; true' % json.dumps([base64.b64encode(d).decode() for _, _, d in bl]))
        zx.js('''(() => {
            window._exp = window._exp.map(s => Uint8Array.from(atob(s), c => c.charCodeAt(0)));
            window._rd = []; window._pend = null;
            zxDebug.onAccess({onFetch: (a) => {
                const p = window._pend;
                if (p && a === p.ret) {
                    const e = window._exp[p.de], dst = (p.hl >= 0x4000 && p.hl < 0x5B00) ? p.hl : p.hl;
                    const m = zxDebug.peekBlock(dst, e.length);
                    let bad = -1;
                    for (let i = 0; i < e.length; i++) if (m[i] !== e[i]) { bad = i; break; }
                    window._rd.push([p.de, p.hl, bad, zxDebug.spectrum.totalFrames]);
                    window._pend = null;
                }
                if (a === %d && !zxDebug.spectrum.memory.opusActive) {
                    const r = zxDebug.captureRegisters(), s = zxDebug.peekBlock(r.sp, 2);
                    window._pend = {hl: r.hl, de: r.de, ret: s[0] | s[1] << 8};
                }
            }});
            return 1; })()''' % DISKIO)
        enter_128basic(zx, ins)
        command_128(zx, lambda: zx.type('load *"m";1;"run"', hold=6, gap=6))
        names = [n for n, _, _ in bl]
        seen = set()

        def report():
            nonlocal ok
            for de, hl, bad, fr in zx.js('window._rd.splice(0)'):
                name = names[de] if de < len(names) else '?%d' % de
                good = bad < 0
                ok &= good
                if not good or name not in seen:
                    print('  %-9s -> %5d  %s' % (name, hl, 'ok' if good else 'DIFFERS at +%d' % bad))
                seen.add(name)
        zx.frames(500)
        zx.screenshot(str(OUT / f'{LANG[1:] or "ru"}_{fmt}_r{ROMS.index(rom)}_loading.png'))
        for _ in range(12):
            zx.frames(250)
            report()
            if 'INTRO' in seen:
                break
        zx.frames(400)
        zx.screenshot(str(OUT / f'{LANG[1:] or "ru"}_{fmt}_r{ROMS.index(rom)}_intro.png'))
        zx.key('Space', frames=8)
        zx.frames(600)
        report()
        zx.screenshot(str(OUT / f'{LANG[1:] or "ru"}_{fmt}_r{ROMS.index(rom)}_after_space.png'))
        if play:
            zx.key('KeyP', frames=150)                       # walk right: a new game
            for _ in range(10):
                zx.frames(300)
                report()
            zx.screenshot(str(OUT / f'{LANG[1:] or "ru"}_{fmt}_r{ROMS.index(rom)}_level1.png'))
        if 'INTRO' not in seen:
            print('  the intro was not loaded')
            ok = False
        if '--all' in sys.argv:
            ok &= all_blocks(zx, bl)
    return ok


def all_blocks(zx, bl):
    """every block of the table read by a stub at #5B00 (DSK_READ to its own address), the
    memory compared when it returns; for the screen blocks the 768 attribute bytes too"""
    ok = True
    zx.js('window._pend = null; window._rd = []; true')
    for n, (name, org, data) in enumerate(bl):
        stub = bytes([0xF3, 0x31, 0xA0, 0x61,                    # DI : LD SP,#61A0
                      0xFD, 0x21, 0x3A, 0x5C, 0xED, 0x56,        # LD IY,#5C3A : IM 1
                      0x21, org & 255, org >> 8,                 # LD HL,org
                      0x11, n, 0,                                # LD DE,n
                      0xCD, DISKIO & 255, DISKIO >> 8,           # CALL DSK_READ
                      0xF3, 0x18, 0xFE])                         # DI : JR $
        zx.poke(0x5B00, stub)
        zx.js('zxDebug.setRegisters({pc: 0x5B00}), true')
        done = zx.run_until('zxDebug.captureRegisters().pc === 0x5B14', max_frames=1500, step=5)
        got = zx.peek(org, len(data))
        bad = next((i for i in range(len(data)) if got[i] != data[i]), -1)
        good = done is not None and bad < 0
        ok &= good
        print('  all: %-9s %s' % (name, 'ok' if good else ('no return' if done is None else 'DIFFERS at +%d' % bad)))
    return ok


def main():
    a = sys.argv[1:]
    roms = [ROMS[int(a[i + 1])] for i, x in enumerate(a) if x == '--rom'] or ROMS[1:]
    fmts = [a[i + 1] for i, x in enumerate(a) if x == '--fmt'] or ['180k', '720k']
    OUT.mkdir(parents=True, exist_ok=True)
    fails = 0
    for fmt in fmts:
        for rom in roms:
            print('== %s, ROM %d' % (fmt, ROMS.index(rom)))
            if 'v1.2' in rom:
                print('  (v1.2 predates 128K support - skipped)')
                continue
            good = run(rom, fmt, '--play' in a)
            print('  ->', 'ok' if good else 'FAIL')
            fails += not good
    print('FAILURES:', fails)


if __name__ == '__main__':
    main()
