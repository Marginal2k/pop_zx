// Screen-loading check: every write to the attribute area (#5800..#5AFF) is inspected.
// While a screen block is being loaded, an attribute may only become 0 or the value it has
// in the finished picture (res/loading.bin). Anything else would be visible as a flash.
// Reports writes of other values, grouped by the address of the code that made them.
export async function run(zx, q) {
  const machine = q.get('machine') || 'pentagon';
  await zx.ready({ machine }); await zx.start({ machine });
  await zx.loadUrl((q.get('trd') || '/media/prince.trd') + '?' + Date.now(), { name: 'prince.trd' });
  const pic = new Uint8Array(await (await fetch('/res/loading.bin')).arrayBuffer()).slice(6144, 6912);
  zx.pause(); zx.spectrum.bootTrdos();
  const cpu = zx.spectrum.cpu;
  const junk = {}; let good = 0, zero = 0;
  zx.onAccess({ onWrite: (addr, val) => {
    if (addr < 0x5800 || addr > 0x5aff) return;
    if (val === 0) { zero++; return; }
    if (val === pic[addr - 0x5800]) { good++; return; }
    const pc = cpu.pc & 0xff00;                       // group by code page
    const k = 'pc~' + pc.toString(16) + ' frame~' + Math.floor(zx.spectrum.totalFrames / 50) * 50;
    junk[k] = (junk[k] || 0) + 1;
  } });
  for (let f = 0; f < +(q.get('frames') || 260); f++) zx.spectrum.runFrame();
  const res = { zero, good, junk };
  await zx.report(res, 'result', q.get('name') || 'flash'); return res;
}
