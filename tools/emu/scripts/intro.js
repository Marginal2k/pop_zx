// Dump the four packed pictures of the intro: boots the disk, waits for the intro,
// then calls its own unpacker (#B3B0, picture number in #B3B2) for each picture.
// The unpacker puts the bitmap on the screen and the attributes to #B000.
export async function run(zx, q) {
  const machine = q.get('machine') || 'pentagon';
  await zx.ready({ machine }); await zx.start({ machine });
  const F = n => { for (let i = 0; i < n; i++) zx.spectrum.runFrame(); };
  await zx.loadUrl((q.get('trd') || '/media/prince.trd') + '?' + Date.now(), { name: 'prince.trd' });
  zx.pause(); zx.spectrum.bootTrdos();
  F(+(q.get('wait') || 1200));
  const res = { shots: [], pc: zx.captureRegisters().pc };
  const rd = (a, n) => Array.from({ length: n }, (_, i) => zx.peek(a + i));
  for (let n = 1; n <= 4; n++) {
    const stub = [0xF3, 0x21, 0x00, 0x40, 0x11, 0x01, 0x40, 0x75, 0x01, 0xFF, 0x1A, 0xED, 0xB0,   // DI: clear the screen
      0x3E, n, 0x32, 0xB2, 0xB3, 0x3E, 0xFF, 0x32, 0xB3, 0xB3, 0x32, 0xB4, 0xB3,                   // number, default area
      0xCD, 0xB0, 0xB3, 0x18, 0xFE];                                                              // CALL #B3B0: JR $
    stub.forEach((b, i) => zx.poke(0x5B00 + i, b));
    zx.setRegisters({ pc: 0x5B00 }); F(60);
    res.shots.push({ label: 'pic' + n, info: 'pc=' + zx.captureRegisters().pc.toString(16), scr: rd(0x4000, 6144).concat(rd(0xB000, 768)) });
  }
  await zx.report(res, 'result', q.get('name') || 'intro'); return { shots: res.shots.length };
}
