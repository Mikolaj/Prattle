"""usage: decoder.py                      compares the decoder with zlib
       decoder.py streams              only makes the streams and prints
                                       what zlib says of them, without GHC
       decoder.py faults [WORDS ...]   plants each of the faults below in a
                                       copy of the decoder, and prints at
                                       which stream each is noticed; WORDS:
                                       only faults with these in their name

The decoder is programs/Zlib.hs, compiled by GHC at -O1; zlib is the one of
this Python. They are compared on streams that are made here, right and wrong
ones.

Runs.py compares the machine with GHC on the same Haskell, so it does not
notice a fault of the decoder. Here zlib is the reference. The decoder and
zlib agree in these cases:

- zlib decodes the stream, nothing follows the end of the stream, and the
decoder returns the same bytes and the status 0;
- zlib refuses the stream, or the stream is cut short, or something follows
its end, and the decoder returns no byte and the status 2.

An exception, no answer in time and a program that ends early never count as
agreement.

The seed is fixed. For each sort of streams it prints how many zlib accepts
and how many it refuses. The table has for each sort what zlib has to say,
`right` or words from its reason, so a stream that is refused for another
reason than the intended one is noticed. The last line is `decoder: N
streams, M of them refused by zlib, 0 different`. It ends with an error if a
stream is DIFFERENT, if a sort has no stream, or if zlib does not say what
the table says.

With `faults` the last line is `N faults noticed`, and it ends with an error
if a fault is not noticed. The decoder without a fault has to agree with zlib
up to the last stream that was needed.

Two changes are not among the faults, since no stream can show them. Without
the test that symbol 256 has a word, a block never ends, so the stream is
refused all the same. And if the absent words are counted as words of 0 bits,
the first word of n bits grows by a multiple of 2 ^ n, which `msb n` ignores.
"""
import collections, os, random, select, subprocess, sys, time, zlib
from ask import H, MADE
D = MADE + '/decoder'; GHC = (os.environ.get('GHC_TREE') or H + '/../../ghc') + '/_build/stage1/bin/ghc'; rng = random.Random(20261224)

# Blocks written bit by bit, from RFC 1951. The meaning of a symbol is left to
# zlib: this code only has the number of extra bits of each symbol, and the
# first distance of each symbol for distances.
ORDER = [16, 17, 18, 0, 8, 7, 9, 6, 10, 5, 11, 4, 12, 3, 13, 2, 14, 1, 15]
FIXED = [8] * 144 + [9] * 112 + [7] * 24 + [8] * 8, [5] * 32
# a code with a word for each of the 19 symbols for lengths
FLAT = [4] * 13 + [5] * 6
length_bits = lambda s: 0 if s < 265 or s == 285 else (s - 261) // 4
distance_bits = lambda d: max(0, d // 2 - 1)
first_distance = lambda d: d + 1 if d < 4 else (2 + d % 2) * 2 ** (d // 2 - 1) + 1
ends = lambda k: sorted({0, 2 ** k - 1})  # k extra bits, all 0 or all 1

def number(v, k): return [v >> i & 1 for i in range(k)]
def word(lengths, s):
    "the word of the symbol s in the code with these lengths, which may also have too few or too many words"
    v = last = 0
    for n, t in sorted((n, t) for t, n in enumerate(lengths) if n):
        v <<= n - last; last = n
        if t == s: return [v >> i & 1 for i in reversed(range(n))]
        v += 1
def symbols(codes, items):
    """The bits of the items and of the end of the block. An item is a literal
    or a match; a match has its length and its distance, each as a symbol and
    its extra bits.
    """
    out = []
    for i in [*items, 256]:
        if isinstance(i, int): out += word(codes[0], i)
        else: s, e, d, f = i; out += word(codes[0], s) + number(e, length_bits(s)) + word(codes[1], d) + number(f, distance_bits(d))
    return out
def fixed(items, final=1): return [final, 1, 0] + symbols(FIXED, items)
def dynamic(codes, items=(), final=1, lengths=FLAT, plan=None, bits=None):
    """A block with its own codes. CODES: the lengths of the words for literals
    and for distances. PLAN: the symbols that encode these lengths, 16
    to 18 as (symbol, extra bits); by default each length is encoded
    separately. BITS replaces the encoded ITEMS.
    """
    n = max([4] + [i + 1 for i, s in enumerate(ORDER) if lengths[s]]); out = [final, 0, 1] + number(len(codes[0]) - 257, 5) + number(len(codes[1]) - 1, 5) + number(n - 4, 4)
    for s in ORDER[:n]: out += number(lengths[s], 3)
    for p in codes[0] + codes[1] if plan is None else plan: s, e = p if isinstance(p, tuple) else (p, 0); out += word(lengths, s) + number(e, {16: 2, 17: 3, 18: 7}.get(s, 0))
    return out + (symbols(codes, items) if bits is None else bits)
def stored(data, final=1, before=(), pad=0, complement=None):
    out = [*before, final, 0, 0]; out += [pad] * (-len(out) % 8); n = len(data)
    return out + number(n, 16) + number(65535 - n if complement is None else complement, 16) + [b for x in data for b in number(x, 8)]
def head(cmf): return bytes([cmf, -cmf * 256 % 31])
def whole(bits, first=head(0x78)):
    """A stream of these blocks. Where zlib refuses them, the checksum is that
    of the bytes before the error, so that a decoder which misses the error
    may well accept the stream.
    """
    raw = bytes(sum(b << i for i, b in enumerate(bits[at:at + 8])) for at in range(0, len(bits), 8)); out = b''
    try: out = zlib.decompressobj(-15).decompress(raw)
    except zlib.error:
        d = zlib.decompressobj(-15)
        try:
            for i in range(len(raw)): out += d.decompress(raw[i:i + 1])
        except zlib.error: pass
    return first + raw + zlib.adler32(out).to_bytes(4, 'big')
def code(size, words): return [words.get(s, 0) for s in range(size)]
def random_code(n, size, needed=()):
    """A complete code of n words of at most 15 bits, or one word of 1 bit, for
    the symbols that are NEEDED and randomly chosen others.
    """
    leaves = [1] if n == 1 else [1, 1]
    while len(leaves) < n: i = rng.choice([i for i, k in enumerate(leaves) if k < 15]); leaves[i] += 1; leaves.append(leaves[i])
    rng.shuffle(leaves); return code(size, dict(zip([*needed, *rng.sample([s for s in range(size) if s not in needed], n - len(needed))], leaves)))
def packed(data, level=9, window=15, strategy=zlib.Z_DEFAULT_STRATEGY, pause=None):
    c = zlib.compressobj(level, zlib.DEFLATED, window, 9, strategy); return c.compress(data) + (c.flush(pause) if pause else b'') + c.flush()
def content():
    n = rng.choice([0, 1, 5, 40, 300, 700])
    return rng.choice([bytes(rng.randrange(256) for _ in range(n)), bytes(rng.choice(b'ab') for _ in range(n)), b'a' * n, (b'the quick brown fox %d ' % n * 100)[:n]])
def flipped(s, at): t = bytearray(s); t[at // 8] ^= 1 << at % 8; return bytes(t)

# for each NAME the streams, and what zlib has to say about them: `right`, words
# from its reason, `both` if it accepts some and refuses some, `any` if this
# depends on chance
sorts = {}
def sort(name, want, streams): assert name not in sorts; sorts[name] = want, list(streams)
def make():
    """Small streams come first and random ones last, since a planted fault is
    searched for only up to the first stream that shows it.
    """
    # the length 3 at the distance 1
    noise = bytes(rng.randrange(256) for _ in range(40000)); a = whole(fixed([97])); few = [97, 98, 99, 100]; near = (257, 0, 0, 0)
    sort('no bytes, and only a header', 'cut short', [b'', b'\x78', b'\x78\x01'])
    sort('each first byte', 'both', [head(b) + a[2:] for b in range(256)]); sort('each second byte', 'both', [bytes([0x78, b]) + a[2:] for b in range(256)])
    sort('stored, of the lengths 0 to 300', 'right', [whole(stored(noise[:n])) for n in (0, 1, 2, 3, 127, 128, 255, 256, 257, 300)] + [whole(stored(b'ab', 0) + stored(b'', 0) + stored(b'c'))])
    sort('stored after some bits, padded with 0 or 1 to the next byte', 'right', [whole(stored(b'xyz', before=fixed([200] * k, 0), pad=p)) for k in range(8) for p in (0, 1)])
    sort('stored, a bit of the complement changed', 'stored block lengths', [whole(stored(b'abcdefgh', complement=65527 ^ 1 << i)) for i in range(16)])
    sort('a block of the kind 3', 'block type', [whole(b + [1, 1, 1]) for b in ([], stored(b'ab', 0), fixed([97], 0))])
    # 284 with the extra bits 31 is a second word for the length 258
    sort('each length', 'right', [whole(fixed(few + [(s, e, 3, 0)])) for s in range(257, 286) for e in ends(length_bits(s))])
    sort('the symbols 286 and 287, which are not lengths', 'literal/length code', [whole([1, 1, 0] + b + word(FIXED[0], s) + [0] * 20) for s in (286, 287) for b in ([], word(FIXED[0], 97))])
    sort('the symbols 30 and 31, which are not distances', 'distance code', [whole([1, 1, 0] + word(FIXED[0], 97) + word(FIXED[0], 257) + word(FIXED[1], d) + [0] * 40) for d in (30, 31)])
    two = code(257, {97: 1, 256: 1}); three = code(258, {97: 1, 256: 2, 257: 2}); long = code(257, {0: 15, 256: 15} | {96 + n: n for n in range(1, 15)}); every = [8] * 226 + [9] * 60, [5] * 28 + [4] * 2
    sort('codes that are complete, have one word of 1 bit, or have no word', 'right', [whole(dynamic(*x)) for x in [(([0] * 256 + [1], [0]), []), ((two, [0]), [97] * 9), ((long, [0]), [0, *range(97, 111)]),
        (every, [*range(256), near, (285, 0, 7, 1), (284, 31, 0, 0)]), ((three, [1]), [97, near]), ((three, [0, 1]), [97, 97, (257, 0, 1, 0)]), ((three, [1, 1]), [97, near])]])
    sort('codes of literals that are incomplete or have too many words', 'literal/lengths set', [whole(dynamic((c, [0]))) for c in ([8] * 257, *(code(257, w) for w in
        ({256: 2}, {97: 2, 256: 2}, {97: 1, 256: 2}, {256: 15}, {97: 2, 98: 2, 99: 2, 256: 1}, {97: 1, 98: 1, 256: 1}, {97: 1, 98: 2, 99: 2, 256: 15})))])
    sort('codes without a word for the end', 'end-of-block', [whole(dynamic((c, [0]), bits=[0] * 60)) for c in (code(257, {97: 1}), code(257, {97: 1, 98: 1}), [8] * 256 + [0], [0] * 257)])
    sort('codes of distances that are incomplete or have too many words', 'distances set', [whole(dynamic((two, c))) for c in ([2], [2, 2], [1, 2], [0, 15], [1, 1, 1], [1, 2, 2, 15], [4] * 17)])
    sort('a bit with which no word begins', 'code', [whole(dynamic(([0] * 256 + [1], [0]), bits=[1] * 40))] + [whole(dynamic((three, d), bits=word(three, 97) + word(three, 257) + [b] + [0] * 40)) for d, b in (([1], 1), ([0, 1], 1), ([0], 0), ([0], 1))])
    sort('codes of lengths that are incomplete or have too many words', 'code lengths set', [whole(dynamic((two, [0]), lengths=c, plan=[], bits=[0] * 90)) for c in
        ([1] + [0] * 18, [0] * 18 + [1], [2, 2, 2] + [0] * 16, [7] * 19, [1, 1, 1] + [0] * 16, [4] * 17 + [0, 0], [1, 2, 3, 4, 5, 6, 7] + [0] * 12)])
    sort('as few lengths of code lengths as possible', 'right', [whole(dynamic(([0] * (257 - 2 ** n) + [n] * 2 ** n, [0]), [255], lengths=code(19, {0: 1, n: 1}))) for n in range(1, 9)])
    sort('about 286 symbols and 30 distances', 'both', [whole(dynamic((two + [0] * h, [0] * d))) for h in range(27, 32) for d in range(28, 33)])
    # `start` is the plan for the lengths `two`
    zeros = lambda n: [(18, 127)] * (n // 138) + [0] * (n % 138); start = [*zeros(97), 1, *zeros(158), 1]
    def planned(plan, size, items):
        lengths = []
        for p in plan: s, e = p if isinstance(p, tuple) else (p, 0); lengths += [s] if s < 16 else [lengths[-1]] * (3 + e) if s == 16 else [0] * ((3 if s == 17 else 11) + e)
        return whole(dynamic((lengths[:size], lengths[size:]), items, plan=plan))
    sort('runs in the lengths, also from one code into the other', 'right', [planned(*x) for x in [([(18, 86), 1, (18, 127), (18, 9), 1, 0], 257, [97]), ([(17, 7)] * 9 + [(17, 4), 1, (18, 127), (17, 7), (17, 7), 1, 0], 257, [97]), ([*zeros(97), 3, (16, 3), *zeros(152), 3, 0], 257, few),
        ([*start, (17, 2)], 260, [97]), ([*start, (18, 0)], 262, [97]), ([*start, (17, 0)], 257, [97]), ([*zeros(255), 2, (16, 3), 2], 259, [255, 255])]])
    sort('runs beyond the last length, and a run of the length before the first', 'bit length repeat', [whole(dynamic((two, [0]), plan=p)) for p in
        ([(16, 0), *zeros(94), 1, *zeros(158), 1, 0], [(16, 3), *zeros(91), 1, *zeros(158), 1, 0], [*start, (16, 0)], [*start, (17, 0)], [*start, (18, 0)], [*start, (18, 127)], [*start[:-1], (16, 0)])])
    sort('the checksum, each bit changed', 'data check', [flipped(a, len(a) * 8 - 32 + i) for i in range(32)])
    sort('sums near the modulus of the checksum', 'right', [whole(stored(b'\xff' * 256 + bytes([b]))) for b in (238, 239, 240, 241, 255)] + [packed(b'\xff' * 700, 0), whole(stored(bytes(300)))])
    small = [whole(stored(b'ab')), whole(fixed([97, 98, 97, (258, 0, 1, 0)])), planned([*zeros(97), 2, 2, 2, *zeros(156), 3, 3, 1, 1], 258, [97, 98, 99, 98, 97, (257, 0, 1, 0), 99])]
    sort('three small streams, one of each kind of block', 'right', small); sort('each bit of them changed', 'both', [flipped(s, i) for s in small for i in range(len(s) * 8)])
    sort('the same, cut at each byte', 'cut short', [s[:i] for s in small for i in range(len(s))]); sort('something after their end', 'after the end', [s + b for s in small for b in (b'\0', b'\xff', bytes(4), s)])
    sort('each literal, by the fixed code', 'right', [whole(fixed([b])) for b in range(256)]); sort('all literals', 'right', [whole(fixed(range(256)))])
    # the last 20 bytes are a match at the distance 300
    window = bytes(range(256)) + bytes(44) + bytes(range(20))
    sort('a distance beyond the window that the header declares', 'right', [head(0x08) + packed(window)[2:], *(whole(stored(noise[:2 ** (8 + i) + 44], 0) + fixed([(257, 0, 16 + 2 * i, 43)]), head(16 * i + 8)) for i in range(4))])
    sort('5000 symbols in one block', 'right', [packed(bytes(rng.choice(b'ab') for _ in range(5000)), strategy=zlib.Z_HUFFMAN_ONLY)])
    reach = sorted((first_distance(d) + e, d, e) for d in range(30) for e in ends(distance_bits(d)))
    sort('each distance, from the last byte to the first', 'right', [whole(stored(noise[:n], 0) + fixed([(257, 0, d, e)])) for n, d, e in reach])
    sort('each distance, to one byte before the first', 'too far back', [whole(stored(noise[:n - 1], 0) + fixed([(257, 0, d, e)])) for n, d, e in reach])
    sort('the length 258 at the distances 1 and 32768', 'right', [whole(fixed([97, (285, 0, 0, 0)])), whole(stored(noise[:32768], 0) + fixed([(285, 0, 29, 8191)]))])
    sort('stored, of the length 65535', 'right', [whole(stored(bytes(65535)))])
    by_chance = []; changed = []
    for _ in range(150):
        c = ls, ds = random_code(rng.choice([1, 2, 3, 8, 30, 120]), 286, (256,)), random_code(rng.choice([1, 2, 5, 30]), 30); literals, lengths, distances = [s for s in range(256) if ls[s]], [s for s in range(257, 286) if ls[s]], [d for d in range(12) if ds[d]]
        items = [rng.choice(literals)] * rng.choice([0, 1, 70]) if literals else []
        for _ in range(rng.choice([0, 3, 40]) if len(items) == 70 else 0):
            s = rng.choice(lengths + literals); d = rng.choice(distances or [0]); items += [s] if s < 256 else [(s, rng.randrange(2 ** length_bits(s)), d, rng.randrange(2 ** distance_bits(d)))] if distances else []
        plan = ls + ds; plan[rng.randrange(len(plan))] = rng.randrange(16); by_chance.append(whole(dynamic(c, items))); changed.append(whole(dynamic(c, items, plan=plan)))
    sort('random codes', 'right', by_chance); sort('random codes, one length changed', 'both', changed)
    sort('a random header of codes', 'any', [bytes([0x78, 0x9c, 5 | rng.randrange(30) << 3, rng.randrange(8) << 5 | rng.randrange(30), *(rng.randrange(256) for _ in range(60))]) for _ in range(200)])
    made = [packed(content(), level, w, s, rng.choice([None, None, zlib.Z_SYNC_FLUSH, zlib.Z_FULL_FLUSH])) for level in range(10) for w in range(9, 16) for s in (zlib.Z_DEFAULT_STRATEGY, zlib.Z_FILTERED, zlib.Z_HUFFMAN_ONLY, zlib.Z_RLE, zlib.Z_FIXED)]
    sort('made by zlib, at all levels, windows and strategies', 'right', made); some = lambda n: rng.sample(made, n)
    sort('some of these, a bit changed', 'both', [flipped(s, rng.randrange(len(s) * 8)) for s in some(200)])
    sort('some of these, a byte near the front changed', 'both', [s[:k] + bytes([rng.randrange(256)]) + s[k + 1:] for s in some(200) for k in [2 + rng.randrange(min(12, len(s) - 2))]])
    sort('some of these, cut', 'cut short', [s[:rng.randrange(len(s))] for s in some(200)]); sort('some of these, and a byte after them', 'after the end', [s + bytes([rng.randrange(256)]) for s in some(50)])

def zlibs(s):
    """the result of zlib for a stream: the bytes, or None and the reason"""
    d = zlib.decompressobj()
    try: out = d.decompress(s)
    except zlib.error as e: return None, str(e).split(': ')[-1]
    return (None, 'cut short') if not d.eof else (None, 'something after the end') if d.unused_data else (out, '')
def judge():
    """All streams, each with its sort and the result of zlib; and whether zlib
    agrees with the table.
    """
    out = []; agree = True; reasons = collections.Counter()
    for name, (want, streams) in sorts.items():
        said = [zlibs(s) for s in streams]; out += [(name, s, r) for s, (r, _) in zip(streams, said)]; right = sum(r is not None for r, _ in said); reasons.update(why for r, why in said if r is None)
        off = [f'{s[:40].hex()} is {why or "right"}' for s, (r, why) in zip(streams, said) if want not in ('both', 'any') and (why != '' if want == 'right' else want not in why)]
        ok = streams and not off and (want != 'both' or 0 < right < len(streams)); agree = agree and bool(ok)
        print(f'{name}: {len(streams)} streams, zlib takes {right} and refuses {len(streams) - right}' + ('' if ok else f'; NOT AS THE TABLE SAYS, {want}: {len(off)} otherwise, {"; ".join(off[:3])}'))
    print('why zlib refuses:', ', '.join(f'{why} {n}' for why, n in reasons.most_common()), flush=True); return out, agree

# the faults: a name, and one or more changes, each a piece of the decoder's
# source that occurs there once, and its replacement
faults = [
    ('a number of the lengths', ('35, 43, 51, 59\n  , 67', '35, 43, 51, 59\n  , 68')), ('a number of the distances', ('12289, 16385, 24577', '12289, 16384, 24577')),
    ('the extra bits of a length', ('4, 4, 4, 4, 5, 5, 5, 5, 0 ]', '4, 4, 4, 4, 5, 5, 5, 4, 0 ]')), ('the extra bits of a distance', ('11, 11, 12, 12, 13, 13', '11, 11, 12, 12, 13, 12')),
    ('the order of the code lengths', ('14, 1, 15]', '14, 15, 1]')), ('the lengths of the fixed code', ('(144, 112, 24, 8)', '(143, 113, 24, 8)')),
    ('the last length', ('guard (k <= 28)', 'guard (k <= 29)')), ('the last distance', ('guard (k <= 29)', 'guard (k <= 31)')),
    ('a distance beyond the first byte', ('guard (distance <= size out)', 'guard (distance <= size out + 1)')), ('no distance to the first byte', ('guard (distance <= size out)', 'guard (distance < size out)')),
    ('a match that is copied at once', ('copyBack n distance out =\n  copyBack (n - 1) distance\n           (out ++ [genericIndex out (size out - distance)])', 'copyBack n distance out =\n  out ++ genericTake n (genericDrop (size out - distance) out)')),
    ('at most 4096 bytes in a block with codes', ('  go out = do\n', '  go out = do\n    guard (size out <= 4096)\n')),
    ('no distance beyond the declared window', ('inflate bytes\n  guard', 'inflate (2 ^ (cmf `div` 16 + 8)) bytes\n  guard'), ('inflate :: [Word8]', 'inflate :: Natural -> [Word8]'), ('inflate bytes = do', 'inflate window bytes = do'), ('(blocks [])', '(blocks window [])'),
        ('blocks :: [Word8]', 'blocks :: Natural -> [Word8]'), ('blocks before = do', 'blocks window before = do'), ('block kind before', 'block window kind before'), ('else blocks out', 'else blocks window out'),
        ('block :: Natural', 'block :: Natural -> Natural'), ('block 0 out', 'block _ 0 out'), ('block 1 out = symbols', 'block window 1 out = symbols window'), ('block 2 out', 'block window 2 out'), ('  symbols literals distances out', '  symbols window literals distances out'),
        ('block _ _ = empty', 'block _ _ _ = empty'), ('symbols :: [Natural]', 'symbols :: Natural -> [Natural]'), ('symbols literals distances = go', 'symbols window literals distances = go'), ('guard (distance <= size out)', 'guard (distance <= size out && distance <= window)')),
    ('no bits skipped before a stored block', ('count (left `mod` 8) next', 'count 0 next')), ('the complement of a stored length', ('total + complement == 65535', 'total + complement <= 65535')),
    ('the checksum from 0', ("foldl' step (1, 0) bytes", "foldl' step (0, 0) bytes")), ('another modulus', ('(a + fromIntegral byte) `mod` 65521', '(a + fromIntegral byte) `mod` 65536')), ('the second sum without a modulus', ("(b + a') `mod` 65521", "b + a'")),
    ('the lowest byte of the checksum first', ('bigEndian n = reverse . littleEndian n', 'bigEndian n = littleEndian n')), ('bytes after the checksum', ('guard (trailer == ', 'guard (genericTake (4 :: Natural) trailer == ')),
    ('the checksum a byte too early', ('size bytes - size left `div` 8', '(size bytes * 8 - size left) `div` 8')),
    ('a window of 65536', ('cmf `div` 16 <= 7', 'cmf `div` 16 <= 8')), ('the check of the header', ('`mod` 31 == 0', '`mod` 31 <= 1')), ('the method', ('cmf `mod` 16 == 8', 'cmf `mod` 8 == 0')), ('a dictionary', ('\n  && even (flg `div` 32)', '')),
    ('the status', ('Nothing -> ([], 2)', 'Nothing -> ([], 1)')), ('an index that throws', ('genericIndex literals (256 :: Natural)', 'genericIndex literals (300 :: Natural)')),
    ('numbers from the highest bit', ('foldr (\\bit n -> n * 2 + bit) 0', "foldl' (\\n bit -> n * 2 + bit) 0")), ('words from the lowest bit', ('v `div` 2 ^ (k - 1) `mod` 2 : msb', 'v `mod` 2 : (\\a b -> lsb a (b `div` 2))')),
    ('words of n bits instead of n - 1', ('howMany (n - 1) lengths\n', 'howMany n lengths\n')), ('symbols without a word do not count', ('go v (0 : later) = go (v + 1) later', 'go v (0 : later) = go v later')),
    ('incomplete codes', ('isComplete lengths = used lengths == ', 'isComplete lengths = used lengths <= ')), ('codes with too many words', ('isComplete lengths = used lengths == ', 'isComplete lengths = used lengths >= ')),
    ('one word of any length', ('isLone lengths = used lengths == 2 ^ (14 :: Natural) && howMany 1 lengths == 1', 'isLone lengths = size (filter (/= 0) lengths) == 1')), ('two words of 2 bits', (' && howMany 1 lengths == 1', '')),
    ('a code of one word not allowed for distances', ('isComplete distances || isLone distances', 'isComplete distances')), ('a code without words not allowed for distances', (' || isEmpty distances)', ')')),
    ('287 symbols', ('guard (hlit <= 29 && ', 'guard (hlit <= 30 && ')), ('31 distances', ('hdist <= 29)', 'hdist <= 30)')),
    ('the number of code lengths', ('count (hclen + 4) (number 3)', 'count (hclen + 5) (number 3)')), ('the first code with a length of the second', ('genericSplitAt (hlit + 257)', 'genericSplitAt (hlit + 258)')),
    ('a run beyond the last length', ('GT -> empty', 'GT -> pure (genericTake total lengths)')), ('a run of the length before the first', ('      guard (not (null before))\n      copies (last before) 3 2', "      copies (foldl' (\\_ n -> n) 0 before) 3 2")),
    ('a run of zeros for the last length', ('copies (last before) 3 2', 'copies 0 3 2')), ('the least run of zeros', ('copies 0 3 3', 'copies 0 4 3')), ('the least long run of zeros', ('copies 0 11 7', 'copies 0 10 7')),
    ('the last block', ('if final == 1 then pure out', 'if final == 0 then pure out')), ('a stored block without the output before it', ('pure (out ++ map fromIntegral bytes)', 'pure (map fromIntegral bytes)')), ('the third kind of block', ('block _ _ = empty', 'block _ out = pure out'))]
def planted(name, changes, module, exports=' (prototype)'):
    """the source of the decoder with these changes, as a module of this name"""
    text = open(H + '/programs/Zlib.hs').read()
    for old, new in [*changes, ('module Zlib (prototype, decode) where', f'module {module}{exports} where')]:
        if text.count(old) != 1: sys.exit(f'{name}: not planted, the text occurs {text.count(old)} times in Zlib.hs: {old!r}')
        text = text.replace(old, new)
    return text

DRIVER = '''-- | Written by decoder.py. The arguments are a module and a file of streams, each behind its length in four bytes, the highest first. For each stream it writes
-- the status, the length of the output in four bytes, and the output. The status 255 is an exception, and the output its words.
module Main (main) where

import Control.Exception (SomeException, evaluate, try)
import Data.ByteString qualified as B
import Data.Word (Word8)
import System.Environment (getArgs)
import System.IO (hFlush, stdout)
IMPORTS

programs :: [(String, [Word8] -> ([Word8], Word8))]
programs = [PROGRAMS]

main :: IO ()
main = getArgs >>= \\args -> case args of
  [name, file] | Just program <- lookup name programs -> B.readFile file >>= mapM_ (answer program) . streams
  _ -> error "usage: driver MODULE FILE"

streams :: B.ByteString -> [B.ByteString]
streams s
  | B.null s = []
  | otherwise = stream : streams rest
 where
  size = B.foldl' (\\n b -> n * 256 + fromIntegral b) 0 (B.take 4 s)
  (stream, rest) = B.splitAt size (B.drop 4 s)

answer :: ([Word8] -> ([Word8], Word8)) -> B.ByteString -> IO ()
answer program stream = do
  r <- try (let (out, status) = program (B.unpack stream) in (,) <$> evaluate status <*> evaluate (B.pack out))
  let thrown e = (255, B.pack (map (fromIntegral . fromEnum) (take 200 (show (e :: SomeException)))))
      (status, out) = either thrown id r
  B.putStr (B.pack (status : [fromIntegral (B.length out `div` 256 ^ k) | k <- [3, 2, 1, 0 :: Int]]) <> out)
  hFlush stdout
'''
def build(folder, modules, level):
    """Builds a driver with these modules, NAME: TEXT."""
    os.makedirs(folder, exist_ok=True)
    for m, text in modules.items(): open(f'{folder}/{m}.hs', 'w').write(text)
    open(folder + '/Driver.hs', 'w').write(DRIVER.replace('IMPORTS', '\n'.join(f'import {m} qualified' for m in modules)).replace('PROGRAMS', ', '.join(f'("{m}", {m}.prototype)' for m in modules)))
    r = subprocess.run([H + '/on', GHC, level, '-XGHC2024', '-XMultiWayIf', '-package-env', '-', '-w', '-v0', '-with-rtsopts=-M1g', '-i' + folder, '-outputdir', folder + '/o', '-o', folder + '/driver', folder + '/Driver.hs'], capture_output=True, text=True)
    if r.returncode: sys.exit(f'STOP: GHC ends with {r.returncode}: {(r.stdout + r.stderr)[:3000]}')
def answers(folder, module, cases, limit):
    """The results of the driver, one stream after the other: the status, the
    output and the seconds. If there is no answer, the result is None and the
    reason, and it is the last one. LIMIT: seconds for an answer.
    """
    file = folder + '/streams'; open(file, 'wb').write(b''.join(len(s).to_bytes(4, 'big') + s for _, s, _ in cases)); err = open(f'{folder}/{module}.err', 'w+'); memory = min(3145728, int(os.environ.get('MEMORY') or 3145728))
    p = subprocess.Popen(['timeout', '-k', '1', '1500', H + '/on', folder + '/driver', module, file], stdout=subprocess.PIPE, stderr=err, env=os.environ | {'MEMORY': str(memory)}); got = b''
    try:
        for _ in cases:
            began = time.time()
            while len(got) < 5 or len(got) < 5 + int.from_bytes(got[1:5], 'big'):
                if not select.select([p.stdout], [], [], max(0, began + limit - time.time()))[0]: yield None, f'no answer in {limit} s', limit; return
                more = os.read(p.stdout.fileno(), 1 << 20); got += more
                if not more: code = p.wait(); err.seek(0); yield None, f'no answer, the program ended with {code}: {" ".join(err.read().split())[:200]}', 0; return
            end = 5 + int.from_bytes(got[1:5], 'big'); yield got[0], got[5:end], time.time() - began; got = got[end:]
    finally: p.terminate(); p.wait(); p.stdout.close(); err.close()
def same(right, status, out): return (status, out) == ((2, b'') if right is None else (0, right))
def told(right, status, out):
    here = out if status is None else 'an exception, ' + ' '.join(out.decode('latin-1').split()) if status == 255 else f'the status {status} and {len(out)} bytes, {out[:12].hex()}'
    return ('zlib refuses it' if right is None else f'zlib gives {len(right)} bytes, {right[:12].hex()}') + ' | the decoder: ' + here

if __name__ == '__main__':
    what = sys.argv[1] if sys.argv[1:] else 'all'
    if what not in ('all', 'streams', 'faults') or what != 'faults' and sys.argv[2:]: sys.exit(__doc__.split('\nRuns.py')[0])
    make(); cases, agree = judge(); refused = sum(r is None for _, _, r in cases)
    if not agree: sys.exit('STOP: zlib and the table of streams do not agree')
    if what == 'streams': print(f'{len(cases)} streams, {refused} of them refused by zlib')
    if what == 'all':
        build(D, {'Plain': planted('no fault', [], 'Plain')}, '-O1'); different = []; most = 0, ''; n = 0; began = time.time()
        for (name, s, right), (status, out, t) in zip(cases, answers(D, 'Plain', cases, 120)):
            n += 1; most = max(most, (t, name))
            if not same(right, status, out): different.append((len(s), f'{name}: {len(s)} bytes, {s[:80].hex()} | {told(right, status, out)}'))
        for _, l in sorted(different)[:12]: print('DIFFERENT', l)
        if n < len(cases): print(f'DIFFERENT only {n} of {len(cases)} streams were tried')
        print(f'{time.time() - began:.0f} s, {most[0]:.1f} s of them for one stream of the kind: {most[1]}'); print(f'decoder: {n} streams, {sum(r is None for _, _, r in cases[:n])} of them refused by zlib, {len(different)} different'); sys.exit(bool(different) or n < len(cases))
    if what == 'faults':
        chosen = [(name, changes) for name, *changes in faults if not sys.argv[2:] or any(w in name for w in sys.argv[2:])]; F = D + '/faults'; seen = n = off = 0; last = -1
        if not chosen or len({name for name, *_ in faults}) < len(faults): sys.exit('STOP: no fault has these words in its name, or two faults have the same name')
        modules = {f'Fault{i}': planted(name, changes, f'Fault{i}') for i, (name, changes) in enumerate(chosen)}; build(F, {'Plain': planted('no fault', [], 'Plain')} | modules, '-O0')
        for m, (name, _) in zip(modules, chosen):
            for i, ((of, s, right), (status, out, _)) in enumerate(zip(cases, answers(F, m, cases, 60))):
                if not same(right, status, out): seen += 1; last = max(last, i); print(f'{name}: noticed at stream {i + 1} of {len(cases)}, {of}: {told(right, status, out)}', flush=True); break
            else: print(f'{name}: NOT NOTICED', flush=True)
        for (of, s, right), (status, out, _) in zip(cases, answers(F, 'Plain', cases[:last + 1], 60)): n += 1; off += not same(right, status, out)
        print(f'without a fault: {n} streams, {off} different')
        if seen < len(chosen) or off or n <= last: sys.exit(f'STOP: {seen} of {len(chosen)} noticed, and the decoder without a fault ' + ('does not agree with zlib' if off or n <= last else 'agrees with zlib'))
        print(f'{seen} faults noticed')
