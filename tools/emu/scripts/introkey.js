// Press Space in the intro at the moment its code has IY busy (the figure fade at #7E6E),
// then see whether the menu comes up.   machine=scorpion|pentagon
export async function run(zx, q) {
  const machine = q.get('machine') || 'pentagon';
  await zx.ready({ machine }); await zx.start({ machine });
  const F = n => { for (let i = 0; i < n; i++) zx.spectrum.runFrame(); };
  await zx.loadUrl((q.get('trd') || '/media/prince.trd') + '?' + Date.now(), { name: 'prince.trd' });
  zx.pause(); zx.spectrum.bootTrdos();
  const res = { shots: [] };
  const scr = () => Array.from({ length: 6912 }, (_, i) => zx.peek(0x4000 + i));
  let r, n = 0;
  const at = +(q.get("at") || 0);
  for (; n < 6000; n++) { F(1); r = zx.captureRegisters(); if (at ? n >= at : (r.iy !== 0x5C3A && r.pc >= 0x7E6E && r.pc < 0x7EBA)) break; }
  res.at = { frame: n, pc: r.pc, iy: r.iy };
  res.shots.push({ label: 'press', info: JSON.stringify(res.at), scr: scr() });
  zx.keyDown('Space'); F(8); zx.keyUp('Space'); F(1200);
  r = zx.captureRegisters();
  res.end = { pc: r.pc, iy: r.iy, sp: r.sp };
  res.shots.push({ label: 'after', info: JSON.stringify(res.end), scr: scr() });
  await zx.report(res, 'result', q.get('name') || 'introkey'); return res.end;
}
