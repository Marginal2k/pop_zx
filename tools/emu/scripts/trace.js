// Debug helper: boot, go to the menu, start a new game and log PC/SP per frame until the machine resets.
export async function run(zx, q) {
  const machine = q.get('machine') || 'pentagon';
  await zx.ready({ machine }); await zx.start({ machine });
  const F = n => { for (let i = 0; i < n; i++) zx.spectrum.runFrame(); };
  await zx.loadUrl((q.get('trd') || '/media/prince.trd') + '?' + Date.now(), { name: 'prince.trd' });
  zx.pause(); zx.spectrum.bootTrdos();
  F(700); zx.keyDown('Space'); F(8); zx.keyUp('Space'); F(600);
  zx.keyDown('p');
  const log = []; let last = ''; const res0 = {};
  for (let i = 0; i < 1500; i++) {
    zx.spectrum.runFrame();
    const r = zx.captureRegisters();
    const prg = [0, 1, 2, 3].map(k => zx.peek(29301 + k).toString(16).padStart(2, '0')).join('');
    const drv = [0, 1, 2].map(k => zx.peek(0x5D68 + k).toString(16).padStart(2, '0')).join('');
    const s = 'pc=' + r.pc.toString(16) + ' sp=' + r.sp.toString(16) + ' prg=' + prg + ' drv=' + drv + ' i=' + (r.i || 0).toString(16) + ' im=' + r.im + ' hl=' + r.hl.toString(16) + ' de=' + r.de.toString(16) + ' bc=' + r.bc.toString(16) + ' pg=' + zx.peek(0x62cb).toString(16) + ' v=' + [0,1,2].map(k => zx.peek(23713 + k).toString(16)).join(' ');
    if (r.im === 2 && !res0.mem) { res0.mem = [[4, 0, 11264], [3, 0, 8448], [3, 8306, 1280], [3, 9456, 2560], [3, 12048, 4100], [5, 0x5d68 - 0x4000, 0x298], [2, 29300 - 0x8000, 11776]].map(([b, o, n]) => Array.from(zx.peekBank(b).slice(o, o + n))); }
    if (s !== last) { log.push(i + ' ' + s); last = s; }
    if (r.sp < 0x5d00 && r.pc < 0x4000 && i > 50) break;
  }
  const res = { log: log.filter(l => { const n = +l.split(' ')[0]; return n >= +(q.get('from') || 0) && n <= +(q.get('to') || 99999); }).slice(0, 60), mem: res0.mem };
  await zx.report(res, 'result', q.get('name') || 'trace'); return { n: log.length };
}
