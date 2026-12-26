"""usage: runs.py [WORD..] ; compares the four programs on the machine, by name
and with sharing, with GHC on the inputs below. The last line for a program
says how many of its runs finished, which checks.list has too: a run that is
given up is compared with nothing.
"""
import ast, os, random, subprocess, sys, zlib
from ask import *
LIMIT = 3_000_000
rng = random.Random(45); GHC = (os.environ.get('GHC_TREE') or H + '/../../ghc') + '/_build/stage1/bin/ghc'
def ghci(folder, mods, lines, flags=()):
    os.makedirs(MADE + '/work/hs', exist_ok=True)
    s = f':load {" ".join("*" + m for m in mods)}\n:module + {" ".join("*" + m for m in mods)}\n' + '\n'.join(lines)
    outs = [subprocess.run([H + '/on', GHC, '--interactive', '-ignore-dot-ghci', '-v0', *o, '-w', '-package-env', '-', '-clear-package-db', '-global-package-db', '-XMultiWayIf', *flags], cwd=folder, input=s, capture_output=True, text=True) for o in (['-O0'], ['-fno-unoptimized-core-for-interpreter', '-O1'])]; r = outs[0]
    if outs[1].stdout != r.stdout: print('GHC AT -O1 OTHERWISE', [(a, b) for a, b in zip(outs[1].stdout.splitlines(), r.stdout.splitlines()) if a != b][:3], outs[1].stderr[:300])
    if r.stderr: print(r.stderr[:500])
    return [ast.literal_eval(l) for l in r.stdout.splitlines() if l.strip()]
# for each program: the runs, those that finish, those that are wrong
total = {}
def compare(name, program, cases, want, show, ways=(False, True)):
    """WANT is the result of GHC. A run is given up after LIMIT steps. WAYS:
    without sharing (False), with it (True), or both.
    """
    said = []; want = list(want)
    for shared in ways:
        ends = steps = wrong = 0
        for e, (v, n), w in zip(cases, run(f'{MADE}/programs/{program}/antt/src/Program.antt', cases, shared, LIMIT), want, strict=True):
            if v is None: continue
            ends += 1; steps += n; v = v if v in ('raise', 'stuck') else show(v)
            if v != w: wrong += 1; print('WRONG', name, 'shared' if shared else 'by name', str(v)[:120], '| GHC', str(w)[:120])
        total[program] = [a + b for a, b in zip(total.get(program, [0, 0, 0]), (len(cases), ends, wrong))]
        said.append(f'{"shared" if shared else "by name"}: {ends} end, {wrong} wrong, {steps} steps')
    print(f'{name}: {len(cases)} inputs;', '; '.join(said), flush=True)
# the decoder
streams = []
for i in range(24):
    data = bytes(rng.randrange(256) for _ in range(rng.choice([0, 1, 2, 3, 5, 8])))
    c = zlib.compressobj(0); s = bytearray(c.compress(data) + c.flush())
    if i % 4 == 1: at = rng.randrange(len(s)); s[at] ^= 1 << rng.randrange(8)
    if i % 4 == 2: del s[rng.randrange(len(s)):]
    if i % 4 == 3: s.append(rng.randrange(256))
    streams.append(bytes(s))
def packed(data, strategy): c = zlib.compressobj(9, zlib.DEFLATED, 15, 9, strategy); return c.compress(data) + c.flush()
letter = random.Random(56); huffman = [packed(b, zlib.Z_FIXED) for b in (b'', b'a', b'hello, hello')] + [packed(bytes(letter.choice(b'abc') for _ in range(120)), zlib.Z_DEFAULT_STRATEGY)]
huffman += [huffman[2][:-5], huffman[2][:3] + bytes([huffman[2][3] ^ 8]) + huffman[2][4:], huffman[3][:20], huffman[3][:-1] + bytes([huffman[3][-1] ^ 1]), huffman[3] + b'!']
decoded = lambda ss: ghci(H + '/programs', ['Zlib'], [f'print (prototype {list(s)})' for s in ss], ['-XGHC2024'])
decodes = lambda s: app(top('z`prototype'), lst([word8(b) for b in s]))
showz = lambda v: ([b[1][0] for b in aslist(v[1][0])], v[1][1][1][0])
if 'zlib' in sys.argv or len(sys.argv) == 1:
    compare('zlib, stored', 'zlib', list(map(decodes, streams)), decoded(streams), showz)
    # by name not even the empty one finishes
    LIMIT = 600_000_000; compare('zlib, Huffman codes', 'zlib', list(map(decodes, huffman)), decoded(huffman), showz, (True,)); LIMIT = 3_000_000
if 'fill' in sys.argv or len(sys.argv) == 1:
    ins = [(w, [rng.randrange(9) for _ in range(k)]) for w in (0, 5, 10, 20) for k in (0, 1, 4, 9)]
    want = ghci(H + '/programs', ['Fill'], [f'print (fill {w} {ws})' for w, ws in ins], ['-XGHC2024'])
    compare('fill', 'fill', [app(top('z`fill'), nat(w), lst(list(map(nat, ws)))) for w, ws in ins], want, lambda v: [aslist(x) for x in aslist(v)])
if 'lazy' in sys.argv or len(sys.argv) == 1:
    for f, ns in (('fib', [0, 1, 2, 5, 10, 14, 100]), ('prime', [0, 1, 2, 5, 10, 20]), ('crossedPrime', [0, 1, 2, 5, 10, 20])):
        want = ghci(H + '/programs', ['Lazy'], [f'print ({f} {n})' for n in ns], ['-XGHC2024'])
        compare('lazy, ' + f, 'lazy', [app(top('z`' + f), nat(n)) for n in ns], want, lambda v: v)
if 'chess' in sys.argv or len(sys.argv) == 1:
    kinds = ['King', 'Queen', 'Rook', 'Bishop', 'Knight', 'Pawn']; pair = lambda a, b: con(0, a, b); sq = lambda s: pair(int_(s[0]), int_(s[1]))
    moves, moved, at_, piece_, check, checked = [], [], [], [], [], []
    for i in range(20):
        n = rng.randrange(0, 14); sqs = rng.sample([(x, y) for x in range(1, 9) for y in range(1, 9)], n); k = rng.randrange(n + 1)
        ps = [(rng.randrange(6), s) for s in sqs]; at = rng.choice(sqs) if sqs and i % 2 else (rng.randrange(1, 9), rng.randrange(1, 9)); c = rng.randrange(2)
        hs = lambda s: '[' + ', '.join(f'({kinds[a]}, {b})' for a, b in s) + ']'; ls = lambda s: lst([pair(con(a), sq(b)) for a, b in s])
        ps[:0] = [(0, (1 + i % 8, 1 + i % 3))]; ps.append((0, (8 - i % 8, 8 - i % 3))); k += 1; bd = con(0, ls(ps[:k]), ls(ps[k:])); hb = f'(Board {hs(ps[:k])} {hs(ps[k:])})'; col = ['Black', 'White'][c]
        for f in ('rookmoves', 'queenmoves', 'kingmoves', 'knightmoves'): moves.append(app(top('z`' + f), con(c), sq(at), bd)); moved.append(f'print (moves ({f} {col} {at} {hb}))')
        at_.append(app(top('Board`pieceAt'), bd, sq(at))); piece_.append(f'print (piece (pieceAt {hb} {at}))')
        check.append(app(top('z`kingincheck'), con(c), bd)); checked.append(f'print (fromEnum (kingincheck {col} {hb}))')
    defs = ['let { place k = case k of { King -> 1; Queen -> 2; Rook -> 3; Bishop -> 4; Knight -> 5; Pawn -> 6 }; piece Nothing = 0; piece (Just (c, k)) = place k + (case c of { Black -> 10; White -> 20 }) }',
            'let { moves :: [Move] -> [((Int, Int), Int, Int)]; moves [] = []; moves (Move sq a b : ms) = (sq, piece a, piece b) : moves ms }']
    piece = lambda v: 0 if v[0] == 0 else v[1][0][1][1][0] + 1 + (v[1][0][1][0][0] + 1) * 10
    num = lambda v: v[1][0]; ask = lambda texts: ghci(H + '/programs', ['Board', 'Move'], defs + texts, ['-XHaskell2010'])
    compare('chess, moves', 'chess', moves, ask(moved), lambda v: [((num(m[1][0][1][0]), num(m[1][0][1][1])), piece(m[1][1]), piece(m[1][2])) for m in aslist(v)])
    compare('chess, pieceAt', 'chess', at_, ask(piece_), piece)
    compare('chess, kingincheck', 'chess', check, ask(checked), lambda v: v[0])
if not total: sys.exit(f'no program is run: {sys.argv[1:]}')
for p, (runs, ends, wrong) in total.items(): print(f'{p}: {ends} of {runs} runs end, {wrong} wrong')
sys.exit(any(wrong for _, _, wrong in total.values()))
