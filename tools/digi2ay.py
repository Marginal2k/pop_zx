#!/usr/bin/env python3
"""Digitised effect -> AY effect ("analysis / resynthesis").

A sample cannot be played on the AY as it is without stopping the game, but it can be
described the way the AY makes sound: 50 times a second - how loud, which one or two
pitches stand out, how much of it is noise and how bright that noise is. Playing those
numbers back gives the AY's own rendition of the same sound.

    frames = analyse(samples, rate, mode)      mode: '3ch' or '1ch'
    audio  = render(frames)                    what an AY would output, 44.1 kHz

A frame is a dict: tone periods and volumes of channels A and B, noise period and the
volume of channel C (noise only). In '1ch' mode everything is on channel A: one volume,
tone and/or noise enabled - the classic one-channel effect that can play over music.

Extras the analysis uses:
  * the AY volume scale is logarithmic (about 3 dB a step): volumes are picked from the
    measured table so that loudness follows the sample's envelope;
  * the attack: the first frame of a percussive sound is given full level, because a
    20 ms frame averages the click away otherwise.
"""
import numpy as np

AY_CLOCK = 1773400
FPS = 50
# measured output levels of the AY-3-8910 for volumes 0..15
LEVEL = np.array([0.0, 0.0137, 0.0205, 0.0291, 0.0423, 0.0618, 0.0847, 0.1369,
                  0.1691, 0.2647, 0.3527, 0.4499, 0.5704, 0.6873, 0.8482, 1.0])


def vol_for(a):
    """AY volume whose level is closest to amplitude a (0..1), on a log scale"""
    if a <= LEVEL[1] * 0.6:
        return 0
    return int(np.argmin(np.abs(np.log(LEVEL[1:] + 1e-9) - np.log(a)))) + 1


def tone_period(f):
    return int(min(4095, max(1, round(AY_CLOCK / (16 * f)))))


def noise_period(f):
    return int(min(31, max(1, round(AY_CLOCK / (16 * f)))))


def analyse(x, rate, mode='3ch'):
    x = np.asarray(x, dtype=np.float64)
    x = x - np.mean(x)
    hop = rate / FPS
    nfr = max(1, int(np.ceil(len(x) / hop)))
    win = int(hop * 2)                                   # two frames wide, centred on the frame
    nfft = 4096
    freqs = np.fft.rfftfreq(nfft, 1 / rate)
    rms = []
    spec = []
    for i in range(nfr):
        c = int((i + 0.5) * hop)
        seg = x[max(0, c - win // 2):c + win // 2]
        seg = np.pad(seg, (0, max(0, win - len(seg))))
        core = x[int(i * hop):int((i + 1) * hop)]
        rms.append(np.sqrt(np.mean(core ** 2)) if len(core) else 0.0)
        spec.append(np.abs(np.fft.rfft(seg * np.hanning(len(seg)), nfft)))
    rms = np.array(rms)
    peak = rms.max() if rms.max() > 0 else 1.0
    env = rms / peak
    frames = []
    for i in range(nfr):
        s = spec[i].copy()
        s[freqs < 70] = 0
        total = np.sum(s ** 2) + 1e-12
        # up to two spectral peaks, each taken with its neighbourhood
        peaks = []
        work = s.copy()
        for _ in range(2):
            k = int(np.argmax(work))
            if work[k] <= 0:
                break
            lo, hi = max(0, k - 6), min(len(work), k + 7)
            e = np.sum(s[lo:hi] ** 2) / total
            f = float(np.sum(freqs[lo:hi] * s[lo:hi] ** 2) / (np.sum(s[lo:hi] ** 2) + 1e-12))
            peaks.append((f, e))
            work[max(0, k - 12):min(len(work), k + 13)] = 0
        tonal = sum(e for f, e in peaks)
        resid = max(0.0, 1.0 - tonal)
        centroid = float(np.sum(freqs * s ** 2) / total)
        a = float(env[i])
        fr = dict(ta=0, va=0, tb=0, vb=0, np=0, vc=0, tone=False, noise=False)
        if a > 0:
            if mode == '3ch':
                amp = [a * np.sqrt(e) for f, e in peaks]
                if peaks and peaks[0][1] > 0.12:
                    fr['ta'], fr['va'] = tone_period(peaks[0][0]), vol_for(amp[0])
                if len(peaks) > 1 and peaks[1][1] > 0.10:
                    fr['tb'], fr['vb'] = tone_period(peaks[1][0]), vol_for(amp[1])
                if resid > 0.25:
                    fr['np'], fr['vc'] = noise_period(max(centroid, 300) * 2), vol_for(a * np.sqrt(resid))
            else:
                fr['va'] = vol_for(a)
                fr['tone'] = bool(peaks and tonal > 0.45)
                fr['noise'] = resid > 0.35 or not fr['tone']
                if fr['tone']:
                    fr['ta'] = tone_period(peaks[0][0])
                if fr['noise']:
                    fr['np'] = noise_period(max(centroid, 300) * 2)
        frames.append(fr)
    # the attack: a percussive start must not be averaged away
    if len(frames) > 1 and env[0] < 0.7 and env[:3].max() > 0.7 and np.argmax(env[:3]) <= 1:
        k = int(np.argmax(env[:3]))
        for key in ('va', 'vb', 'vc'):
            if frames[k][key]:
                frames[0][key] = max(frames[0][key], frames[k][key])
        for key in ('ta', 'tb', 'np', 'tone', 'noise'):
            if not frames[0][key]:
                frames[0][key] = frames[k][key]
    # trim silent tail
    while len(frames) > 1 and not (frames[-1]['va'] or frames[-1]['vb'] or frames[-1]['vc']):
        frames.pop()
    return frames


_NOISE = None


def _noise_bits(n):
    """the AY's 17-bit noise generator, one output bit per shift"""
    global _NOISE
    if _NOISE is None or len(_NOISE) < n:
        m = max(n, 1 << 17)
        out = np.empty(m, dtype=np.int8)
        l = 1
        for i in range(m):
            out[i] = l & 1
            l = (l >> 1) | (((l ^ (l >> 3)) & 1) << 16)
        _NOISE = out
    return _NOISE


def render(frames, mode='3ch', rate=44100):
    spf = rate // FPS
    n = len(frames) * spf
    out = np.zeros(n)
    ph = np.zeros(3)
    nph = 0.0
    bits = _noise_bits(1 << 17)
    t = np.arange(spf)
    for i, fr in enumerate(frames):
        y = np.zeros(spf)
        # noise sequence for this frame
        nb = None
        if fr['np']:
            step = AY_CLOCK / (16 * fr['np']) / rate
            idx = (nph + step * t).astype(np.int64) % len(bits)
            nph = (nph + step * spf) % len(bits)
            nb = bits[idx]
        def sq(ch, period):
            step = AY_CLOCK / (16 * period) / rate
            p = ph[ch] + step * t
            ph[ch] = (ph[ch] + step * spf) % 1.0
            return ((p % 1.0) < 0.5).astype(np.float64)
        if mode == '3ch':
            if fr['va'] and fr['ta']:
                y += LEVEL[fr['va']] * sq(0, fr['ta'])
            if fr['vb'] and fr['tb']:
                y += LEVEL[fr['vb']] * sq(1, fr['tb'])
            if fr['vc'] and nb is not None:
                y += LEVEL[fr['vc']] * nb
        else:
            if fr['va']:
                g = np.ones(spf)
                if fr['tone'] and fr['ta']:
                    g = g * sq(0, fr['ta'])
                if fr['noise'] and nb is not None:
                    g = g * nb
                y += LEVEL[fr['va']] * g
        out[i * spf:(i + 1) * spf] = y
    # the output of the chip is unipolar; a speaker hears it without the DC part
    if n:
        k = np.exp(-2 * np.pi * 20 / rate)
        dc = 0.0
        y2 = np.empty(n)
        for j in range(n):
            dc = k * dc + (1 - k) * out[j]
            y2[j] = out[j] - dc
        out = y2
    return out, rate


def render_regs(frames, rate=44100):
    """frames: 14 AY registers per 1/50 s -> samples (mono). Envelopes are not modelled."""
    spf = rate // FPS
    n = len(frames) * spf
    out = np.zeros(n)
    ph = np.zeros(3); nph = 0.0
    bits = _noise_bits(1 << 17)
    t = np.arange(spf)
    for i, r in enumerate(frames):
        y = np.zeros(spf)
        npd = max(1, r[6] & 31)
        step = AY_CLOCK / (16 * npd) / rate
        nb = bits[(nph + step * t).astype(np.int64) % len(bits)]
        nph = (nph + step * spf) % len(bits)
        for ch in range(3):
            v = r[8 + ch] & 15
            if not v:
                continue
            ton, non = not (r[7] >> ch) & 1, not (r[7] >> (3 + ch)) & 1
            g = np.ones(spf)
            if ton:
                per = max(1, r[2 * ch] | (r[2 * ch + 1] & 15) << 8)
                st = AY_CLOCK / (16 * per) / rate
                p = ph[ch] + st * t
                ph[ch] = (ph[ch] + st * spf) % 1.0
                g = g * ((p % 1.0) < 0.5)
            if non:
                g = g * nb
            if ton or non:
                y += LEVEL[v] * g
        out[i * spf:(i + 1) * spf] = y
    if n:                                           # remove the DC part
        k = np.exp(-2 * np.pi * 20 / rate)
        dc = 0.0
        y2 = np.empty(n)
        for j in range(n):
            dc = k * dc + (1 - k) * out[j]
            y2[j] = out[j] - dc
        out = y2
    return out, rate


if __name__ == '__main__':
    import sys
    x = (np.frombuffer(open(sys.argv[1], 'rb').read(), dtype=np.uint8).astype(np.float64) - 128) / 128
    for fr in analyse(x, int(sys.argv[2]), sys.argv[3] if len(sys.argv) > 3 else '3ch'):
        print(fr)
