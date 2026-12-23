#!/usr/bin/env python3
"""Minimal 6502 assembler for the listings in this folder.

usage: python asm6502.py source.asm output.prg [reference.prg]

Supports a 64tass-style subset: labels, name = value, * = addr, .byte, .word, .fill,
.align, .include, .logical/.here, .if/.else/.endif, .cerror, @w, # < > + - * / ( ) and $hex, %binary, decimal.  With a reference file
it reports whether the output is byte-for-byte identical.
"""
import re, sys

TABLE = {}
def _build():
    rows = {
     'ora':'01 izx 05 zp 09 imm 0d abs 11 izy 15 zpx 19 aby 1d abx','and':'21 izx 25 zp 29 imm 2d abs 31 izy 35 zpx 39 aby 3d abx',
     'eor':'41 izx 45 zp 49 imm 4d abs 51 izy 55 zpx 59 aby 5d abx','adc':'61 izx 65 zp 69 imm 6d abs 71 izy 75 zpx 79 aby 7d abx',
     'sta':'81 izx 85 zp 8d abs 91 izy 95 zpx 99 aby 9d abx','lda':'a1 izx a5 zp a9 imm ad abs b1 izy b5 zpx b9 aby bd abx',
     'cmp':'c1 izx c5 zp c9 imm cd abs d1 izy d5 zpx d9 aby dd abx','sbc':'e1 izx e5 zp e9 imm ed abs f1 izy f5 zpx f9 aby fd abx',
     'asl':'06 zp 0a acc 0e abs 16 zpx 1e abx','rol':'26 zp 2a acc 2e abs 36 zpx 3e abx','lsr':'46 zp 4a acc 4e abs 56 zpx 5e abx',
     'ror':'66 zp 6a acc 6e abs 76 zpx 7e abx','stx':'86 zp 8e abs 96 zpy','ldx':'a2 imm a6 zp ae abs b6 zpy be aby',
     'dec':'c6 zp ce abs d6 zpx de abx','inc':'e6 zp ee abs f6 zpx fe abx','bit':'24 zp 2c abs','sty':'84 zp 8c abs 94 zpx',
     'ldy':'a0 imm a4 zp ac abs b4 zpx bc abx','cpy':'c0 imm c4 zp cc abs','cpx':'e0 imm e4 zp ec abs','jmp':'4c abs 6c ind','jsr':'20 abs'}
    for k, v in rows.items():
        p = v.split(); TABLE[k] = {p[i+1]: int(p[i], 16) for i in range(0, len(p), 2)}
    for k, v in dict(bpl=0x10,bmi=0x30,bvc=0x50,bvs=0x70,bcc=0x90,bcs=0xb0,bne=0xd0,beq=0xf0).items(): TABLE[k] = {'rel': v}
    for k, v in dict(brk=0,php=8,clc=0x18,plp=0x28,sec=0x38,rti=0x40,pha=0x48,cli=0x58,rts=0x60,pla=0x68,sei=0x78,dey=0x88,txa=0x8a,tya=0x98,
                     txs=0x9a,tay=0xa8,tax=0xaa,clv=0xb8,tsx=0xba,iny=0xc8,dex=0xca,cld=0xd8,inx=0xe8,nop=0xea,sed=0xf8).items(): TABLE[k] = {'imp': v}
_build()

def assemble(text, defines=None, includes=None):
    text = re.sub(r'(?m)^\s+\.include "(\w+)".*$', lambda m: (includes or {})[m[1]], text)
    syms = dict(defines or {})
    def ev(e, final):
        e = e.strip()
        if e[0] == '<': return ev(e[1:], final) & 255
        if e[0] == '>': return ev(e[1:], final) >> 8 & 255
        def sub(m):
            t = m[0]
            if t[0] == '$': return str(int(t[1:], 16))
            if t[0] == '%': return str(int(t[1:], 2))
            if t[0].isdigit(): return t
            if t in syms: return str(syms[t])
            if final: raise SystemExit('undefined symbol: ' + t)
            return '65535'
        return int(eval(re.sub(r'[$%]\w+|\w+', sub, e).replace('/', '//'), {'__builtins__': {}}))
    prev = None; final = False
    while True:                                   # repeat until every label is stable
        errs = []; out = bytearray(); pc = org = None; shift = 0; cond = []
        for no, line in enumerate(text.splitlines(), 1):
            s = line.split(';')[0].rstrip()
            if not s.strip(): continue
            w = s.split(None, 1)
            if w[0] == '.if': cond.append(bool(ev(w[1], final))); continue
            if w[0] == '.else': cond[-1] = not cond[-1]; continue
            if w[0] == '.endif': cond.pop(); continue
            if not all(cond): continue
            m = re.match(r'(\*|\w+)\s*=\s*(.+)$', s.strip())
            if m:
                v = ev(m[2], final)
                if m[1] == '*': pc = v; org = v if org is None else org
                else: syms[m[1]] = v
                continue
            if not s[0].isspace():
                p = s.split(None, 1); syms[p[0]] = pc; s = ' ' + (p[1] if len(p) > 1 else '')
                if not s.strip(): continue
            p = s.split(None, 1); op = p[0].lower(); arg = p[1].strip() if len(p) > 1 else ''
            if op == '.logical': n = ev(arg, final); shift = pc - n; pc = n; continue
            if op == '.here': pc += shift; shift = 0; continue
            if op == '.cerror':
                c, msg = arg.split(',', 1)
                if final and syms == prev and ev(c, final): errs.append('line %d: %s' % (no, msg.strip()))
                continue
            if op in ('.fill', '.align'):
                n = ev(arg, final); n = n if op == '.fill' else -pc % n
                if not 0 <= n < 8192: n = 0
                out += bytes(n); pc += n; continue
            if op == '.byte': b = [ev(x, final) & 255 for x in arg.split(',')]
            elif op == '.word': b = [y for x in arg.split(',') for v in [ev(x, final)] for y in (v & 255, v >> 8 & 255)]
            else:
                modes = TABLE.get(op)
                if modes is None: raise SystemExit('line %d: unknown opcode %s' % (no, op))
                wide = arg.startswith('@w ')      # force 16-bit addressing
                if wide: arg = arg[3:].strip()
                low = arg.lower().replace(' ', '')
                if 'rel' in modes:
                    d = ev(arg, final) - pc - 2
                    if final and syms == prev and not -128 <= d <= 127: errs.append('line %d: branch too far (%d): %s' % (no, d, line.strip()))
                    b = [modes['rel'], d & 255]
                elif not arg: b = [modes['imp']]
                elif low == 'a': b = [modes['acc']]
                elif arg[0] == '#': b = [modes['imm'], ev(arg[1:], final) & 255]
                else:
                    if low.endswith(',x)'): md, e = 'izx', arg[1:arg.rindex(',')]
                    elif low.endswith('),y'): md, e = 'izy', arg[1:arg.index(')')]
                    elif low[0] == '(': md, e = 'ind', arg[1:-1]
                    elif low.endswith(',x'): md, e = 'x', arg[:arg.rindex(',')]
                    elif low.endswith(',y'): md, e = 'y', arg[:arg.rindex(',')]
                    else: md, e = '', arg
                    v = ev(e, final)
                    if md in ('', 'x', 'y'):
                        z = 'zp' + md; md = 'abs' if md == '' else 'ab' + md
                        if not wide and 0 <= v < 256 and z in modes: md = z
                    b = [modes[md], v & 255] + ([v >> 8 & 255] if md in ('abs', 'abx', 'aby', 'ind') else [])
            out += bytes(b); pc += len(b)
        if final and syms == prev:
            if errs: raise SystemExit('\n'.join(errs))
            if defines is not None: defines.update(syms)
            return org, bytes(out)
        final = True; prev = dict(syms)

if __name__ == '__main__':
    org, data = assemble(open(sys.argv[1], encoding='utf-8').read())
    prg = bytes([org & 255, org >> 8]) + data
    open(sys.argv[2], 'wb').write(prg)
    print('%s: %d bytes from $%04X' % (sys.argv[2], len(data), org))
    if len(sys.argv) > 3:
        ref = open(sys.argv[3], 'rb').read()
        if ref == prg: print('identical to', sys.argv[3])
        else:
            i = next((i for i, (a, b) in enumerate(zip(ref, prg)) if a != b), min(len(ref), len(prg)))
            print('DIFFERS from %s at $%04X (sizes %d / %d)' % (sys.argv[3], org + i - 2, len(ref), len(prg))); sys.exit(1)
