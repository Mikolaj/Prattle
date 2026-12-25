#!/usr/bin/env python3
"""Makes the streams of ZlibProps.hs that are listed one by one. Each wrong
one breaks one rule of RFC 1950 and RFC 1951; without that rule it would be
decoded, and it has the checksum of what would be decoded then. No code here
is shared with `decode` or with the writer in ZlibProps.hs, and each stream
is checked with zlib, through Python.

usage: checked/properties/streams.py

Prints the two lists in the form that they have in ZlibProps.hs; it ends with
1 if zlib accepts a wrong stream or refuses a right one.
"""
import sys, zlib

ORDER = [16, 17, 18, 0, 8, 7, 9, 6, 10, 5, 11, 4, 12, 3, 13, 2, 14, 1, 15]
low = lambda n, k: [n >> i & 1 for i in range(k)]  # the lowest bit first

def word(lengths, s):
    "the word of a symbol, its highest bit first"
    n = lengths[s]; assert n, s
    c = sum(1 << (n - l) for l in lengths if 0 < l < n) + sum(l == n for l in lengths[:s]); return low(c, n)[::-1]

FIXED = [8] * 144 + [9] * 112 + [7] * 24 + [8] * 8, [5] * 32

def lengths(most, **of): return [of.get(f's{i}', 0) for i in range(most)]

def own(ls, given=19):
    """The lengths of a code for the lengths, in the order of the RFC, as many
    as GIVEN says.
    """
    return [ls.get(s, 0) for s in ORDER[:given]]

# has a word for every length and every run
ALL = own({s: 4 if s in ORDER[:13] else 5 for s in range(19)})
# has none for the length 15, so that 18 lengths are enough: 14 / 16 + 4 / 32
FEW = own({s: 4 if s in ORDER[:14] else 5 for s in range(19) if s != 15}, 18)

def header(lits, dists, given=ALL, runs=None):
    code = [0] * 19
    for s, l in zip(ORDER, given): code[s] = l
    out = low(len(lits) - 257, 5) + low(len(dists) - 1, 5) + low(len(given) - 4, 4) + [b for l in given for b in low(l, 3)]
    for s, extra in runs or marks(lits + dists): out += word(code, s) + extra
    return out

def marks(ls):
    """Encodes each run of zeros by the symbols 17 and 18, and leaves the rest
    as it is.
    """
    out, i = [], 0
    while i < len(ls):
        n = next((k for k in range(i, len(ls)) if ls[k]), len(ls)) - i
        if n >= 11: n = min(n, 138); out.append((18, low(n - 11, 7)))
        elif n >= 3: out.append((17, low(n - 3, 3)))
        else: n = 1; out.append((ls[i], []))
        i += n
    return out

def body(code, tokens):
    """Encodes a list of tokens. A token is a symbol, or a symbol for a length
    and its bits together with a symbol for a distance and its bits.
    """
    out = []
    for t in tokens + [256]:
        if isinstance(t, int): out += word(code[0], t)
        else: out += word(code[0], t[0]) + t[1] + word(code[1], t[2]) + t[3]
    return out

def stream(bits, output):
    bits = bits + [0] * (-len(bits) % 8); data = bytes(sum(b << i for i, b in enumerate(bits[k:k + 8])) for k in range(0, len(bits), 8))
    return b'\x78\x01' + data + zlib.adler32(output).to_bytes(4, 'big')

a, b = 97, 98; ONE, FIX, OWN = [1], [1, 0], [0, 1]
ab = lengths(258, s97=2, s98=2, s256=2, s257=2), [1, 1]
only_a = lengths(257, s97=1, s256=1), [0]
long = lambda ls, n: ls + [0] * (n - len(ls))
wrong = [
    ('a copy from before the first byte', stream(ONE + FIX + body(FIXED, [a, (257, [], 1, [])]), b'aaaa')),
    ('the symbol 286, for which there is no length', stream(ONE + FIX + word(FIXED[0], a) + word(FIXED[0], 286) + word(FIXED[1], 0) + word(FIXED[0], 256), b'a')),
    ('the symbol 30, for which there is no distance', stream(ONE + FIX + body(FIXED, [a, (257, [], 30, [])]), b'aaaa')),
    ('a block of the kind 3', stream(ONE + [1, 1] + header(*only_a) + body(only_a, [a]), b'a')),
    ('287 lengths for the symbols', stream(ONE + OWN + header(long(only_a[0], 287), [0]) + body(only_a, [a]), b'a')),
    ('31 lengths for the distances', stream(ONE + OWN + header(only_a[0], [0] * 31) + body(only_a, [a]), b'a')),
    ('a code with one word too many', stream(ONE + OWN + header(c := long(only_a[0], 285) + [15], [0]) + body((c, [0]), [a]), b'a')),
    ('a code with room left beside its word of one bit', stream(ONE + OWN + header(c := lengths(257, s97=1, s98=3, s256=3), [0]) + body((c, [0]), [a, b]), b'ab')),
    ('a single distance, with a word of two bits', stream(ONE + OWN + header(ab[0], [2]) + body((ab[0], [2]), [a, (257, [], 0, [])]), b'aaaa')),
    ('a run of three zeros where one length is expected', stream(ONE + OWN + header(*only_a, runs=marks(only_a[0]) + [(17, low(0, 3))]) + body(only_a, [a]), b'a')),
    ('the previous length repeated where there is none', stream(ONE + OWN + header(*only_a, runs=[(16, low(0, 2))] + marks(only_a[0][3:] + [0])) + body(only_a, [a]), b'a'))]
right = [
    ('18 of the 19 lengths of the code for the lengths', stream(ONE + OWN + header(*ab, given=FEW) + body(ab, [a, b, (257, [], 1, [])]), b'ababa'), b'ababa'),
    ('a run from the lengths of the symbols into those of the distances', stream([0] + FIX + body(FIXED, [a, b]) + ONE + OWN
        + header(c := lengths(258, s256=1, s257=1), [1, 1], runs=marks(c)[:-2] + [(1, []), (16, low(0, 2))]) + body((c, [1, 1]), [(257, [], 0, []), (257, [], 1, [])]), b'abbbbbbb'), b'abbbbbbb'),
    ('made by zlib, in a block with its own code', zlib.compress(t := b'gattacagattcatgcaacgtgcaggctatcctagattgcaattcgacctgagct'), t)]

if __name__ == '__main__':
    bad = 0; print('wrongStreams =')
    for i, (why, s) in enumerate(wrong):
        try: zlib.decompress(s); said = 'TAKEN'; bad = 1
        except zlib.error as e: said = str(e).split(': ', 1)[-1]
        print(f'  {"[" if not i else ","} {list(s)}  -- {why}'); print(f'{why}: zlib says {said}', file=sys.stderr)
    print('  ]\n\nrightStreams =')
    for i, (why, s, t) in enumerate(right):
        try: got = zlib.decompress(s)
        except zlib.error as e: got = str(e)
        if got != t: bad = 1
        print(f'  {"[" if not i else ","} ({list(s)}, {list(t)})  -- {why}'); print(f'{why}: {"right" if got == t else f"NOT RIGHT: {got}"}', file=sys.stderr)
    print('  ]'); sys.exit(bad)
