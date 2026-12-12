"""AY effects bank: res/sfx/ay.csv -> the data the player in src/sndbank.asm plays.

Every effect becomes a list of frames (1/50 s), each a full set of the AY registers the
effect owns, then is stored as changes only:

  header  mixer bits owned (R7), slot (0..2 = channel A..C, 3 = the whole chip), registers owned (word, bit n = register n)
  frame   B0: #7F = end;  #80+n = this frame and n more without changes;
          otherwise bits 0..5 = which of R8..R13 follow, bit 6 = a mask byte for R0..R7 follows
          then the changed values, R0..R7 first, then R8..R13
"""
import csv, os, sys
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import digi2ay

P4VOL = [0, 3, 6, 8, 10, 11, 12, 13, 15]


def from_digi(path, rate, mode, ch=2):
    x = (np.frombuffer(open(path, 'rb').read(), dtype=np.uint8).astype(np.float64) - 128) / 128
    frames = []
    for fr in digi2ay.analyse(x, rate, mode):
        r = {}
        if mode == '1ch':                       # everything on one channel
            tone, noise = bool(fr['tone'] and fr['ta']), bool(fr['noise'] and fr['np'])
            r[2 * ch], r[2 * ch + 1] = fr['ta'] & 255, fr['ta'] >> 8
            if noise: r[6] = fr['np']
            r[8 + ch] = fr['va'] if (tone or noise) else 0
            r[7] = (0 if tone else 1 << ch) | (0 if noise else 8 << ch)
        else:                                   # A, B = tones, C = noise
            r[0], r[1], r[8] = fr['ta'] & 255, fr['ta'] >> 8, fr['va'] if fr['ta'] else 0
            r[2], r[3], r[9] = fr['tb'] & 255, fr['tb'] >> 8, fr['vb'] if fr['tb'] else 0
            r[6], r[10] = fr['np'] or 1, fr['vc'] if fr['np'] else 0
            r[7] = (0 if (fr['ta'] and fr['va']) else 1) | (0 if (fr['tb'] and fr['vb']) else 2) | 4 | 8 | 16 | (0 if (fr['np'] and fr['vc']) else 32)
        frames.append(r)
    if mode == '1ch':
        return frames, (1 << ch) | (8 << ch), ch
    return frames, 0x3F, 3


def from_plus4(path, num, ch=1, dvol=0):
    rows = [row for row in csv.DictReader(open(path, encoding='utf-8-sig')) if int(row['sound']) == num]
    one = not any(row['v1_on'] == '1' for row in rows)          # only voice 2: fits one channel
    frames = []
    for row in rows:
        v = P4VOL[min(int(row['vol']), 8)]
        v = max(0, v + dvol) if v else 0
        p1, p2 = int(row['ay_period_v1']) & 4095, int(row['ay_period_v2']) & 4095
        v1, v2, nz = row['v1_on'] == '1', row['v2_on'] == '1', row['noise'] == '1'
        if one:
            r = {2 * ch: p2 & 255, 2 * ch + 1: p2 >> 8, 8 + ch: v if (v2 or nz) else 0,
                 7: (0 if v2 else 1 << ch) | (0 if nz else 8 << ch)}
            if nz: r[6] = min(31, max(1, p2))
        else:
            r = {0: p1 & 255, 1: p1 >> 8, 8: v if v1 else 0, 2: p2 & 255, 3: p2 >> 8, 9: v if (v2 or nz) else 0,
                 7: (0 if v1 else 1) | (0 if v2 else 2) | 8 | (0 if nz else 16)}
            if nz: r[6] = min(31, max(1, p2))
        frames.append(r)
    if one:
        return frames, (1 << ch) | (8 << ch), ch
    return frames, 0x1B, 3


def from_speaker(path, ch=0, vol=13):
    """PC speaker tune: notes 'frequency, milliseconds' -> one tone channel"""
    frames = []; t = 0.0
    for row in csv.DictReader(open(path, encoding='utf-8-sig')):
        t0 = t; t += float(row['dur_ms']) / 1000
        n = round(t * 50) - round(t0 * 50)
        try:
            f = float(row['freq_hz'])
        except ValueError:
            f = 0
        if f < 30 or f > 20000:
            r = {2 * ch: 0, 2 * ch + 1: 0, 8 + ch: 0, 7: (1 << ch) | (8 << ch)}
        else:
            p = digi2ay.tone_period(f)
            r = {2 * ch: p & 255, 2 * ch + 1: p >> 8, 8 + ch: vol, 7: 8 << ch}
        frames += [r] * n
    while len(frames) > 1 and not frames[-1][8 + ch]:
        frames.pop()
    return frames, (1 << ch) | (8 << ch), ch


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
    return frames, 0x3F, 3


def encode(frames, ownmix, slot):
    regs = sorted({r for f in frames for r in f})
    assert 13 not in regs, 'R13 would restart the envelope every frame'
    ownreg = sum(1 << r for r in regs)
    out = bytearray([ownmix, slot, ownreg & 255, ownreg >> 8])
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
    """ids: {NAME: effect number}, rates: {NAME: (sample file, rate)} -> asm text, jingle ids text, size, counts"""
    CH = {'A': 0, 'B': 1, 'C': 2}
    data = {}
    for l in open(resfile('sfx/ay.csv'), encoding='utf-8'):
        if not l.strip() or l.startswith('#'): continue
        name, spec, chan = [x.strip() for x in l.split(',')]
        kind, _, arg = spec.partition(':')
        ch = CH[chan]
        if kind in ('d1', 'd3'):
            fn, rate = rates[name]
            if arg:
                fn, rate = next((f, r) for f, r in rates.values() if f == arg)
            res = from_digi(resfile('sfx/' + fn), rate, '1ch' if kind == 'd1' else '3ch', ch)
        elif kind == 'p4':
            res = from_plus4(resfile('sfx/ay/plus4_frames.csv'), int(arg), ch)
        elif kind == 'psg':
            res = from_psg(resfile('sfx/ay/' + arg))
        else:
            raise SystemExit('ay.csv: unknown source ' + spec)
        if name not in ids: raise SystemExit('ay.csv: %s is not in sfx.csv' % name)
        data[name] = (encode(*res), len(res[0]), spec + (' on ' + chan if res[2] < 3 else ' (whole chip)'))
    jing = []
    for l in open(resfile('sfx/jingles.csv'), encoding='utf-8'):
        if not l.strip() or l.startswith('#'): continue
        name, spec, dvol = [x.strip() for x in l.split(',')]
        kind, _, arg = spec.partition(':')
        if kind == 'p4':
            res = from_plus4(resfile('sfx/ay/plus4_frames.csv'), int(arg), 1, int(dvol))
        elif kind == 'spk':
            res = from_speaker(resfile('sfx/ay/' + arg), 0, 13 + int(dvol))
        else:
            raise SystemExit('jingles.csv: unknown source ' + spec)
        jing.append((name, encode(*res), len(res[0]), spec))
    o = ['; generated by build.py (tools/aybank.py) from res/sfx/ay.csv and jingles.csv', 'AYSFX_TAB']
    for name, num in sorted(ids.items(), key=lambda kv: kv[1]):
        o.append('        DEFW    %s' % ('AYS_' + name if name in data else '0') + '    ; %2d' % num)
    o.append('AYJNG_TAB')
    for name, enc, nfr, spec in jing:
        o.append('        DEFW    AYJ_' + name)
    def dump(label, enc, note):
        o.append('%s    ; %s, %d bytes' % (label, note, len(enc)))
        for k in range(0, len(enc), 16):
            o.append('        DEFB    ' + ','.join('#%02X' % b for b in enc[k:k + 16]))
    for name, (enc, nfr, spec) in data.items():
        dump('AYS_' + name, enc, '%s, %d frames' % (spec, nfr))
    for name, enc, nfr, spec in jing:
        dump('AYJ_' + name, enc, '%s, %.1f s' % (spec, nfr / 50))
    jids = ''.join('J_%-20s EQU %d\n' % (name, i) for i, (name, *_r) in enumerate(jing, 1))
    size = sum(len(e) for e, _n, _s in data.values()) + sum(len(e) for _n, e, _f, _s in jing)
    return '\n'.join(o) + '\n', jids, size, len(data), len(jing), [(n, len(e), f / 50) for n, e, f, _s in jing]
