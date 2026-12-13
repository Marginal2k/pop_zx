// Prince of Persia from two 40 track TOS disks (tools/build_tos.py --two), the whole game on the headless
// Spectrum + FDD 3000 of tos-fdd3000 (tools/tosemu.mjs, the real TOS in the station):
//   TOS starts START from disk 1; every block read is compared with the build; every level is left through
//   its exit; after level 7 the loader asks for disk 2 (the wrong disk is refused first); the ending; then
//   the game is given up, and a new one asks for disk 1 again.
//   node tests/tos/run_two.mjs [en|ru]      env TOSEMU (tos-fdd3000/tools/tosemu.mjs), SHOTS=dir
import fs from 'node:fs';
import path from 'node:path';
import zlib from 'node:zlib';
import { fileURLToPath, pathToFileURL } from 'node:url';

const ROOT = path.join(path.dirname(fileURLToPath(import.meta.url)), '..', '..');
const BUILD = path.join(ROOT, 'build'), OBJ = path.join(BUILD, 'obj');
const { Machine } = await import(pathToFileURL(process.env.TOSEMU ||
    path.join(ROOT, '..', '..', 'Documents', 'GitHub', 'tos-fdd3000', 'tools', 'tosemu.mjs')));
const ru = process.argv[2] === 'ru' ? '_ru' : '';
const DISK = [1, 2].map((n) => path.join(BUILD, `prince_tos${ru}_40t_disk${n}.dsk`));
const SHOTS = process.env.SHOTS;
const BLOCKS = JSON.parse(fs.readFileSync(path.join(OBJ, 'tos_two_blocks.json'), 'utf8'))
    .map(([name, hex]) => ({ name, data: Buffer.from(hex, 'hex') }));
const sym = (file) => Object.fromEntries(fs.readFileSync(path.join(OBJ, file + '.sym'), 'utf8').split(/\r?\n/)
    .map((l) => l.match(/^(\S+): EQU 0x([0-9A-F]+)/)).filter(Boolean).map((m) => [m[1], parseInt(m[2], 16)]));
const LOADER = sym('tos_boot');
const DISKIO = 0x5D68;

function png(m, file) {
    const W = 256 + 64, H = 192 + 48, raw = Buffer.alloc(H * (1 + W * 3));
    const scr = m.port7ffd & 8 ? m.bank(7) : m.bank(5);
    const pal = (c, br) => { const v = br ? 255 : 205; return [c & 2 ? v : 0, c & 4 ? v : 0, c & 1 ? v : 0]; };
    for (let y = 0; y < H; y++) {
        for (let x = 0; x < W; x++) {
            const sx = x - 32, sy = y - 24;
            let c = [0, 0, 0];
            if (sx >= 0 && sx < 256 && sy >= 0 && sy < 192) {
                const bits = scr[((sy & 0xC0) << 5) | ((sy & 7) << 8) | ((sy & 0x38) << 2) | (sx >> 3)];
                const a = scr[0x1800 + (sy >> 3) * 32 + (sx >> 3)];
                c = pal((bits >> (7 - (sx & 7))) & 1 ? a & 7 : (a >> 3) & 7, a & 64);
            }
            raw.set(c, y * (1 + W * 3) + 1 + x * 3);
        }
    }
    const chunk = (t, d) => {
        const len = Buffer.alloc(4), crc = Buffer.alloc(4), body = Buffer.concat([Buffer.from(t), d]);
        len.writeUInt32BE(d.length); crc.writeUInt32BE(zlib.crc32(body) >>> 0);
        return Buffer.concat([len, body, crc]);
    };
    const hdr = Buffer.alloc(13);
    hdr.writeUInt32BE(W, 0); hdr.writeUInt32BE(H, 4); hdr[8] = 8; hdr[9] = 2;
    fs.writeFileSync(file, Buffer.concat([Buffer.from('89504e470d0a1a0a', 'hex'),
        chunk('IHDR', hdr), chunk('IDAT', zlib.deflateSync(raw)), chunk('IEND', Buffer.alloc(0))]));
}
const shot = (m, name) => { if (SHOTS) png(m, path.join(SHOTS, name + '.png')); };

const m = new Machine([DISK[0]], { machine: '128k' });
const rd = (a) => m.read128(a);
let pending = null, reads = 0, drive = 1;
const done = [], bad = [], swaps = [];
m.trace = (pc) => {
    if (m.paged) return;
    const c = m.cpu;
    if (pending && pc === pending.ret && c.sp === pending.sp) {
        const { name, data } = pending.block;
        let n = 0;
        for (let i = 0; i < data.length; i++) if (rd(pending.dst + i) !== data[i]) n++;
        if (n) bad.push(`${name}: ${n} bytes differ`);
        reads++; done.push(name); pending = null;
    }
    if (!pending && pc === DISKIO && rd(DISKIO) === 0xC3) {
        pending = { ret: rd(c.sp) | rd(c.sp + 1) << 8, sp: (c.sp + 2) & 0xFFFF, dst: c.h << 8 | c.l,
            block: BLOCKS[c.d << 8 | c.e] };
    }
};
m.powerOn();
const run = (n) => { const e = m.frames + n; while (m.frames < e) m.step(); };
if (process.env.TOS_MENU) {                     // TOS A.4 shows a menu with START selected, not an autostart
    run(700); m.keys.add('ENTER'); run(10); m.keys.delete('ENTER');
}
const tap = (k) => { m.keys.add(k); run(6); m.keys.delete(k); run(8); };
const within = (a, n) => m.cpu.pc >= a && m.cpu.pc < a + n;
const asking = () => !m.paged && (within(LOADER.DC_UP, 10) || within(LOADER.DC_KEY, 6));     // the two key loops
/** another disk in drive A. The head stays where it was, as in a real drive (loadDisk would put it on
 *  track 0, and HEAD=0 tries just that) */
const insert = (n) => {
    const d = m.fdd.fdc.drives[0], head = d.headTrack;
    m.fdd.fdc.loadDisk(fs.readFileSync(DISK[n - 1]), 'dsk', 0);
    if (process.env.HEAD !== '0') d.headTrack = head;
    drive = n;
};

/** run until `name` has been read (Space now and then for the intro, menu and cutscenes), answering the
 *  loader's request for a disk on the way */
function until(name, limit = 12000) {
    const from = done.length, end = m.frames + limit;
    let last = m.frames;
    while (m.frames < end) {
        run(1);
        if (done.slice(from).includes(name)) return true;
        if (asking()) {
            const want = 3 - drive;
            swaps.push(`disk ${want} before ${name}`);
            run(20); shot(m, `ask_${swaps.length}`);
            tap('SPACE'); run(400);                 // the disk in the drive is the wrong one
            if (!asking()) bad.push('the wrong disk was accepted');
            insert(want); tap('SPACE');
            run(5);
            last = m.frames;
        } else if (!pending && m.frames - last > 150) { tap('SPACE'); last = m.frames; }
    }
    return false;
}

/** in the menu: run right, to "New game" */
function newGame() {
    if (!until('PRINCE1', 30000)) return false;             // the menu
    run(200);
    m.keys.add('P');
    const ok = until('LEVEL1');
    m.keys.delete('P');
    return ok;
}

const fail = (what) => { bad.push(what); shot(m, 'fail'); };
if (!newGame()) fail('level 1 was not reached');
for (let n = 1; n <= 13 && !bad.length; n++) {
    run(600);
    const s = sym('level' + n);
    if (n === 1 || n === 8 || n === 13) shot(m, `level${n}`);
    m.cpu.sp = rd(s.STACK) | rd(s.STACK + 1) << 8;          // leave through the exit of the level
    m.cpu.pc = s.REXIT; m.cpu.halted = false; m.cpu.iff1 = m.cpu.iff2 = true;
    const next = n < 13 ? `LEVEL${n + 1}` : 'ENDING';
    if (!until(next)) fail(`${next} was not reached`);
}
if (!bad.length) {
    run(3000); shot(m, 'ending');                           // the game ends there (SELF JR SELF)
    // the way back to disk 1: the game is given up (the kernel's ENDGAM: intro, menu, a new game)
    m.cpu.sp = 0x61A8; m.cpu.pc = sym('kernel').ENDGAM; m.cpu.halted = false; m.cpu.iff1 = m.cpu.iff2 = true;
    if (!newGame()) fail('no new game on disk 1');
    else { run(600); shot(m, 'again'); }
}
const want = ['disk 2 before LEVEL8', 'disk 1 before LEVEL1'];
if (!bad.length && swaps.join() !== want.join()) bad.push('disk changes: ' + swaps.join(', '));
console.log(`  ${ru ? 'ru' : 'en'} ${bad.length ? 'FAIL' : 'ok  '}  ${reads} blocks read and equal to the build; ${swaps.join(', ')}`
    + (bad.length ? `; ${bad.slice(0, 6).join(', ')}; pc ${m.cpu.pc.toString(16)}, last ${done.slice(-5).join(' ')}` : ''));
process.exit(bad.length ? 1 : 0);
