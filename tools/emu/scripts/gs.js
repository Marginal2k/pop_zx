// General Sound check: boots with a GS card fitted, reports whether the game found it
// (SND_DEV), how long the boot took, and every "play effect" command with its frame and handle.
//   gs=0 runs without the card (the game must fall back to silence and still boot).
//   steps as in play.js (F<n>, K<key>, D<key>, U<key>, C<letters>, J<hexpc>, S)
export async function run(zx, q) {
  const machine = q.get('machine') || 'pentagon';
  await zx.ready({ machine }); await zx.start({ machine });
  const sp = zx.spectrum;
  if (q.get('gs') !== '0') {
    const rom = new Uint8Array(await (await fetch('/roms/gs105b.rom')).arrayBuffer());
    sp.setGs(true, +(q.get('ram') || 512), rom);
  }
  await zx.loadUrl((q.get('trd') || '/media/prince.trd') + '?' + Date.now(), { name: 'prince.trd' });
  zx.pause(); sp.bootTrdos();
  const plays = []; const cmds = {}; let lastData = 0; let dataBytes = 0;
  const out = sp.gs.portOut.bind(sp.gs);
  sp.gs.portOut = (port, val) => {
    if (port === 0xb3) { lastData = val; dataBytes++; }
    else if (port === 0xbb) { cmds[val.toString(16)] = (cmds[val.toString(16)] || 0) + 1; if (val === 0x39) plays.push(sp.totalFrames + ':' + lastData); }
    return out(port, val);
  };
  let dacFrames = 0, lastLv = null;
  // AY: count register writes and the frames in which a channel is audible
  let ayWrites = 0, ayAudible = 0; const ayw = sp.ay.writeRegister.bind(sp.ay); sp.ay.writeRegister = v => { ayWrites++; return ayw(v); };
  const ayOn = () => { const r = sp.ay.registers, mix = r[7]; return [0, 1, 2].some(c => (r[8 + c] & 0x1f) && (!(mix & (1 << c)) || !(mix & (8 << c)))); };
  const ayLog = [];
  const F = n => { for (let i = 0; i < n; i++) { sp.runFrame(); const lv = Array.from(sp.gs.ch).join(',') + '|' + Array.from(sp.gs.vol).join(','); if (lastLv !== null && lv !== lastLv) dacFrames++; lastLv = lv; if (ayOn()) { ayAudible++; if (!ayLog.length || ayLog[ayLog.length - 1][1] !== sp.totalFrames - 1) ayLog.push([sp.totalFrames, sp.totalFrames]); else ayLog[ayLog.length - 1][1] = sp.totalFrames; } } };
  const res = { shots: [] };
  // boot until the intro has started (PC inside the intro code) or 3000 frames
  let boot = 0; while (boot < 3000) { sp.runFrame(); boot++; const pc = zx.captureRegisters().pc; if (pc >= 0x7d00 && pc < 0x9000 && zx.peek(0x7d15) === 0xf3) break; }
  res.bootFrames = boot; res.sndDev = zx.peek(0x5d68 + 9); res.bytesToGs = dataBytes; res.cmdsAtBoot = Object.assign({}, cmds);
  for (const st of (q.get('steps') || '').split(',').filter(Boolean)) {
    const c = st[0], a = st.slice(1);
    if (c === 'F') F(+a);
    else if (c === 'S') res.shots.push({ label: st, info: 'frame=' + sp.totalFrames, scr: Array.from({ length: 6912 }, (_, i) => zx.peek(0x4000 + i)) });
    else if (c === 'K') { zx.keyDown(a); F(8); zx.keyUp(a); F(8); }
    else if (c === 'D') zx.keyDown(a);
    else if (c === 'U') zx.keyUp(a);
    else if (c === 'C') { for (const ch of a) { zx.keyDown('CAPS'); F(2); zx.keyDown(ch); F(6); zx.keyUp(ch); zx.keyUp('CAPS'); F(6); } }
    else if (c === 'J') zx.setRegisters({ pc: parseInt(a, 16) });
    else if (c === 'P') { const [ad, v] = a.split(':'); zx.poke(parseInt(ad, 16), parseInt(v, 16)); }   // P<hexaddr>:<hexvalue>
  }
  res.plays = plays; res.cmds = cmds; res.ayWrites = ayWrites; res.ayAudibleFrames = ayAudible; res.ayBursts = ayLog.map(x => x[0] + '+' + (x[1] - x[0] + 1)).slice(0, 60); res.framesWithDacChange = dacFrames;
  await zx.report(res, 'result', q.get('name') || 'gs');
  return { bootFrames: res.bootFrames, sndDev: res.sndDev, bytesToGs: res.bytesToGs, cmdsAtBoot: res.cmdsAtBoot, plays: plays.slice(0, 60), framesWithDacChange: dacFrames, ayAudibleFrames: ayAudible, ayBursts: ayLog.map(x => x[0] + '+' + (x[1] - x[0] + 1)).slice(0, 40) };
}
