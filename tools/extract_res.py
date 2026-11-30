"""Extract the binary resources (graphics, music, blocks without source) from
the original master disk into res/."""
import os, re, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from decrypt import decrypt
ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
RES = ['PRINCE', 'HIGH', 'PRINCE1', 'PRINCE2', 'FIRE', 'LONGGATE', 'LONGGATA', 'PRINCE2A', 'LOADING',
       'PRINCE2C', 'STEELMIR', 'MUSIC', 'TILES', 'TILESA', 'ENDFILE', 'FONT1', 'OMUSIC', 'PRINCE2B',
       'LONGGATB', 'CUT1', 'CUT2', 'CUT3', 'CUT4', 'INTRO']
def diskmap():
    """positions on the master disk (the table lives in make_src.py)"""
    import make_src
    d = {n: p for n, p, sec, c in make_src.DISK}
    n = {n: sec for n, p, sec, c in make_src.DISK}
    for old, new in (('LEVEL', 'TILES'), ('LEVELA', 'TILESA')):
        if old in d and new not in d: d[new], n[new] = d[old], n[old]
    return d, n


if __name__ == '__main__':
    img = open(os.path.join(ROOT, 'orig', 'Prince Master.trd'), 'rb').read()
    d, n = diskmap()
    os.makedirs(os.path.join(ROOT, 'res'), exist_ok=True)
    for name in RES:
        off = ((d[name] >> 8) * 16 + (d[name] & 255)) * 256
        b = img[off:off + n[name] * 256]
        if name == 'INTRO':                       # code at 32000 is XOR-encrypted on the master
            p, info = decrypt(b[6000:], 32000)
            assert info and info['stax'] == 32021
            b = b[:6000] + p
        open(os.path.join(ROOT, 'res', name.lower() + '.bin'), 'wb').write(b)
        print('%-9s #%04X %3d sectors' % (name, d[name], n[name]))
    # the menu font lives inside the (encrypted) menu program block, at 33000
    off = ((d['MENU'] >> 8) * 16 + (d['MENU'] & 255)) * 256
    p, info = decrypt(img[off:off + n['MENU'] * 256], 29300)
    open(os.path.join(ROOT, 'res', 'menu_font.bin'), 'wb').write(p[33000 - 29300:33000 - 29300 + 768])
