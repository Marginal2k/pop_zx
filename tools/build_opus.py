#!/usr/bin/env python3
"""Prince of Persia for the Opus Discovery: build/prince_180k.opd and build/prince_720k.opd.

    python tools/build_opus.py [--res DIR] [--raw] [-v]
    python tools/build_opus.py --res res_en      English: build/prince_en_180k.opd, _720k.opd

Runs build.py's steps (programs, resources, packing) and lays the blocks out on Opus
disks with the Opus driver (src/opus/, tools/opus_disk.py) instead of TR-DOS. No General
Sound. The TR-DOS image of build.py is written to build/obj/opus_trd_unused.trd (not used).
"""
import json
import os
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, ROOT)
sys.path.insert(0, os.path.join(ROOT, 'tools'))
sys.argv += ['--out', os.path.join(ROOT, 'build', 'obj', 'opus_trd_unused.trd')]
import build                                    # noqa: E402  (reads sys.argv)
import opus_disk                                # noqa: E402

packed = []                                     # (org, data) in D_xxx order, as build.main packs them
_pack = build.pack


def pack(org, data):
    packed.append((org, data))
    return _pack(org, data)


build.pack = pack
build.BLOCKS['GSLOAD'] = build.BLOCKS['GSLOAD'][:3] + ({'NO_GS': 1},)
build.main()
order, _ = build.diskmap()
packed = packed[-len(order):]                   # the General Sound bank is packed first: not used here
blocks = [(name, org, data) for name, (org, data) in zip(order, packed)]
lang = os.path.basename(build.RES_ALT).split('_')[-1] if build.RES_ALT else ''    # --res res_en -> prince_en_180k.opd
opus_disk.write(build, blocks, os.path.join(build.OUT, 'prince_' + lang if lang else 'prince'))
with open(os.path.join(build.OUT, 'obj', 'opus_blocks.json'), 'w') as f:      # for tests/opus/run_opus.py
    json.dump([(n, org, data.hex()) for n, org, data in blocks], f)
