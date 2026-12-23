"""Compressor for the bit format used by unpacker.asm (Pucrunch style, 2-bit escape)."""

def num(v):                       # Elias-gamma style number, 1-255
    k = v.bit_length() - 1
    return '1' * k + ('0' if k < 7 else '') + (format(v - (1 << k), '0%db' % k) if k else '')

def b(v, n): return format(v, '0%db' % n)

def pack(data):
    """returns (packed bytes, first escape code, run byte table of 31 entries, progress)
    progress: (bytes written, packed bytes read) after each step, to check for overlap"""
    n = len(data)
    freq = {}
    i = 0
    while i < n:
        j = i
        while j < n and data[j] == data[i]: j += 1
        if j - i > 1: freq[data[i]] = freq.get(data[i], 0) + 1
        i = j
    table = sorted(freq, key=lambda x: (-freq[x], x))[:31]
    rank = {v: i + 1 for i, v in enumerate(table)}
    def run(v, c):
        s = '111'[:0]
        L = c - 1
        if L < 128: s = num(L)
        else: s = num(128 | (L & 255) >> 1) + str(L & 1) + num((L >> 8) + 1)
        return '011' + s + (num(rank[v]) if v in rank else num(32 | v >> 3) + b(v & 7, 3))
    # candidate (length, bits after the escape code) at each position
    seen = {}; cand = []
    for i in range(n):
        c = []
        j = i
        while j < n and data[j] == data[i]: j += 1
        for L in range(2, j - i + 1): c.append((L, run(data[i], L)))
        best = 1
        if i + 1 < n:
            key = data[i:i + 2]
            for p in reversed(seen.get(key, [])):
                m = 2
                while m < 256 and i + m < n and data[p + m] == data[i + m]: m += 1
                o = i - p
                for L in range(best + 1, m + 1):
                    if L == 2:
                        if o <= 256: c.append((2, '00' + b(-o & 255, 8)))
                    else: c.append((L, num(L - 1) + num((o - 1 >> 8) + 1) + b(-o & 255, 8)))
                best = max(best, m)
            seen.setdefault(key, []).append(i)
        cand.append(c)
    # shortest path, working backwards; state = current escape code
    INF = 1 << 60
    cost = [[INF] * 4 for _ in range(n)] + [[0] * 4]
    step = [[None] * 4 for _ in range(n)]
    for i in range(n - 1, -1, -1):
        top = data[i] >> 6
        for e in range(4):
            best = None
            if top != e: best = (8 + cost[i + 1][e], 1, b(data[i], 8), e)
            else:
                for f in range(4):
                    t = (13 + cost[i + 1][f], 1, b(e, 2) + '010' + b(f, 2) + b(data[i] & 63, 6), f)
                    if best is None or t[0] < best[0]: best = t
            for L, s in cand[i]:
                t = 2 + len(s) + cost[i + L][e]
                if t < best[0]: best = (t, L, b(e, 2) + s, e)
            cost[i][e] = best[0]; step[i][e] = best[1:]
    first = min(range(4), key=lambda e: cost[0][e])
    out = []; i = 0; e = first; bits = 0; progress = []
    while i < n:
        L, s, e = step[i][e]; out.append(s); i += L; bits += len(s)
        progress.append((i, (bits + 7) // 8))
    out = ''.join(out) + b(e, 2) + num(2) + num(255)
    out += '0' * (-len(out) % 8)
    return bytes(int(out[k:k + 8], 2) for k in range(0, len(out), 8)), first, (table + [0] * 31)[:31], progress
