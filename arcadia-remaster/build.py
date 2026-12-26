#!/usr/bin/env python3
"""Build ARCADIA REMASTER.

usage: python build.py [--debug] [--level N] [--round N] [--sprites FILE] [--out FILE]

  --debug     add the debug keys (title-screen level select, F7 to skip) in place of the
              logo and credits
  --level N   start on level N by default (1-13); makes a debug build
  --round N   start in round N (1-9), bombs get worse up to round 4; makes a debug build

Alien artwork comes from sprites.json; edit it with editor.html.
"""
import argparse, os
from asm6502 import assemble
from pack import pack
import sprites

HERE = os.path.dirname(os.path.abspath(__file__))
read = lambda f: open(os.path.join(HERE, f), encoding='utf-8').read()

def wrap(image, start):
    """image: the 4096 bytes for $1000-$1FFF -> self-extracting program bytes"""
    data, progress = pack(image)
    # The output grows towards the packed data.  The last `tail` bytes wait in zero page;
    # use as many as it takes to keep the two from colliding.
    for tail in range(9, 121):
        first = 0x2000 - (len(data) - tail)
        if all(0x1000 + w <= first + r or r >= len(data) - tail for w, r in progress): break
    else: raise SystemExit('this data does not compress well enough to unpack in place')
    d = dict(TAIL_LEN=tail, PAGES=0x20 - (first >> 8), READ_START=first, GAME_START=start)
    rows = lambda x: '\n'.join('        .byte ' + ','.join('$%02X' % v for v in x[i:i + 16]) for i in range(0, len(x), 16))
    src = read('unpacker.asm') + 'packed_data\n' + rows(data[:-tail]) + '\npacked_tail\n' + rows(data[-tail:]) + '\n'
    org, body = assemble(src, d)
    if org + len(body) > 0x1e00: raise SystemExit('the packed program is %d bytes too long to load below the screen; use smaller aliens, fewer frames or simpler art' % (org + len(body) - 0x1e00))
    return bytes([org & 255, org >> 8]) + body, len(data)

def build(level=1, debug=False, round=1, out=None, sprite_file=sprites.FILE):
    """build the program and return a short report"""
    out = out or os.path.join(HERE, 'arcadia-remaster.prg')
    syms, inc = sprites.to_asm(sprites.load(sprite_file))
    syms.update(DEBUG=int(debug), START_LEVEL=level, START_ROUND=round if debug else 1)
    org, image = assemble(read('arcadia-remaster.asm'), syms, inc)
    if org != 0x1000 or len(image) != 4096: raise SystemExit('image is $%04X, %d bytes' % (org, len(image)))
    prg, n = wrap(image, syms['start'])
    with open(out, 'wb') as f: f.write(prg)
    return '%s: %d bytes (%d more would fit), %d bytes of memory spare' % (
        os.path.basename(out), len(prg), 0xe01 - len(prg), syms['spare_main'])

if __name__ == '__main__':
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument('--level', type=int, choices=range(1, 14)); ap.add_argument('--round', type=int, choices=range(1, 10)); ap.add_argument('--debug', action='store_true')
    ap.add_argument('--out'); ap.add_argument('--sprites', default=sprites.FILE)
    a = ap.parse_args()
    try: print(build(a.level or 1, bool(a.debug or a.level or a.round), a.round or 1, a.out, a.sprites))
    except (sprites.SpriteError, OSError) as e: raise SystemExit('error: %s' % e)
