// Dump the packed picture of each cutscene block (res/cut1..4.bin): puts the block at
// 39000 and calls its screen unpacker (#A000, picture number in #A002; attributes go to #C000).
export async function run(zx, q) {
  const machine = q.get('machine') || 'pentagon';
  await zx.ready({ machine }); await zx.start({ machine });
  const F = n => { for (let i = 0; i < n; i++) zx.spectrum.runFrame(); };
  F(400);
  const res = { shots: [] };
  const rd = (a, n) => Array.from({ length: n }, (_, i) => zx.peek(a + i));
  for (let n = 1; n <= 4; n++) {
    const bin = new Uint8Array(await (await fetch('/res/cut' + n + '.bin')).arrayBuffer());
    bin.forEach((b, i) => zx.poke(39000 + i, b));
    for (let i = 0; i < 768; i++) zx.poke(0xC000 + i, 0);
    const stub = [0xF3, 0x31, 0x00, 0x60, 0x21, 0x00, 0x40, 0x11, 0x01, 0x40, 0x75, 0x01, 0xFF, 0x1A, 0xED, 0xB0,
      0x3E, 1, 0x32, 0x02, 0xA0, 0x3E, 0xFF, 0x32, 0x03, 0xA0, 0x32, 0x04, 0xA0, 0xCD, 0x00, 0xA0, 0x18, 0xFE];
    stub.forEach((b, i) => zx.poke(0x5B00 + i, b));
    zx.setRegisters({ pc: 0x5B00 }); F(60);
    res.shots.push({ label: 'cut' + n, info: 'pc=' + zx.captureRegisters().pc.toString(16), scr: rd(0x4000, 6144).concat(rd(0xC000, 768)) });
  }
  await zx.report(res, 'result', q.get('name') || 'cuts'); return { shots: res.shots.length };
}
