#!/usr/bin/env python3
"""Builds the listening stand for choosing the AY sound set: sound_stand/ay_stand.html.

One self-contained page: for every game event the reference (PC sample, what the GS
build plays now) and every AY-capable candidate from the packs in sound_src/, each
with a play button and a checkbox; the chosen list is assembled at the bottom.

    python tools/ay_stand.py

Sources (sound_src/, not in git):
  C64   pop_sfx_c64_ay_v0.2   SID effects already converted to AY (wav_ay)
  VIC   pop_vic20_sfx_ay_v0.1 VIC-20 effects converted to AY (wav/*_ay.wav)
  P4    PoP_plus4_sounds_v0.1 Plus/4 TED frame data, rendered here as an AY would play it
  SPK   PoP_PC_sounds_v0.1    PC speaker versions: one voice, tone only
"""
import base64, csv, io, json, os, wave
import numpy as np
import digi2ay

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
SS = os.path.join(ROOT, 'sound_src')
C64 = os.path.join(SS, 'pop_sfx_c64_ay_v0.2', 'pop_sfx_c64_ay_v0.2', 'wav_ay')
VIC = os.path.join(SS, 'pop_vic20_sfx_ay_v0.1', 'pop_vic20_sfx_ay', 'wav')
PC = os.path.join(SS, 'PoP_PC_sounds_v0.1', 'PoP_PC_sounds')
P4 = os.path.join(SS, 'PoP_plus4_sounds_v0.1', 'frames.csv')
SAM = os.path.join(SS, 'SAM_PoP_Vortex_TS_pack_v0.1', 'SAM_PoP_Vortex_TS', 'tools', 'regs')
OUT = os.path.join(ROOT, 'sound_stand', 'ay_stand.html')

AY_CLOCK = 1773400


# ---------------------------------------------------------------- audio helpers
def load_wav(path):
    w = wave.open(path)
    n, sw, rate = w.getnchannels(), w.getsampwidth(), w.getframerate()
    raw = w.readframes(w.getnframes())
    if sw == 1:
        x = (np.frombuffer(raw, dtype=np.uint8).astype(np.float32) - 128) / 128
    else:
        x = np.frombuffer(raw, dtype='<i2').astype(np.float32) / 32768
    if n > 1:
        x = x.reshape(-1, n).mean(axis=1)
    return x, rate


def to_data_uri(x, rate):
    """8-bit mono WAV; long clips at 11 kHz to keep the page small"""
    target = 22050 if len(x) / rate < 6 else 11025
    if rate != target:
        n = int(len(x) * target / rate)
        x = np.interp(np.linspace(0, len(x) - 1, n), np.arange(len(x)), x)
    peak = float(np.max(np.abs(x))) if len(x) else 0
    if peak > 0:
        x = x / peak * 0.9
    b = io.BytesIO()
    w = wave.open(b, 'wb'); w.setnchannels(1); w.setsampwidth(1); w.setframerate(target)
    w.writeframes((np.clip(x, -1, 1) * 127 + 128).astype(np.uint8).tobytes()); w.close()
    return 'data:audio/wav;base64,' + base64.b64encode(b.getvalue()).decode(), len(x) / target


def render_plus4():
    """frames.csv (one row per 1/50 s) -> {sound number: samples}, as an AY would play it:
    voice 1 -> tone A, voice 2 -> tone B or the noise generator (R6 = 1024 - TED register, max 31)."""
    rate = 44100; spf = rate // 50
    vol = [0, 3, 6, 8, 10, 11, 12, 13, 15]
    amp = lambda v: 0 if v == 0 else 2 ** ((v - 15) / 2)
    sounds = {}
    for r in csv.DictReader(open(P4, encoding='utf-8-sig')):
        sounds.setdefault(int(r['sound']), []).append(r)
    out = {}
    for num, frames in sounds.items():
        buf = np.zeros(len(frames) * spf, dtype=np.float32)
        ph = [0.0, 0.0]; lfsr = 1; nph = 0.0; nbit = 1
        for fi, r in enumerate(frames):
            a = amp(vol[min(int(r['vol']), 8)])
            p1 = max(1, int(r['ay_period_v1'])); p2 = max(1, int(r['ay_period_v2']))
            f1 = AY_CLOCK / (16 * p1); f2 = AY_CLOCK / (16 * p2)
            fn = AY_CLOCK / (16 * min(31, p2))
            v1, v2, nz = r['v1_on'] == '1', r['v2_on'] == '1', r['noise'] == '1'
            for s in range(spf):
                y = 0.0
                if v1:
                    ph[0] += f1 / rate
                    y += a if (ph[0] % 1) < 0.5 else -a
                if v2:
                    ph[1] += f2 / rate
                    y += a if (ph[1] % 1) < 0.5 else -a
                if nz:
                    nph += fn / rate
                    while nph >= 1:
                        nph -= 1
                        nbit = (lfsr ^ (lfsr >> 3)) & 1
                        lfsr = (lfsr >> 1) | (nbit << 16)
                    y += a if lfsr & 1 else -a
                buf[fi * spf + s] = y * 0.5
        out[num] = buf
    return out, 44100


def render_sam(num, max_s=60):
    """A SAM Coupe sound (SAA1099 register log, 32 bytes a frame) as two AY chips would play it.
    The SAA -> 2 x AY mapping is the one of the pack's saa2ts.py: SAA channels 0-2 -> chip 1,
    3-5 -> chip 2, one noise generator per chip."""
    import math
    regs = open(os.path.join(SAM, 'sam_pop_song%02d.saa' % num), 'rb').read()
    clk = 1750000.0
    def ay_vol(a):
        return 0 if a <= 0 else max(1, min(15, int(round(15 + 2 * math.log2(a / 15.0)))))
    def freq(r, c):
        return 15625.0 * (1 << ((r[0x10 + c // 2] >> ((c & 1) * 4)) & 7)) / (511.0 - r[8 + c])
    chips = [[], []]
    for i in range(min(len(regs) // 32, max_s * 50)):
        r = regs[i * 32:i * 32 + 32]
        on = r[0x1c] & 1
        for chip in range(2):
            ay = [0] * 14; mix = 0x3f
            for k in range(3):
                c = chip * 3 + k
                p = max(1, min(4095, int(round(clk / (16 * freq(r, c))))))
                ay[k * 2] = p & 255; ay[k * 2 + 1] = p >> 8
                a = max(r[c] & 15, r[c] >> 4) if on else 0
                tn, nz = r[0x14] >> c & 1, r[0x15] >> c & 1
                if a and (tn or nz):
                    ay[8 + k] = ay_vol(a)
                    if tn: mix &= ~(1 << k)
                    if nz: mix &= ~(8 << k)
            nm = (r[0x16] >> (4 * chip)) & 3
            rate = {0: 31250.0, 1: 15625.0, 2: 7812.5}.get(nm) or 2 * freq(r, chip * 3)
            ay[6] = max(1, min(31, int(round(clk / (16 * rate)))))
            ay[7] = mix
            chips[chip].append(ay)
    a, rate = digi2ay.render_regs(chips[0]); b, _ = digi2ay.render_regs(chips[1])
    return (a + b) / 2, rate


# ---------------------------------------------------------------- what goes where
sam = lambda n, name, loop=False: ('SAM', '%02d %s' % (n, name), n, loop)
c64 = lambda n, name: ('C64', 'sfx_%d_%s' % (n, name), os.path.join(C64, 'sfx_%d_%s.wav' % (n, name)))
vic = lambda n, name: ('VIC', '%02d_%s' % (n, name), os.path.join(VIC, '%02d_%s_ay.wav' % (n, name)))
spk = lambda n, name: ('SPK', '%02d_%s' % (n, name), os.path.join(PC, 'speaker', '%02d_%s.wav' % (n, name)))
p4 = lambda n, name: ('P4', '%02d %s' % (n, name), n)
ref = lambda n, name: os.path.join(PC, 'digi', '%02d_%s.wav' % (n, name))

# (key, event, note, reference sample or None, candidates)
EFFECTS = [
    ('step', 'Шаг', 'бег, торможение, крадущийся шаг, приземление после прыжка', ref(23, 'footstep'),
     [c64(22, 'footstep'), vic(1, 'footstep'), p4(1, 'STEP'), spk(23, 'footstep'), sam(5, 'шаг, справа'), sam(6, 'шаг, слева')]),
    ('bump', 'Упор в стену', '', ref(8, 'bumped'),
     [c64(23, 'smack_wall'), p4(4, 'WALL BUMP'), spk(8, 'bumped')]),
    ('grab', 'Зацеп за край', '', ref(9, 'grab'), [spk(9, 'grab')]),
    ('soft_land', 'Мягкое приземление', 'упал на один этаж', ref(17, 'soft_land'),
     [spk(17, 'soft_land'), c64(24, 'splat'), sam(11, 'приземление')]),
    ('hard_land', 'Жёсткое приземление', 'два этажа, минус жизнь', ref(16, 'medium_land'),
     [c64(24, 'splat'), spk(16, 'medium_land'), p4(17, 'DAMAGE')]),
    ('scream', 'Крик при падении', 'падение уже смертельное; тоновых вариантов ни в одном пакете нет', ref(1, 'falling'), []),
    ('death_fall', 'Разбился насмерть', '', ref(0, 'fell_to_death'),
     [spk(0, 'fell_to_death'), c64(24, 'splat')]),
    ('drink', 'Пьёт зелье', '', ref(18, 'drink'),
     [c64(36, 'drink_potion'), p4(15, 'DRINK'), spk(18, 'drink'), vic(12, 'tile_EC')]),
    ('draw', 'Выхватил меч', 'в PC-динамике и на C64 звука нет', ref(19, 'draw_sword'), [vic(11, 'pickup')]),
    ('swing', 'Удар мечом (взмах)', '', ref(11, 'sword_moving'),
     [p4(9, 'FIGHT WOOSH'), vic(7, 'guard_swing')]),
    ('clash', 'Мечи скрестились', 'удар отбит', ref(10, 'sword_vs_sword'),
     [c64(34, 'sword_clash'), p4(12, 'FIGHT SWORD CLANG'), p4(13, 'FIGHT SWORD CL. 2'), spk(10, 'sword_vs_sword')]),
    ('kid_hurt', 'Принц ранен', '', ref(13, 'kid_hurt'),
     [p4(10, 'FIGHT PLAYER HIT'), spk(13, 'kid_hurt'), c64(24, 'splat')]),
    ('guard_hurt', 'Стражник ранен', '', ref(12, 'guard_hurt'),
     [p4(11, 'FIGHT ENEMY HIT'), spk(12, 'guard_hurt'), vic(8, 'sword_hit')]),
    ('button', 'Кнопка нажата', '', ref(3, 'button_pressed'),
     [c64(25, 'pressure_plate'), vic(5, 'pressure_plate'), p4(5, 'FLOOR SWITCH'), spk(3, 'button_pressed'), sam(13, 'кнопка?')]),
    ('gate_up', 'Решётка поднимается', 'повторяется, пока едет', ref(5, 'gate_opening'),
     [c64(29, 'gate_raise'), vic(3, 'gate_tick_a'), p4(7, 'DOOR UP'), spk(5, 'gate_opening'), sam(8, 'решётка вверх', True)]),
    ('gate_down', 'Решётка опускается', 'повторяется, пока едет', ref(4, 'gate_closing'),
     [c64(30, 'gate_lower'), vic(4, 'gate_tick_b'), p4(8, 'DOOR DOWN'), spk(4, 'gate_closing'), sam(7, 'решётка вниз', True)]),
    ('gate_stop', 'Решётка встала', '', ref(7, 'gate_stop'),
     [c64(31, 'gate_slam'), spk(7, 'gate_stop'), spk(6, 'gate_closing_fast'), sam(9, 'удар решётки')]),
    ('loose', 'Плита шатается / отрывается', '', ref(20, 'loose_shake_1'), [vic(9, 'floor_shake')]),
    ('crash', 'Плита разбилась', '', ref(2, 'tile_crashing'),
     [c64(32, 'loose_floor_crash'), vic(2, 'floor_crash'), vic(6, 'floor_crash_2'), p4(3, 'PLANKS CRASH'), spk(2, 'tile_crashing')]),
    ('spikes', 'Шипы выскочили', 'в нашем порте шипы неподвижны: события пока нет', ref(49, 'spikes'),
     [c64(26, 'spikes'), p4(6, 'SPIKES UP'), spk(49, 'spikes')]),
    ('spiked', 'Насадился на шипы', '', ref(48, 'spiked'),
     [c64(33, 'impaled'), p4(16, 'IMPALED'), spk(48, 'spiked')]),
    ('chomper', 'Лезвия сомкнулись', '', ref(47, 'chomper'),
     [c64(38, 'jaws_clash'), vic(13, 'chomper'), p4(14, 'METAL JAWS'), spk(47, 'chomper')]),
    ('chomped', 'Разрублен лезвиями', '', ref(46, 'chomped'), [spk(46, 'chomped'), p4(16, 'IMPALED')]),
    ('exit_open', 'Дверь выхода открывается', '', ref(15, 'leveldoor_sliding'),
     [c64(29, 'gate_raise'), vic(10, 'level_exit'), spk(15, 'leveldoor_sliding'), p4(7, 'DOOR UP'), sam(14, 'дверь выхода', True)]),
    ('exit_shut', 'Дверь выхода закрылась', 'принц ушёл с уровня', ref(14, 'leveldoor_closing'),
     [c64(28, 'exit_slam'), p4(2, 'LEVEL DOOR CLOSE'), spk(14, 'leveldoor_closing'), sam(14, 'дверь выхода', True)]),
    ('skeleton', 'Скелет ожил', 'уровень 3', ref(44, 'skel_alive'), [spk(44, 'skel_alive')]),
    ('mirror', 'Прыжок сквозь зеркало', 'уровень 4', ref(45, 'jump_through_mirror'),
     [c64(37, 'mirror_crack'), spk(45, 'jump_through_mirror')]),
]

OTHER = [
    ('sam_unknown', 'SAM: звуки без опознанного события', 'куда их поставить — на ваш слух', None,
     [sam(2, 'мелодия, в SAM-игре не вызывается'), sam(12, 'периодический звук'), sam(15, 'объект уровня'), sam(16, 'объекты уровня')]),
]

JINGLES = [
    ('j_start', 'Появление на уровне', 'сейчас в игре тишина', None,
     [p4(18, 'LEVEL 1'), spk(25, 'presentation')]),
    ('j_death', 'Гибель', 'сейчас играет авторская мелодия AY', None,
     [p4(21, 'DEATH'), vic(14, 'death'), spk(24, 'death_regular'), spk(28, 'death_in_fight')]),
    ('j_victory', 'Победа над стражником', 'сейчас играет авторская мелодия AY', None,
     [p4(19, 'SUCCESS'), p4(20, 'SUCCESS 2'), spk(37, 'victory'), vic(16, 'tune_F'), sam(3, 'победная фанфара')]),
    ('j_potion', 'Зелье выпито', 'малое / большое', None,
     [spk(33, 'small_potion'), spk(30, 'big_potion'), sam(17, 'лечебное зелье'), sam(4, 'большое зелье')]),
    ('j_levelend', 'Конец уровня', '', None,
     [p4(22, 'LEVEL END'), spk(41, 'end_level_music'), vic(17, 'tune_E'), sam(3, 'победная фанфара')]),
    ('j_boss', 'Встреча с противником / тенью / Джаффаром', '', None,
     [p4(23, 'BOSS BATTLE'), spk(32, 'shadow_music'), spk(29, 'meet_Jaffar'), spk(43, 'victory_Jaffar')]),
    ('j_time', 'Мало времени / время вышло', '', None,
     [spk(39, 'low_weight'), spk(36, 'out_of_time')]),
    ('j_float', 'Медленное падение (зелье невесомости)', 'уровень 7', None,
     [spk(39, 'low_weight'), sam(10, 'зелье медленного падения?')]),
    ('j_title', 'Заглавная тема', 'как возможный фон или для меню', None,
     [vic(15, 'tune_title'), spk(54, 'intro_music'), sam(1, 'титульная тема (первая минута)')]),
]

# How the game repeats a sound: seconds between starts, how many times (for the "as in the game" button).
# The game runs about 12.5 animation frames a second; a running step lands every 4th of them.
REPEAT = {
    'step': (0.32, 8),
    'gate_up': (0.64, 5),
    'gate_down': (0.64, 5),
    'chomper': (1.28, 3),
}

SRC_NAMES = {
    'SAM': 'SAM Coupé → два AY (TurboSound), шесть каналов; в игре будет только на машине с TS',
    'D3': 'сэмпл PC → AY, три канала: два тона по главным частотам + шум (tools/digi2ay.py)',
    'D1': 'сэмпл PC → AY, один канал: тон и/или шум с одной громкостью — может звучать поверх музыки',
    'C64': 'C64 → AY (SID, три голоса сведены в каналы AY)',
    'VIC': 'VIC-20 → AY (один голос, без огибающих)',
    'P4': 'Plus/4 → AY (тон + шум, покадровые данные; рендер этого стенда)',
    'SPK': 'PC-динамик (один голос, только тон)',
}


def build():
    p4snd, p4rate = render_plus4()
    cache = {}
    def clip(c):
        src, label, where = c[:3]
        key = (src, label)
        if key not in cache:
            if src == 'P4':
                x, rate = p4snd[where], p4rate
            elif src == 'SAM':
                x, rate = render_sam(where)
            else:
                if not os.path.exists(where):
                    raise SystemExit('missing ' + where)
                x, rate = load_wav(where)
            cache[key] = to_data_uri(x, rate)
        return cache[key]
    def rows(table):
        out = []
        for key, name, note, r, cands in table:
            item = {'key': key, 'name': name, 'note': note, 'cands': [], 'rep': REPEAT.get(key)}
            if r:
                uri, dur = to_data_uri(*load_wav(r)); item['ref'] = {'uri': uri, 'dur': round(dur, 2)}
            if r:                                   # our own conversion of the reference sample
                x, rate = load_wav(r)
                for mode, src in (('3ch', 'D3'), ('1ch', 'D1')):
                    fr = digi2ay.analyse(x, rate, mode)
                    uri, dur = to_data_uri(*digi2ay.render(fr, mode))
                    item['cands'].append({'src': src, 'label': os.path.splitext(os.path.basename(r))[0], 'uri': uri, 'dur': round(dur, 2)})
            for c in cands:
                uri, dur = clip(c)
                item['cands'].append({'src': c[0], 'label': c[1], 'uri': uri, 'dur': round(dur, 2), 'loop': len(c) > 3 and c[3]})
            out.append(item)
        return out
    data = {'effects': rows(EFFECTS), 'jingles': rows(JINGLES + OTHER), 'sources': SRC_NAMES}
    html = PAGE.replace('/*DATA*/', json.dumps(data, ensure_ascii=False))
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    open(OUT, 'w', encoding='utf-8', newline='\n').write(html)
    n = sum(len(i['cands']) for i in data['effects'] + data['jingles'])
    print('%s: %d events, %d candidates, %.1f MB' % (os.path.relpath(OUT, ROOT), len(data['effects']) + len(data['jingles']), n, len(html) / 1e6))


PAGE = r'''<!doctype html>
<html lang="ru">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>PoP: выбор озвучки для AY</title>
<style>
:root { --bg:#f6f4ef; --card:#ffffff; --ink:#1d1b18; --mute:#6b655c; --line:#ddd6c9; --acc:#0b6e69; --acc2:#b4541a; --pick:#e3f3f1; --chip:#f0ece3; }
@media (prefers-color-scheme: dark) { :root { --bg:#17191b; --card:#202326; --ink:#ebe7df; --mute:#9c968b; --line:#363a3e; --acc:#4fc3bb; --acc2:#e89a5e; --pick:#173734; --chip:#2a2e32; } }
* { box-sizing: border-box; }
body { margin:0; background:var(--bg); color:var(--ink); font:15px/1.45 system-ui, "Segoe UI", sans-serif; }
main { max-width:1100px; margin:0 auto; padding:20px 16px 60px; }
h1 { font-size:22px; margin:0 0 6px; }
h2 { font-size:17px; margin:28px 0 10px; padding-top:14px; border-top:2px solid var(--line); }
p.lead { color:var(--mute); margin:0 0 14px; max-width:75ch; }
.legend { display:flex; flex-wrap:wrap; gap:6px 14px; font-size:13px; color:var(--mute); margin-bottom:6px; }
.legend b { color:var(--ink); }
.row { background:var(--card); border:1px solid var(--line); border-radius:10px; padding:12px 14px; margin:10px 0; }
.row.done { border-color:var(--acc); }
.head { display:flex; flex-wrap:wrap; align-items:baseline; gap:6px 12px; margin-bottom:8px; }
.head .ev { font-weight:650; font-size:16px; }
.head .note { color:var(--mute); font-size:13px; }
.cands { display:flex; flex-wrap:wrap; gap:8px; }
.c { display:flex; align-items:center; gap:8px; background:var(--chip); border:1px solid var(--line); border-radius:8px; padding:6px 10px 6px 6px; cursor:pointer; user-select:none; }
.c.on { background:var(--pick); border-color:var(--acc); }
.c.ref { background:transparent; border-style:dashed; cursor:default; }
.c input { width:17px; height:17px; accent-color:var(--acc); margin:0; }
.c .src { font-weight:650; font-size:12px; color:var(--acc2); min-width:28px; }
.c .lab { font-size:13px; font-variant-numeric:tabular-nums; }
.c .dur { font-size:12px; color:var(--mute); font-variant-numeric:tabular-nums; }
button.play { width:32px; height:32px; border-radius:50%; border:1px solid var(--acc); background:var(--card); color:var(--acc); font-size:13px; cursor:pointer; flex:none; }
button.play.playing { background:var(--acc); color:var(--card); }
button.play.rep { border-color:var(--acc2); color:var(--acc2); font-size:15px; }
button.play.rep.playing { background:var(--acc2); color:var(--card); }
.none { color:var(--mute); font-size:13px; padding:6px 0; }
.rowfoot { display:flex; flex-wrap:wrap; gap:8px 16px; align-items:center; margin-top:9px; }
.rowfoot label { font-size:13px; color:var(--mute); display:flex; align-items:center; gap:6px; }
.rowfoot input[type=text] { flex:1 1 260px; min-width:0; padding:5px 8px; border:1px solid var(--line); border-radius:6px; background:var(--bg); color:var(--ink); font:inherit; font-size:13px; }
#out { width:100%; min-height:260px; padding:10px; border:1px solid var(--line); border-radius:8px; background:var(--card); color:var(--ink); font:13px/1.45 ui-monospace, Consolas, monospace; }
.bar { display:flex; flex-wrap:wrap; gap:8px; margin:10px 0; align-items:center; }
.bar button { padding:7px 14px; border-radius:7px; border:1px solid var(--acc); background:var(--acc); color:#fff; font:inherit; cursor:pointer; }
.bar button.sec { background:transparent; color:var(--acc); }
.bar .stat { color:var(--mute); font-size:13px; }
</style>
</head>
<body>
<main>
<h1>Prince of Persia (ZX): выбор озвучки для AY</h1>
<p class="lead">По строке на событие игры. Слева — эталон: оцифрованный звук PC-версии, который сейчас играет сборка с General Sound.
Дальше — варианты, пригодные для AY, из разобранных пакетов. Нажмите ▶, чтобы послушать, и отметьте галочкой то, что берём.
Кнопка ↻ есть у звуков, которые в игре повторяются (шаги, решётка, лезвия): она проигрывает звук несколько раз в игровом ритме, новый запуск обрывает предыдущий — как в игре.
Можно отметить несколько (например, чтобы чередовать) или поставить «без звука». Список выбранного собирается внизу — его достаточно скопировать и прислать.</p>
<div class="legend" id="legend"></div>
<p class="lead"><b>D3</b> и <b>D1</b> — наши собственные звуки: эталонный сэмпл разобран по кадрам (50 раз в секунду: громкость, главные частоты, доля и яркость шума) и сыгран заново средствами AY. Это не цифровой звук, а его пересказ чипом.</p>

<h2>Эффекты</h2>
<div id="effects"></div>

<h2>Мелодии и джинглы</h2>
<p class="lead">Здесь выбор шире по смыслу: это короткие мелодии на события. Варианты PC-динамика одноголосые; Plus/4 — два голоса.
Мелодии SAM Coupé (František Fuka) в стенд не вошли: они сделаны под два AY (TurboSound) и на один чип без пересведения не ложатся.</p>
<div id="jingles"></div>

<h2>Итог</h2>
<div class="bar">
  <button id="copy">Скопировать список</button>
  <button id="save" class="sec">Сохранить как файл</button>
  <button id="reset" class="sec">Сбросить выбор</button>
  <span class="stat" id="stat"></span>
</div>
<textarea id="out" readonly></textarea>
</main>
<script>
const DATA = /*DATA*/;
const KEY = 'pop-ay-stand-v1';   // the choice survives a rebuilt page: candidates are stored by name
let state = {};
try { state = JSON.parse(localStorage.getItem(KEY) || '{}') || {}; } catch (e) { state = {}; }
const save = () => { try { localStorage.setItem(KEY, JSON.stringify(state)); } catch (e) {} };
const st = k => (state[k] = state[k] || { picks: [], none: false, note: '' });

let audio = null, playingBtn = null;
function play(uri, btn) {
  const same = playingBtn === btn; stopAll(); if (same) return;
  audio = new Audio(uri); playingBtn = btn; btn.dataset.sym = '▶'; btn.classList.add('playing'); btn.textContent = '■';
  audio.onended = () => { if (playingBtn === btn) stopAll(); };
  audio.play();
}
// "as in the game": the sound started again and again at the game's pace; a new start cuts the previous one
let repTimer = null;
function stopAll() {
  if (repTimer) { clearInterval(repTimer); repTimer = null; }
  if (audio) { audio.pause(); audio = null; }
  if (playingBtn) { playingBtn.classList.remove('playing'); playingBtn.textContent = playingBtn.dataset.sym; playingBtn = null; }
}
function playRep(uri, btn, every, times) {
  const same = playingBtn === btn; stopAll(); if (same) return;
  playingBtn = btn; btn.classList.add('playing'); btn.textContent = '■';
  let left = times;
  const go = () => { if (audio) audio.pause(); if (left-- <= 0) { stopAll(); return; } audio = new Audio(uri); audio.play(); };
  go(); repTimer = setInterval(go, every * 1000);
}
function repBtn(uri, every, times) { const b = el('button', 'play rep', '↻'); b.type = 'button'; b.dataset.sym = '↻'; b.title = 'Как в игре: ' + times + ' раз через ' + every.toFixed(2) + ' с'; b.addEventListener('click', ev => { ev.preventDefault(); ev.stopPropagation(); playRep(uri, b, every, times); }); return b; }
function el(tag, cls, text) { const e = document.createElement(tag); if (cls) e.className = cls; if (text != null) e.textContent = text; return e; }
function playBtn(uri) { const b = el('button', 'play', '▶'); b.type = 'button'; b.title = 'Прослушать'; b.addEventListener('click', ev => { ev.preventDefault(); ev.stopPropagation(); play(uri, b); }); return b; }

function render(list, host) {
  for (const it of list) {
    const s = st(it.key);
    const row = el('div', 'row');
    const head = el('div', 'head'); head.append(el('span', 'ev', it.name)); if (it.note) head.append(el('span', 'note', it.note)); row.append(head);
    const cands = el('div', 'cands');
    if (it.ref) { const c = el('div', 'c ref'); c.append(playBtn(it.ref.uri)); if (it.rep) c.append(repBtn(it.ref.uri, it.rep[0], it.rep[1])); c.append(el('span', 'src', 'эталон'), el('span', 'lab', 'PC, сэмпл'), el('span', 'dur', it.ref.dur.toFixed(2) + ' с')); cands.append(c); }
    if (!it.cands.length) cands.append(el('div', 'none', 'готовых вариантов для AY нет — придётся синтезировать'));
    for (const c of it.cands) {
      const id = c.src + ':' + c.label;
      const chip = el('label', 'c' + (s.picks.includes(id) ? ' on' : ''));
      const cb = el('input'); cb.type = 'checkbox'; cb.checked = s.picks.includes(id);
      cb.addEventListener('change', () => {
        if (cb.checked) { if (!s.picks.includes(id)) s.picks.push(id); s.none = false; noneCb.checked = false; } else s.picks = s.picks.filter(x => x !== id);
        chip.classList.toggle('on', cb.checked); upd();
      });
      chip.append(cb, playBtn(c.uri));
      if (c.loop) chip.append(repBtn(c.uri, c.dur, 3));            // a looped sound: three turns end to end
      else if (it.rep) chip.append(repBtn(c.uri, it.rep[0], it.rep[1]));
      chip.append(el('span', 'src', c.src), el('span', 'lab', c.label), el('span', 'dur', c.dur.toFixed(2) + ' с'));
      cands.append(chip);
    }
    row.append(cands);
    const foot = el('div', 'rowfoot');
    const nl = el('label'); const noneCb = el('input'); noneCb.type = 'checkbox'; noneCb.checked = s.none;
    noneCb.addEventListener('change', () => { s.none = noneCb.checked; if (s.none) { s.picks = []; row.querySelectorAll('.c input').forEach(x => { x.checked = false; x.closest('.c').classList.remove('on'); }); } upd(); });
    nl.append(noneCb, document.createTextNode('без звука'));
    const note = el('input'); note.type = 'text'; note.placeholder = 'заметка: что поправить, с чем чередовать…'; note.value = s.note || '';
    note.addEventListener('input', () => { s.note = note.value; upd(); });
    foot.append(nl, note); row.append(foot);
    const upd = () => { row.classList.toggle('done', s.picks.length > 0 || s.none); save(); summary(); };
    row.classList.toggle('done', s.picks.length > 0 || s.none);
    host.append(row);
  }
}
function summary() {
  const lines = []; let done = 0, total = 0;
  for (const [title, list] of [['ЭФФЕКТЫ', DATA.effects], ['МЕЛОДИИ', DATA.jingles]]) {
    lines.push(title);
    for (const it of list) {
      total++;
      const s = st(it.key);
      let v = s.none ? 'без звука' : (s.picks.length ? s.picks.join(' + ') : '— не выбрано —');
      if (s.none || s.picks.length) done++;
      lines.push('  ' + it.name + ': ' + v + (s.note ? '   // ' + s.note : ''));
    }
    lines.push('');
  }
  document.getElementById('out').value = lines.join('\n');
  document.getElementById('stat').textContent = 'решено ' + done + ' из ' + total;
}
const lg = document.getElementById('legend');
for (const [k, v] of Object.entries(DATA.sources)) { const s = el('span'); s.append(el('b', null, k), document.createTextNode(' — ' + v)); lg.append(s); }
render(DATA.effects, document.getElementById('effects'));
render(DATA.jingles, document.getElementById('jingles'));
summary();
document.getElementById('copy').addEventListener('click', async () => {
  const t = document.getElementById('out'); t.select();
  try { await navigator.clipboard.writeText(t.value); } catch (e) { document.execCommand('copy'); }
  document.getElementById('stat').textContent = 'скопировано';
});
document.getElementById('save').addEventListener('click', () => {
  const a = document.createElement('a'); a.href = URL.createObjectURL(new Blob([document.getElementById('out').value], { type: 'text/plain' })); a.download = 'pop_ay_choice.txt'; a.click();
});
document.getElementById('reset').addEventListener('click', () => { if (confirm('Сбросить весь выбор?')) { state = {}; save(); location.reload(); } });
</script>
</body>
</html>
'''

if __name__ == '__main__':
    build()
