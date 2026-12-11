// Is the AY heard? Counts, per phase, the frames in which a channel has volume and its tone
// or noise is enabled, and the writes to AY registers.
//   phases: intro, menu, then a level entered by password (pw=...), left idle
export async function run(zx, q) {
  const machine = q.get('machine') || 'pentagon';
  await zx.ready({ machine }); await zx.start({ machine });
  await zx.loadUrl((q.get('trd') || '/media/prince.trd') + '?' + Date.now(), { name: 'prince.trd' });
  zx.pause(); zx.spectrum.bootTrdos();
  const ay = zx.spectrum.ay; if (!ay) return { error: 'no AY object', keys: Object.keys(zx.spectrum).slice(0, 80) };
  let writes = 0; const orig = ay.writeRegister.bind(ay); ay.writeRegister = v => { writes++; return orig(v); };
  const res = {}; const tunes = []; const dump = []; let lastAm = 0;
  const phase = (name, frames, keys) => {
    let audible = 0; const w0 = writes; const first = [];
    for (let f = 0; f < frames; f++) {
      if (keys && keys[f]) keys[f]();
      zx.spectrum.runFrame();
      const r = ay.registers, mix = r[7];
      const on = [0, 1, 2].some(c => (r[8 + c] & 0x1f) && (!(mix & (1 << c)) || !(mix & (8 << c))));
      const am = zx.peek(0x725c) === 0xcd ? (zx.peek(0x725d) | zx.peek(0x725e) << 8) : 0;
      if (am !== lastAm) { tunes.push(zx.spectrum.totalFrames + ':' + (am ? am - 6 : 'off')); lastAm = am; }
      if (on && am && dump.length < 12 && f % 6 === 0) dump.push(Array.from(r.slice(0, 14)).map(v => v.toString(16).padStart(2, '0')).join(' '));
      if (on) { audible++; if (first.length < 3) first.push(zx.spectrum.totalFrames); }
    }
    res[name] = { frames, audible, ayWrites: writes - w0, firstAudibleFrames: first };
  };
  const tap = (k, caps) => () => { if (caps) zx.keyDown('CAPS'); zx.keyDown(k); };
  const rel = (k, caps) => () => { zx.keyUp(k); if (caps) zx.keyUp('CAPS'); };
  phase('intro', 700);
  phase('to_menu', 500, { 0: tap('Space'), 8: rel('Space') });
  const keys = { 0: tap('o'), 250: rel('o') };
  let t = 350;
  for (const ch of '0000000' + (q.get('pw') || '')) { keys[t] = tap(ch, true); keys[t + 6] = rel(ch, true); t += 12; }
  keys[t] = tap('Enter'); keys[t + 8] = rel('Enter');
  phase('password_entry', t + 20, keys);
  phase('level_first_1500_frames', 1500);
  phase('level_next_1500_frames', 1500);
  res.tunes = tunes; res.ayRegsDuringTune = dump;
  await zx.report(res, 'result', q.get('name') || 'sound'); return res;
}
