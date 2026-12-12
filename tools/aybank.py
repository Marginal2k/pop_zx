"""AY effects bank: res/sfx/ay.csv -> the data the player in src/sndbank.asm plays.

Every effect becomes a list of frames (1/50 s), each a full set of the AY registers the
effect owns, then is stored as changes only:

  header  mixer bits owned (R7), 0, registers owned (word, bit n = register n)
  frame   B0: #7F = end;  #80+n = this frame and n more without changes;
          otherwise bits 0..5 = which of R8..R13 follow, bit 6 = a mask byte for R0..R7 follows
          then the changed values, R0..R7 first, then R8..R13
"""
import csv, os, sys
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import digi2ay

P4VOL = [0, 3, 6, 8, 10, 11, 12, 13, 15]


def from_digi(path, rate, mode):
    x = (np.frombuffer(open(path, 'rb').read(), dtype=np.uint8).astype(np.float64) - 128) / 128
    frames = []
    for fr in digi2ay.analyse(x, rate, mode):
        r = {}
        if mode == '1ch':                       # everything on channel C
            tone, noise = bool(fr['tone'] and fr['ta']), bool(fr['noise'] and fr['np'])
            r[4], r[5] = fr['ta'] & 255, fr['ta'] >> 8
            r[6] = fr['np'] or 1
            r[10] = fr['va'] if (tone or noise) else 0
            r[7] = (0 if tone else 4) | (0 if noise else 32)
        else:                                   # A, B = tones, C = noise
            r[0], r[1], r[8] = fr['ta'] & 255, fr['ta'] >> 8, fr['va'] if fr['ta'] else 0
            r[2], r[3], r[9] = fr['tb'] & 255, fr['tb'] >> 8, fr['vb'] if fr['tb'] else 0
            r[6], r[10] = fr['np'] or 1, fr['vc'] if fr['np'] else 0
            r[7] = (0 if (fr['ta'] and fr['va']) else 1) | (0 if (fr['tb'] and fr['vb']) else 2) | 4 | 8 | 16 | (0 if (fr['np'] and fr['vc']) else 32)
        frames.append(r)
    return frames, (0x24 if mode == '1ch' else 0x3F)


def from_plus4(path, num):
    frames = []
    for row in csv.DictReader(open(path, encoding='utf-8-sig')):
        if int(row['sound']) != num:
            continue
        v = P4VOL[min(int(row['vol']), 8)]
        p1, p2 = int(row['ay_period_v1']) & 4095, int(row['ay_period_v2']) & 4095
        v1, v2, nz = row['v1_on'] == '1', row['v2_on'] == '1', row['noise'] == '1'
        r = {0: p1 & 255, 1: p1 >> 8, 8: v if v1 else 0, 2: p2 & 255, 3: p2 >> 8, 9: v if (v2 or nz) else 0,
             6: min(31, max(1, p2)), 7: (0 if v1 else 1) | (0 if v2 else 2) | 8 | (0 if nz else 16)}
        frames.append(r)
    return frames, 0x1B


def from_psg(path):
    b = open(path, 'rb').read()
    assert b[:4] == b'PSG\x1a'
    state = {}; frames = []; i = 16; started = False
    while i < len(b):
        c = b[i]
        if c == 0xFF:
            if started: frames.append(dict(state))
            started = True; i += 1
        elif c == 0xFE:
            for _ in range(b[i + 1] * 4): frames.append(dict(state))
            i += 2
        elif c == 0xFD:
            break
        else:
            state[c] = b[i + 1]; i += 2
    if started: frames.append(dict(state))
    while len(frames) > 1 and not any(frames[-1].get(r, 0) & 15 for r in (8, 9, 10)):
        frames.pop()
    for f in frames:
        f.setdefault(7, 0x3F)
    return frames, 0x3F


def encode(frames, ownmix):
    regs = sorted({r for f in frames for r in f})
    assert 13 not in regs, 'R13 would restart the envelope every frame'
    ownreg = sum(1 << r for r in regs)
    out = bytearray([ownmix, 0, ownreg & 255, ownreg >> 8])
    prev = {}; idle = 0
    def flush():
        nonlocal idle
        while idle:
            n = min(idle, 128); out.append(0x80 | (n - 1)); idle -= n
    for f in frames:
        ch = [r for r in regs if f.get(r, 0) != prev.get(r)]
        if not ch:
            idle += 1; continue
        flush()
        m1 = sum(1 << r for r in ch if r < 8); m2 = sum(1 << (r - 8) for r in ch if r >= 8)
        b0 = m2 | (0x40 if m1 else 0)
        assert b0 != 0x7F
        out.append(b0)
        if m1: out.append(m1)
        out += bytes(f.get(r, 0) for r in ch)
        for r in regs: prev[r] = f.get(r, 0)
    flush()
    out.append(0x7F)
    return bytes(out)


def build(resfile, ids, rates):
    """ids: {NAME: effect number}, rates: {NAME: (sample file, rate)} -> asm text, report lines"""
    data = {}
    for l in open(resfile('sfx/ay.csv'), encoding='utf-8'):
        if not l.strip() or l.startswith('#'): continue
        name, spec = [x.strip() for x in l.split(',')]
        kind, _, arg = spec.partition(':')
        if kind in ('d1', 'd3'):
            fn, rate = rates[name]
            if arg:
                fn, rate = next((f, r) for f, r in rates.values() if f == arg)
            frames, own = from_digi(resfile('sfx/' + fn), rate, '1ch' if kind == 'd1' else '3ch')
        elif kind == 'p4':
            frames, own = from_plus4(resfile('sfx/ay/plus4_frames.csv'), int(arg))
        elif kind == 'psg':
            frames, own = from_psg(resfile('sfx/ay/' + arg))
        else:
            raise SystemExit('ay.csv: unknown source ' + spec)
        data[name] = (encode(frames, own), len(frames), spec)
    o = ['; generated by build.py (tools/aybank.py) from res/sfx/ay.csv', 'AYSFX_TAB']
    for name, num in sorted(ids.items(), key=lambda kv: kv[1]):
        o.append('        DEFW    %s' % ('AYS_' + name if name in data else '0') + '    ; %2d' % num)
    for name, (enc, nfr, spec) in data.items():
        if name not in ids: raise SystemExit('ay.csv: %s is not in sfx.csv' % name)
        o.append('AYS_%s    ; %s, %d frames, %d bytes' % (name, spec, nfr, len(enc)))
        for k in range(0, len(enc), 16):
            o.append('        DEFB    ' + ','.join('#%02X' % b for b in enc[k:k + 16]))
    return '\n'.join(o) + '\n', sum(len(e) for e, _n, _s in data.values()), len(data)
