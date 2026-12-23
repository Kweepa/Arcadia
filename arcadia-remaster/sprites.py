"""Alien artwork: reads and checks sprites.json and turns it into assembler data."""
import json, os

HERE = os.path.dirname(os.path.abspath(__file__))
FILE = os.path.join(HERE, 'sprites.json')
IDS = ['dart', 'butterfly', 'crawler', 'bird', 'block', 'square', 'ring', 'arch',
       'pin', 'lander', 'capsule', 'circle', 'squid']
MAX_ALIENS = 12      # aliens in a full wave
MAX_CHARS = 8        # characters the game sets aside for the current wave
HIGH_CHARS = 25      # character-set space after the fixed characters
BOMBS = (0, 4, 8, 16, 32, 64, 128)   # in round 1: 0 = none, else a 1 in N chance per move
SPEEDS = ('normal', 'half')
HIRES = '.#'         # one character per pixel
MULTI = '.r#o'       # one per double-width pixel: black, red, alien colour, orange


# The player's images; files without a "player" part get these.  The ship's 8 rows are
# followed by 4 rows of jets; the game shows frame 2 at every other sideways position.
PLAYER = {
    'ship': {'frames': [
        '...o.... ...r.... ..rrr... ...r.... ...r.... o.o#o.o. oo###oo. o..#..o. ...#.... .#...#.. ..#.#... ...#....'.split(),
        '...o.... ...r.... ..rrr... ...r.... ...r.... o.o#o.o. oo###oo. o..#..o. ...#.... .r...r.. ..#.#... ...#....'.split()]},
    'explosion': {'frames': [
        ('........ ........ ........ ........ ........ ...r.... ....r... .r.oo.r. ..oooo.. ..o##o.. .oo##oo. ro####or '
         'ro####or .oo##oo. ..o##o.. ..oooo.. .r.oo.r. ...r.... ....r... ........ ........ ........ ........ ........').split(),
        ('...r.... .r..r.r. ...rr... ..rrrr.. .rroorr. .rooror. rroooorr roo##oor roo###or ro####oo oo####or ro#####o '
         'o#####or oo####oo ro###oor roo##oor rrooorr. .roooorr .rroorr. ..rrrr.. ..rrr.r. .r...r.. ....r... ........').split(),
        ('.r...r.. ...r...r r..rr... ..rrrrr. .rro.rr. rro...or rr.o..rr ro...... r..#..or .o.....r ro....#. r....... '
         'o.....or .#.....r ro..#... rr....or rro..orr .rr.oorr .rroorr. r.rrrr.. ...rr..r .r...... ....r... r.....r.').split(),
        ('r....... r.....r. ......r. ...r.... ...r.... .o...... .o....r. ......r. r....... r...o... ....o..r .......r '
         '..r..... ..r..... .....r.. o....r.. o......r ...r...r ...r.... ......o. .r....o. .r...... ....r... ....r...').split()]},
    'life': {'frames': [
        '...#.... ...#.... #..#..#. #..#..#. #.###.#. .##.##.. #..#..#. ........'.split()]},
}
#               columns, rows, frames, colours
PLAYER_SHAPE = {'ship': (8, 12, 2, MULTI), 'explosion': (8, 24, 4, MULTI), 'life': (8, 8, 1, HIRES)}

class SpriteError(Exception): pass

def speed(a):
    """files from before the speed setting: only the capsules are slow"""
    return a.get('speed', 'half' if a['id'] == 'capsule' else 'normal')

def check(doc):
    """raise SpriteError with a readable message unless doc is usable"""
    def need(ok, msg):
        if not ok: raise SpriteError(msg)
    need(isinstance(doc, dict) and isinstance(doc.get('aliens'), list), 'no "aliens" list')
    al = doc['aliens']
    need(all(isinstance(a, dict) for a in al) and sorted(str(a.get('id')) for a in al) == sorted(IDS),
         'there must be one each, in level order, of: ' + ', '.join(IDS))
    for a in al:
        n = a['id']; w = a.get('width'); h = a.get('height'); m = a.get('multicolour'); fr = a.get('frames')
        need(type(w) is int and type(h) is int and w in (8, 16) and h in (8, 16), n + ': width and height must be 8 or 16')
        need(type(m) is bool, n + ': multicolour must be true or false')
        need(type(a.get('bombs')) is int and a['bombs'] in BOMBS, n + ': bombs must be one of ' + ', '.join(map(str, BOMBS)))
        need(type(a.get('count')) is int and 1 <= a['count'] <= MAX_ALIENS, n + ': count must be 1 to %d' % MAX_ALIENS)
        need(speed(a) in SPEEDS, n + ': speed must be "normal" or "half"')
        need(isinstance(fr, list) and len(fr) in (1, 2, 4), n + ': needs 1, 2 or 4 frames')
        c = w * h // 64 * len(fr)
        need(c <= MAX_CHARS, '%s: %d frames of %dx%d need %d characters, the limit is %d' % (n, len(fr), w, h, c, MAX_CHARS))
        cols = w // 2 if m else w; ok = MULTI if m else HIRES
        for i, f in enumerate(fr, 1):
            need(isinstance(f, list) and len(f) == h, '%s frame %d: needs %d rows' % (n, i, h))
            for r in f:
                need(isinstance(r, str) and len(r) == cols and all(ch in ok for ch in r),
                     '%s frame %d: every row needs %d of the characters %s' % (n, i, cols, ok))
    pl = doc.get('player', PLAYER)
    need(isinstance(pl, dict) and sorted(pl) == sorted(PLAYER), 'player must hold ' + ', '.join(PLAYER))
    for n, (cols, rows, count, ok) in PLAYER_SHAPE.items():
        fr = pl[n].get('frames') if isinstance(pl[n], dict) else None
        need(isinstance(fr, list) and len(fr) == count, '%s: needs %d frame%s' % (n, count, 's'[:count > 1]))
        for i, f in enumerate(fr, 1):
            need(isinstance(f, list) and len(f) == rows and all(
                isinstance(r, str) and len(r) == cols and all(ch in ok for ch in r) for r in f),
                '%s frame %d: needs %d rows of %d of the characters %s' % (n, i, rows, cols, ok))
    return doc

def load(path=FILE):
    try:
        with open(path, encoding='utf-8') as f: return check(json.load(f))
    except ValueError as e: raise SpriteError('%s is not valid JSON: %s' % (path, e))

def chars(a):
    """character bitmaps in the order the game expects: per frame, left to right, top to bottom"""
    out = []
    for f in a['frames']:
        bits = []
        for r in f:
            v = 0
            for ch in r: v = v << 2 | MULTI.index(ch) if a['multicolour'] else v << 1 | HIRES.index(ch)
            bits.append(v)
        for y in range(0, a['height'], 8):
            for x in range(a['width'] - 8, -1, -8): out.append([bits[y + k] >> x & 255 for k in range(8)])
    return out

def player_columns(rows):
    """multicolour image -> left column of bytes, then right"""
    v = [[sum(MULTI.index(ch) << 6 - 2 * k for k, ch in enumerate(r[x:x + 4])) for r in rows] for x in (0, 4)]
    return v[0] + v[1]

def to_asm(doc):
    """returns (symbols, include files) for assemble()"""
    size = {a['id']: len(chars(a)) for a in doc['aliens']}
    best = {0: []}                      # fill the high area as full as possible
    for n in IDS:
        for t, s in list(best.items()):
            if t + size[n] <= HIGH_CHARS: best.setdefault(t + size[n], s + [n])
    high = best[max(best)]; low = [n for n in IDS if n not in high]
    by = {a['id']: a for a in doc['aliens']}
    def text(names):
        o = []
        for n in names:
            o.append('im_' + n)
            o += ['        .byte ' + ','.join('$%02X' % b for b in c) for c in chars(by[n])]
        return '\n'.join(o)
    syms = {'N_LOW': sum(size[n] for n in low), 'HIGH_PAD': 8 * (HIGH_CHARS - max(best))}
    for a in doc['aliens']:
        syms['SHAPE_' + a['id'].upper()] = (len(a['frames']) - 1 | (4 if a['width'] == 16 else 0) |
                                            (8 if a['height'] == 16 else 0) | (16 if a['multicolour'] else 0) |
                                            (32 if speed(a) == 'half' else 0))
        syms['BOMBS_' + a['id'].upper()] = (a['bombs'] or 256) - 1     # random mask, $FF = never
        syms['COUNT_' + a['id'].upper()] = a['count']
    order = [a['id'].upper() for a in doc['aliens']]                   # level order
    syms['WAVE_DART'] = order.index('DART')
    tables = []
    for label, entry in (('wv_type', 'SHAPE_%s'), ('wv_bombs', 'BOMBS_%s'), ('wv_count', 'COUNT_%s'),
                         ('wv_grace', 'GRACE_%s'), ('wv_start', 'START_%s'), ('wv_image', '(im_%s-$1800)/8'),
                         ('wv_ailo', '<AI_%s'), ('wv_aihi', '>AI_%s')):
        tables.append(label)
        tables += ['        .byte ' + entry.replace('%s', n.lower() if label == 'wv_image' else n) for n in order]
    pl = doc.get('player', PLAYER)
    data = lambda b: '\n'.join('        .byte ' + ','.join('$%02X' % v for v in b[i:i + 12]) for i in range(0, len(b), 12))
    boom = [player_columns(f) for f in pl['explosion']['frames']]
    inc = {'ship': data(sum((player_columns(f) + [0] * 12 for f in pl['ship']['frames']), [])),
           'boom_a': data(boom[0] + boom[1]), 'boom_b': data(boom[2] + boom[3]),
           'life': data([int(r.replace('.', '0').replace('#', '1'), 2) for r in pl['life']['frames'][0]])}
    return syms, {**inc, 'images_low': text(low), 'images_high': text(high), 'wave_tables': '\n'.join(tables)}
