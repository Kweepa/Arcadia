"""Compressor for unpacker.asm (a ZX0-style format).

The data is a series of blocks: literals, a repeat from the previous offset, or a repeat
from a new offset.  One bit chooses the next block:
  after literals:   0 repeat, previous offset     1 repeat, new offset
  after a repeat:   0 literals                    1 repeat, new offset
Literals: length, then the bytes.  Previous offset: length.  New offset: high part + 1 (256
ends the data), a byte holding the low 7 bits inverted and the first bit of the length,
then the rest of (length - 1).  Numbers are interleaved Elias gamma codes: 0 and a data bit for
each bit after the leading 1, then a 1.  Whole bytes sit between the bits that are read
before and after them.
"""

STATES = 5                              # how many alternatives to follow at each position

def pack(data):
    """returns (packed bytes, progress); progress: (bytes written, packed bytes read) after
    each block, to check for overlap when unpacking in place"""
    n = len(data)
    G = [0] + [2 * v.bit_length() - 1 for v in range(1, n + 2)]
    # reach[i][off]: how far data[i:] repeats data[i-off:]; kept for the previous offset
    def reach(i, off):
        m = i
        while m < n and data[m] == data[m - off]: m += 1
        return m - i
    seen = {}
    lit = [[] for _ in range(n + 1)]    # (bits, offset, run, base, came from)
    rep = [[] for _ in range(n + 1)]    # (bits, offset, length, new?, came from)
    def best(states):
        out = []; offs = set()
        for s in sorted(states, key=lambda s: s[0]):
            if s[1] not in offs:
                offs.add(s[1]); out.append(s)
                if len(out) == STATES: break
        return out
    # The first block is always literals, without the bit.  Offset 0: no previous offset yet.
    lit[1] = [(1 + 8, 0, 1, 0, None)]
    seen.setdefault(data[0], []).append(0)
    for i in range(1, n):
        L = lit[i] = best(lit[i]); R = rep[i] = best(rep[i])
        for s in L:                     # one more literal
            run = s[2] + 1
            lit[i + 1].append((s[3] + G[run] + 8 * run, s[1], run, s[3], s[4]))
            for k in range(1, reach(i, s[1]) + 1 if s[1] else 0): rep[i + k].append((s[0] + 1 + G[k], s[1], k, False, s))
        for s in R: lit[i + 1].append((s[0] + 1 + 1 + 8, s[1], 1, s[0] + 1, s))
        s = min(L + R, key=lambda s: s[0])
        done = 1; key = data[i:i + 2]
        for p in reversed(seen.get(key, [])):
            m = reach(i, i - p)
            if m > done:
                base = s[0] + 1 + G[(i - p - 1 >> 7) + 1] + 7
                for k in range(done + 1, m + 1): rep[i + k].append((base + G[k - 1], i - p, k, True, s))
                done = m
                if i + m == n: break
        seen.setdefault(key, []).append(i)
        if i == 1: seen.setdefault(data[0:2], []).insert(0, 0)
    s = min(lit[n] + rep[n], key=lambda s: s[0])
    blocks = []; end = n
    while s:
        if len(s) == 5 and s[3] is not True and s[3] is not False: blocks.append(('lit', end - s[2], s[2], 0)); end -= s[2]
        else: blocks.append(('new' if s[3] else 'rep', end - s[2], s[2], s[1])); end -= s[2]
        s = s[4]
    assert end == 0
    out = bytearray(); at = [None, 0]   # position of the byte being filled with bits, bits left
    def bit(b):
        if not at[1]: at[0] = len(out); at[1] = 8; out.append(0)
        at[1] -= 1; out[at[0]] |= b << at[1]
    def number(v, first=None):
        """first: position of a byte whose lowest bit takes the first bit of the number"""
        bits = []
        for k in range(v.bit_length() - 2, -1, -1): bits += [0, v >> k & 1]
        bits.append(1)
        if first is not None: out[first] |= bits.pop(0)
        for b in bits: bit(b)
    progress = []; first = True
    for kind, pos, size, off in reversed(blocks):
        if not first: bit(kind == 'new')
        first = False
        if kind == 'lit': number(size); out += data[pos:pos + size]
        elif kind == 'rep': number(size)
        else:
            number((off - 1 >> 7) + 1); out.append((~(off - 1) & 127) << 1); number(size - 1, len(out) - 1)
        progress.append((pos + size, len(out)))
    bit(1); number(256)
    assert unpack(out) == bytes(data), 'the packed data does not unpack correctly'
    return bytes(out), progress

def unpack(packed):
    """the same steps as unpacker.asm, to check the result"""
    out = bytearray(); at = 0; mask = 0; cur = 0; off = None
    def byte():
        nonlocal at
        at += 1; return packed[at - 1]
    def bit():
        nonlocal mask, cur
        if not mask: cur = byte(); mask = 128
        b = int(cur & mask != 0); mask >>= 1; return b
    def number(b=None):
        v = 1
        if b is None: b = bit()
        while not b: v = v * 2 + bit(); b = bit()
        return v
    def copy(n):
        for _ in range(n): out.append(out[len(out) - off])
    while True:
        for _ in range(number()): out.append(byte())
        new = bit()
        if not new: copy(number()); new = bit()
        while new:
            high = number()
            if high == 256: return bytes(out)
            low = byte(); off = (high - 1 << 7) + (~(low >> 1) & 127) + 1
            copy(number(low & 1) + 1); new = bit()
