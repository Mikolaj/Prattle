#!/usr/bin/env python3
"""Writes the hand file of a function automatically: the plain function, its
size, and the proof that it solves the clause. All three are derived from the
clause that AnTT computed.

usage: checked/writes.py DIR NAME [partial | rounds] [chars] [unbounded]
[open] [-argN] [-in=NAME] [helper]

NAME and the words are those of skeleton.py. The script prints each
attempt. It leaves the text that AnTT accepted in DIR/written/, which put.sh
takes like one written by hand, and its Eq file in DIR/antt/src.

Exit status 1: there is no accepted text. Each line then says `not written`,
`refused by AnTT`, also where AnTT reached its step limit, or `no answer`,
and why. Exit status 2: this script failed, which says nothing about the
function.

usage: checked/writes.py show EQFILE [partial | rounds | steps] [0 | 1 | 2]

Prints the text for a printed file with its clauses, without running
AnTT. With `steps` it goes by steps also where a constructor would do.

The script is for recursion on a constructor. The clause of a function is
what its Core does on unknown arguments, where `G` stands for the function
itself. Each case of the clause becomes a line of the plain function: an
argument that the clause takes apart becomes a pattern, `G ..` becomes a call
of the plain function, and `on (gives a) λ x. b` is computed. So the text
says what the Core does, and not what the function should do. Nothing here is
trusted: AnTT refuses a wrong text.

Where an end of the clause has no value, the function is printed with
`partial`: its plain function then gives an outcome, and its theorem says
nothing where this is `throws`.

Where no argument gets smaller by a constructor, a number may get smaller,
as the tests before each call show, or a list that a callee cut. The plain
function then takes as many steps as the arguments are large, and it has a
value too (`Steps`).

Last, where nothing is seen to get smaller, there is `rounds`: the plain
function is the result of one round more than the arguments are large, and it
is `throws` where these rounds are too few.

The first line of the hand file is `-- by tool: NAME ..`.

A `helper` has no loop, and a caller needs no file for it. It gets no file if
it throws an exception itself: its text is then run in the caller, which may
have excluded the exception.
"""
import functools, itertools, json, os, re, shutil, subprocess, sys, time, traceback
kit = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, f'{kit}/../loop'); had = os.environ.get('PLAIN')
try: from antt import File, OPS, Refused, lex; from place import MADE
except Exception: traceback.print_exc(); sys.exit(2)
# place.py sets it for the scripts of loop/; here clause.py has to insert what
# it finds itself
if had is None: os.environ.pop('PLAIN', None)

class No(Exception):
    """there is no text for this clause; the message says why"""
class Bounds(No):
    """there is no text, since nothing shows the bounds that `good` has: without
    these bounds there may be one
    """

# ---- terms, in the form of loop/antt.py but without places. Each name that a
# term binds is unique, NAME#NUMBER, so that nothing is captured

# with `flat`, `on (on a f) g` is written as `on a λ x. on (f x) g`. AnTT does
# not find this by computing alone where outcomes stay: `NAME-flat` proves it
# there
count, flat = 0, True
def var(x): return ('var', x)
def app(f, *xs): return ('app', var(f), list(xs)) if xs else var(f)
def new(x):
    global count
    count += 1; return var(f'{x.split("#")[0]}#{count}')
def head(e): return e[1][1] if e[0] == 'app' and e[1][0] == 'var' else e[1] if e[0] == 'var' else None
def args(e): return e[2] if e[0] == 'app' else []
def is_(e, f, n): return head(e) == f and len(args(e)) == n
def each(e, f):
    """the term with f applied to each part of it"""
    k = e[0]
    if k in ('var', 'num'): return e[:2]
    if k == 'app': return ('app', f(e[1]), [f(x) for x in e[2]])
    if k in ('tuple', 'list', 'times'): return (k, [f(x) for x in e[1]])
    if k == 'arrow': return (k, f(e[1]), f(e[2]))
    if k == 'proj': return ('proj', f(e[1]), str(e[2]))
    if k == 'lam': return ('lam', e[1], f(e[2]))
    if k == 'elim' and e[1]: return ('elim', f(e[1]), [(p, f(b)) for p, b in e[2]])
    raise No(f'no form for a term of the kind {k}')
def parts(e):
    k = e[0]
    return [] if k in ('var', 'num') else [e[1], *e[2]] if k == 'app' else e[1] if k in ('tuple', 'list', 'times') else [e[1]] if k == 'proj' else [e[2]] if k == 'lam' else [e[1], *[b for _, b in e[2]]]
def every(e):
    yield e
    for x in parts(e): yield from every(x)
def names(e): return {x[1] for x in every(e) if x[0] == 'var'}
CONSTANTS = {'[]', 'none', 'zero', 'true', 'false', 'tt'}
def binds(p, arm=False):
    """the names that a pattern binds. With `arm` it is a pattern of an `elim`,
    where a single name is a constructor. The names after a constructor are
    variables
    """
    if p[0] == 'var': return [] if arm or p[1] in CONSTANTS else [p[1]]
    return [x for q in (p[1] if p[0] in ('tuple', 'list') else p[2] if p[0] == 'app' else []) for x in binds(q)]
def put(e, m):
    """the term with the names of m replaced; the names that the term binds are
    renamed
    """
    k = e[0]; more = lambda p, arm=False: {**m, **{x: new(x) for x in binds(p, arm)}}; pattern = lambda p, n: var(p[1]) if p[0] == 'var' and p[1] not in n else ('app', var(p[1][1]), [pattern(q, n) for q in p[2]]) if p[0] == 'app' else put(p, n)
    if k == 'var': return m.get(e[1], var(e[1]))
    if k == 'lam':
        for p in e[1]: m = more(p)
        return ('lam', [pattern(p, m) for p in e[1]], put(e[2], m))
    if k == 'elim' and e[1]: return ('elim', put(e[1], m), [(pattern(p, {**n, p[1]: var(p[1])} if p[0] == 'var' else n), put(b, n)) for p, b in e[2] for n in [more(p, True)]])
    return each(e, lambda x: put(x, m))

TRUE, FALSE = var('true'), var('false')
def integer(e):
    """the value of a term made of literals alone, such as `wrap_int (pos 0 -ℤ
    pos 1)`; else None
    """
    f, xs = head(e), args(e)
    if f in ('pos', 'negsuc') and len(xs) == 1: n = number(xs[0]); return n if n is None or f == 'pos' else -n - 1
    ns = [integer(x) for x in xs] if f in ('◌+ℤ◌', '◌-ℤ◌', '◌*ℤ◌', 'wrap_int') else [None]
    return None if None in ns else (ns[0] + 2 ** 63) % 2 ** 64 - 2 ** 63 if len(ns) == 1 else ns[0] + ns[1] if f == '◌+ℤ◌' else ns[0] - ns[1] if f == '◌-ℤ◌' else ns[0] * ns[1]
def literal(n): return app('pos', ('num', n)) if n >= 0 else app('negsuc', ('num', -n - 1))
def number(e):
    """the value of a literal, of `zero`, or of `suc` of such a term; else None"""
    n = number(e[2][0]) if is_(e, 'suc', 1) else None
    return e[1] if e[0] == 'num' else 0 if head(e) == 'zero' else None if n is None else n + 1
def test(f, a, b):
    """a test of two natural numbers: its result, where `suc` and literals
    decide it, or a test of smaller numbers; else None
    """
    x, y = number(a), number(b)
    if x is not None and y is not None: return TRUE if {'eqb': x == y, 'ltb': x < y, 'leb': x <= y}[f] else FALSE
    above = lambda e: is_(e, 'suc', 1)
    if x == 0 and (f == 'leb' or f == 'ltb' and above(b)): return TRUE
    if y == 0 and (f == 'ltb' or above(a)) or x == 0 and f == 'eqb' and above(b): return FALSE
    if above(a) and (above(b) or y): a, b = a[2][0], b[2][0] if above(b) else ('num', y - 1); return test(f, a, b) or app(f, a, b)
def bind(p, x):
    """the values that the names of a pattern get from x, or None"""
    if p[0] == 'var': return {p[1]: x}
    if p[0] == 'tuple' and x[0] == 'tuple' and len(p[1]) == len(x[1]):
        ms = [bind(q, y) for q, y in zip(p[1], x[1])]; return None if None in ms else {k: v for m in ms for k, v in m.items()}
def computed(e):
    """the term with everything computed that is known in it: a function at its
    argument, a part of a tuple, a constructor that is taken apart, `on` of a
    value, a test of known numbers
    """
    e = each(e, computed); k = e[0]
    if k == 'app' and e[1][0] == 'app': e = ('app', e[1][1], e[1][2] + e[2])
    f, xs = head(e), args(e)
    if k == 'app' and e[1][0] == 'lam':
        ps, n = e[1][1], min(len(e[1][1]), len(xs)); ms = [bind(p, x) for p, x in zip(ps, xs)]
        if None not in ms:
            b = put(e[1][2] if n == len(ps) else ('lam', ps[n:], e[1][2]), {k: v for m in ms for k, v in m.items()}); return computed(b if n == len(xs) else ('app', b, xs[n:]))
    if k == 'proj' and e[1][0] == 'tuple' and e[2].isdigit() and int(e[2]) < len(e[1][1]): return e[1][1][int(e[2])]
    if k == 'elim':
        x = e[1]; x = x if x[0] != 'num' or head(e[2][0][0]) not in ('zero', 'suc') else app('suc', ('num', x[1] - 1)) if x[1] else var('zero')
        x = x if x[0] != 'list' else app('◌∷◌', x[1][0], ('list', x[1][1:])) if x[1] else var('[]')
        for p, b in e[2]:
            if head(p) == head(x) and len(args(p)) == len(args(x)): return computed(put(b, {q[1]: y for q, y in zip(args(p), args(x))}))
    if f == 'on' and len(xs) == 2:
        if is_(xs[0], 'gives', 1): return computed(('app', xs[1], [xs[0][2][0]]))
        if xs[0][0] == 'var' and xs[0][1] in ('throws', 'unfinished'): return xs[0]
        # `on (on a g) f`
        if flat and is_(xs[0], 'on', 2) and (g := xs[0][2][1])[0] == 'lam' and len(g[1]) == 1: return computed(app('on', xs[0][2][0], ('lam', g[1], app('on', g[2], xs[1]))))
    # an infinite list has any number of elements
    if f == 'has' and len(xs) == 2 and is_(xs[1], 'endless', 1): return TRUE
    if f == 'cond' and len(xs) == 3 and xs[0] in (TRUE, FALSE): return xs[1] if xs[0] == TRUE else xs[2]
    if f in ('eqb', 'ltb', 'leb') and len(xs) == 2: return test(f, *xs) or e
    if f in ('eqb_ℤ', 'ltb_ℤ', 'leb_ℤ') and len(xs) == 2 and None not in (ns := [*map(integer, xs)]): return TRUE if {'e': ns[0] == ns[1], 'l': ns[0] < ns[1] + (f == 'leb_ℤ')}[f[0]] else FALSE
    if f == '◌-◌' and len(xs) == 2 and (n := number(xs[1])) is not None:
        a = xs[0]
        while n and is_(a, 'suc', 1): a, n = a[2][0], n - 1
        return a if n == 0 else app(f, a, ('num', n))
    return e

# ---- what the tests before a place say about a test there, by differences of
# two terms

# the bound of a difference about which nothing is known: no literal of a
# program is so large
FAR = float('inf')
def bare(e):
    """a sum or a product of the machine without its `wrap_int`, used to find
    how a call changes a number
    """
    while is_(e, 'wrap_int', 1): e = e[2][0]
    return e
def offset(e):
    """a term as another term plus a number: `x + 2`, `suc x`, `pos 3`, `negsuc
    3`
    """
    f, xs = head(e), args(e); n = number(e) if f != 'negsuc' else integer(e)
    if n is not None: return '', n
    if f == 'pos' and len(xs) == 1: return offset(xs[0]) if number(xs[0]) is not None else (show(e), 0)
    if f == 'suc' and len(xs) == 1: x, k = offset(xs[0]); return x, k + 1
    if f in ('◌+◌', '◌+ℤ◌', '◌-ℤ◌') and len(xs) == 2:
        (x, k), (y, m) = offset(xs[0]), offset(xs[1])
        if y == '': return x, k - m if f == '◌-ℤ◌' else k + m
        if x == '' and f != '◌-ℤ◌': return y, k + m
    return show(e), 0
def natural(t):
    """the facts that the terms compared by a test of natural numbers are not
    below 0, whatever its result is
    """
    return [('', x, 0) for x, _ in map(offset, args(t)) if x] if head(t) in ('eqb', 'ltb', 'leb') else []
def facts_of(t, yes):
    """the facts that follow if the test comes out as YES: (x, y, n) means that
    x - y is at most n, and (x, y, n, 'not') that x is not y + n
    """
    f, xs = head(t), args(t); g = (f or '').removesuffix('_ℤ')
    if f == 'not' and len(xs) == 1: return facts_of(xs[0], not yes)
    if f == 'cond' and len(xs) == 3:
        if xs[2] == FALSE and yes: return facts_of(xs[0], True) + facts_of(xs[1], True)
        if xs[1] == TRUE and not yes: return facts_of(xs[0], False) + facts_of(xs[2], False)
        if xs[1:] == [TRUE, FALSE]: return facts_of(xs[0], yes)
        if xs[1:] == [FALSE, TRUE]: return facts_of(xs[0], not yes)
    if g not in ('eqb', 'ltb', 'leb') or len(xs) != 2: return []
    (x, k), (y, m) = map(offset, xs)
    at_most = lambda n: (x, y, m - k + n); at_least = lambda n: (y, x, k - m - n)  # x + k <= y + m + n; x + k >= y + m + n
    return natural(t) + ({'eqb': [at_most(0), at_least(0)], 'ltb': [at_most(-1)], 'leb': [at_most(0)]} if yes else {'eqb': [(x, y, m - k, 'not')], 'ltb': [at_least(0)], 'leb': [at_least(1)]})[g]
def distances(facts, *more):
    """for (x, y) the number that x - y is at most, by these facts, for the
    terms in them and MORE
    """
    d, nodes = {}, {'', *more} | {z for f in facts for z in f[:2]}
    def close():
        for z in nodes: d[z, z] = min(0, d.get((z, z), 0))
        for c in nodes:
            for a in nodes:
                for b in nodes:
                    if (a, c) in d and (c, b) in d and d[a, c] + d[c, b] < d.get((a, b), FAR): d[a, b] = d[a, c] + d[c, b]
    for f in facts:
        if len(f) == 3 and f[2] < d.get(f[:2], FAR): d[f[:2]] = f[2]
    close()
    # x is not y + n: where the difference is at most n, it is less
    for _ in facts:
        for a, b, n, *_ in [f for f in facts if len(f) == 4]:
            if d.get((a, b)) == n: d[a, b] = n - 1; close()
            if d.get((b, a)) == -n: d[b, a] = -n - 1; close()
    return d
def follows(facts, t):
    """the result of the test t by these facts: True, False, or None if they do
    not decide it
    """
    (x, k), (y, m) = map(offset, args(t)); facts = facts + natural(t); d = distances(facts, x, y)
    below = lambda n: d.get((x, y), FAR) <= m - k + n; above = lambda n: d.get((y, x), FAR) <= k - m - n; g = head(t).removesuffix('_ℤ')
    if g == 'eqb': return True if below(0) and above(0) else False if below(-1) or above(1) or any(len(f) == 4 and f[:3] in ((x, y, m - k), (y, x, k - m)) for f in facts) else None
    return (True if below(-1) else False if above(0) else None) if g == 'ltb' else True if below(0) else False if above(1) else None
def told(e, facts=()):
    """an outcome without the branches that the tests before them exclude"""
    f, xs = head(e), args(e); facts = list(facts)
    if f == 'cond' and len(xs) == 3:
        known = follows(facts, xs[0]) if (head(xs[0]) or '').removesuffix('_ℤ') in ('eqb', 'ltb', 'leb') and len(args(xs[0])) == 2 else None
        return told(xs[2 - known], facts) if known is not None else app('cond', xs[0], told(xs[1], facts + facts_of(xs[0], True)), told(xs[2], facts + facts_of(xs[0], False)))
    return each(e, lambda x: told(x, facts)) if f == 'on' or e[0] in ('lam', 'elim') else e

def ends_at(e, way=(), before=()):
    """the values that a value may have, at the place WAY of its tuples, each
    with the tests and cases before it: (the test, its result) or (what is
    taken apart, the pattern)
    """
    f, xs = head(e), args(e)
    if f == 'cond' and len(xs) == 3: return ends_at(xs[1], way, (*before, (xs[0], TRUE))) + ends_at(xs[2], way, (*before, (xs[0], FALSE)))
    if e[0] == 'elim': return [x for p, b in e[2] for x in ends_at(b, way, (*before, (e[1], p)))]
    if way and e[0] == 'tuple': return ends_at(e[1][int(way[0])], way[1:], before)
    for i in way: e = ('proj', e, i)
    return [(e, before)]
def match(p, x):
    """the values that the names of the pattern p get from x; None if x has
    another constructor or none yet
    """
    if p[0] == 'var' and p[1] not in CONSTANTS: return {p[1]: x}
    if p[0] == 'num' or x[0] == 'num': return {} if number(p) == number(x) else None
    ps, xs = (p[1], x[1]) if p[0] == x[0] == 'tuple' else (args(p), args(x))
    if p[0] != 'tuple' and head(p) != head(x) or len(ps) != len(xs): return None
    ms = [match(q, y) for q, y in zip(ps, xs)]; return None if None in ms else {k: v for m in ms for k, v in m.items()}
def inside(e, w, free):
    """a value of the loop w as it is outside of its section, where the free
    names of the loop come before the arguments of its calls
    """
    if head(e) == w and free: return app(w, *map(var, free), *[inside(x, w, free) for x in args(e)])
    return e if e[0] == 'var' else each(e, lambda x: inside(x, w, free))
def split_way(e):
    """splits a term such as `(g ..).1.0` into `g ..` and the way ('1', '0')"""
    way = ()
    while e[0] == 'proj': e, way = e[1], (str(e[2]), *way)
    return e, way
def swapped(e, a, b): """e with each a in it replaced by b"""; return b if show(e) == show(a) else e if e[0] == 'var' else each(e, lambda x: swapped(x, a, b))

def show(e, p=0):
    """the term in the syntax of AnTT, for a position of precedence p"""
    k = e[0]; par = lambda s, yes: f'({s})' if yes else s
    if k in ('var', 'num'): return str(e[1])
    if k == 'app':
        f, xs = head(e), args(e); o = f[1:-1] if f and len(f) > 2 and f[0] == f[-1] == '◌' else None
        if o in OPS and len(xs) == 2: q, side = OPS[o]; return par(f'{show(xs[0], q + (side != "l"))} {o} {show(xs[1], q + (side != "r"))}', p > q)
        return par(' '.join([show(x, 100) for x in [e[1], *xs[:-1]]] + [show(xs[-1], 0 if xs[-1][0] == 'lam' and (p == 0 or p >= 100) else 100)]), p >= 100)
    if k == 'tuple': return '(' + ', '.join(show(x) for x in e[1]) + ')'
    if k == 'list': return '[ ' + ', '.join(show(x) for x in e[1]) + ' ]' if e[1] else '[]'
    if k == 'proj': return f'{show(e[1], 100)}.{e[2]}'
    if k == 'lam': return par('λ ' + ' '.join(show(x, 100) for x in e[1]) + '. ' + show(e[2]), p > 0)
    if k == 'arrow': return par(f'{show(e[1], 1)} → {show(e[2])}', p > 0)
    if k == 'times': return par(' × '.join(show(x, 3) for x in e[1]), p > 2)
    if k == 'elim': return par(f'elim {show(e[1], 100)} [ ' + ' | '.join(f'{show(q)} ↦ {show(b)}' for q, b in e[2]) + ' ]', p >= 100)
    raise No(f'no form for a term of the kind {k}')
def in_order(e):
    """the names in a term from left to right, including those that it binds"""
    if e[0] == 'var': return [e[1]]
    if e[0] == 'elim': return in_order(e[1]) + [x for p, b in e[2] for y in (p, b) for x in in_order(y)]
    return [x for y in [*(e[1] if e[0] == 'lam' else []), *parts(e)] for x in in_order(y)]
def called(e, k):
    """the term with its names, bound or free, replaced as k says"""
    if e[0] == 'var': return var(k.get(e[1], e[1]))
    if e[0] == 'lam': return ('lam', [called(p, k) for p in e[1]], called(e[2], k))
    if e[0] == 'elim': return ('elim', called(e[1], k), [(called(p, k), called(b, k)) for p, b in e[2]])
    return each(e, lambda x: called(x, k))
def inner(e):
    "the names that a term binds"
    return [n for x in every(e) for p, arm in ([(p, False) for p in x[1]] if x[0] == 'lam' else [(p, True) for p, _ in x[2]] if x[0] == 'elim' else []) for n in binds(p, arm)]
def nested(xs, end):
    for x in reversed(xs): end = f'({x}, {end})'
    return end

def ends(e):
    """which of `throws` and `unfinished` an outcome has as an end. As an
    argument, such as the call stack that a callee gets, they are not an end
    """
    f, xs = head(e), args(e)
    return {f} if f in ('throws', 'unfinished') else set().union(*map(ends, xs[1:] if f == 'cond' else [xs[0], *(xs[1][2:] if xs[1][0] == 'lam' else [])] if f == 'on' and len(xs) == 2 else [b for _, b in e[2]] if e[0] == 'elim' else []))

def plus(*ms): return {k: sum(m.get(k, 0) for m in ms) for m in ms for k in m}
def less(a, b):
    """compares two sums, each given as how often a name occurs in it, with a
    number under '': whether a is below b whatever numbers the names are
    """
    return all(n <= b.get(k, 0) for k, n in a.items() if k) and a.get('', 0) < b.get('', 0)

# ---- a printed file

def closing(s, i):
    d = 0
    for j in range(i, len(s)):
        d += (s[j] in '([{') - (s[j] in ')]}')
        if d == 0: return j + 1
    return len(s)
def binders(s):
    "the names in `(x y : A) (z : B)`"
    out, i = [], 0
    while (i := s.find('(', i)) >= 0: j = closing(s, i); out += s[i + 1:j].split(' : ')[0].split(); i = j
    return out

class Text(File):
    "the definitions of a text"
    def __init__(self, path, text):
        self.path, self.text, self.defs, self.lines, self.sem, self._sem = path, re.sub(r'\brecord\s*\{\s*\}', 'tt', text), {}, {}, {}, True
        self.toks = lex(self.text); rows = {}
        for t in self.toks: rows.setdefault(t[2], []).append(t)
        self.block([rows[k] for k in sorted(rows)], [], (), self.defs, True)
class Print(Text):
    """a printed file, and what the files beside it say about the names in it"""
    def __init__(self, path):
        # by name the results of `lines_of`, and the functions that are written
        # for this file; the `use` lines that the text needs in addition to the
        # print
        super().__init__(path, open(path).read()); self.found, self.uses = {}, {}
        folder = os.path.dirname(os.path.abspath(path)); own = open(f'{folder}/Own.antt').read() if os.path.exists(f'{folder}/Own.antt') else ''
        near = {f: open(f'{folder}/{f}').read() for f in sorted(os.listdir(folder)) if f.startswith('Eq') and f != os.path.basename(path)}; whose, taken = lambda f: near[f].split(':', 1)[0], {m + '.antt' for m in re.findall(r'(?m)^from Deep\.(Eq\w+)', self.text)}
        # a function of the library may have two files, one of them for infinite
        # lists: this takes the one that the file here imports, or else the
        # ordinary one, which has the shorter name
        here = {whose(f) for f in near if f in taken}
        self.near = [t for f, t in near.items() if f in taken or whose(f) not in here and f == min((g for g in near if whose(g) == whose(f)), key=len)] + [self.text]
        # the plain functions of the tree
        self.plain = {m[1] for t in self.near for m in re.finditer(r'(?m)^ *abbrev pub (\S+)_F :', t)}
        self.own = {k: d for k, d in Text(path, '\n\n'.join(m[0] for m in re.finditer(r'(?m)^pub data [^\n]*where(?:\n +[^\n]*)+', own))).defs.items() if d.data}
        # the counts of shapes.py: for a type, the function that counts and what
        # this takes first; for a constructor, which of its fields count, and by
        # which function
        self.nodes = {m[2]: (m[1], 'Vars ' if 'Vars' in m[3] else '') for m in re.finditer(r'(?m)^ *pub (\S+_nodes) : \(?(\S+)([^→\n]*) → ℕ', own)}
        self.fields = {m[2]: [(g, int(i)) for g, i in re.findall(r'(\S+_nodes) x(\d+)', m[3])] for m in re.finditer(r'(?m)^ *(\S+_nodes) \(([^\s()]+)[^()\n]*\) = 1([^\n]*)$', own)}
        for m in re.finditer(r'(?m)^ *(\S+_nodes) (\w+_cons x xs|\w+_nil|\w+_some x|\w+_none|\w+_pair x y|\(\w+ [xy s]+\)) = 1([^\n]*)$', own):
            c, *vs = m[2].strip('()').split(); self.fields.setdefault(c, [(g, vs.index(v)) for g, v in re.findall(r'(\S+_nodes) (\w+)', m[3])])
        self.constructors = {m[1] for d in re.finditer(r'(?m)^ *pub data [^\n]*where((?:\n +(?!pub )[^\n]*)*)', own) for m in re.finditer(r'(?m)^ +(\S+) : ', d[1])}
    def has_value(self, x):
        """whether the plain function x gives a value and not an outcome, by its
        file
        """
        found = [m[0] for t in self.near for m in re.finditer(rf'(?m)^ *{re.escape(x)}_F(?: [^=\n]*)? =.*(?:\n .*)?', t)]
        return bool(found) and all('= gives ' in ' '.join(m.split()) for m in found)
    def rounds_of(self, x, seen=()):
        """the functions whose rounds may run out where the plain function x is
        `throws`: x, if its file has rounds, or else the functions that it
        calls and that give no value
        """
        t = next((t for t in self.near if re.search(rf'(?m)^abbrev pub {re.escape(x)}_F :', t)), '')
        if re.search(r'(?m)^ *abbrev pub \S+_rounds :', t): return {x}
        return set().union(*[self.rounds_of(y, (*seen, x)) for y in self.plain & {m[1] for m in re.finditer(r'([^\s(),]+)_F\d*(?![\w\'-])', t)} - {x, *seen} if not self.has_value(y)])
    def used(self, x):
        """records a plain function that a lemma names, such as the loop of a
        callee, with a `use` line if the print does not have it
        """
        if x in self.found and not re.search(rf"(?<![\w'`-]){re.escape(x)}(?![\w'-])", self.text):
            t = next((t for t in self.near[:-1] if re.search(rf'(?m)^ *(?:unfoldable|abbrev) pub {re.escape(x)} :', t)), ''); m = re.search(r'(?m)^mod (\S+)', t); at = m and re.search(rf'(?m)^from (Deep\.{re.escape(m[1])}(?=\s)[^\n]*?)\s+use\b', self.text)
            if m: self.uses[x] = f'from {at[1] if at else "Deep." + m[1]} use {x}'
    def lines_of(self, x):
        """for the plain function x of the tree: its name there, the types of
        its arguments, with the free names of a loop first, and its lines,
        (patterns, value); None if they cannot be represented here
        """
        if x in self.found: return self.found[x]
        self.found[x] = None
        # `filter2` is `filter` at a second type
        for y in dict.fromkeys([x, re.sub(r'\d+$', '', x)]):
            for t in self.near:
                if not re.search(rf'(?m)^ *(?:unfoldable|abbrev) pub {re.escape(y)} :', t): continue
                d = Text(self.path, t).defs.get(y)
                if d is None: return None
                free = [p for p in d.params if not p[2]]; types, u = [p[1] for p in free], d.ty
                while u and u[0] in ('arrow', 'pi'): types.append(u[1] if u[0] == 'arrow' else u[2]); u = u[2] if u[0] == 'arrow' else u[3]
                if isinstance(d.clauses, str) or any(c[2] for c in d.clauses): return None
                try: lines = [([var(p[0]) for p in free] + [put(p, {}) for p in c[0]], inside(computed(put(c[1], {})), y, [p[0] for p in free])) for c in d.clauses]
                except No: return None
                # these names may mean something else in the program
                lines = [([put(p, m) for p in ps], put(v, m)) for ps, v in lines for m in [{n: var(n) if '#' in n else new(n) for p in ps for n in binds(p)}]]
                if all(len(ps) == len(types) for ps, _ in lines): self.found[x] = (y, types, lines)
                return self.found[x]
    def constructor(self, c, t):
        """the types of the fields of a constructor of the program at a given
        type; None if the program has no such constructor
        """
        for d in self.own.values():
            for n, ty in d.data or [] if isinstance(d.data, list) else []:
                if n != c: continue
                out, m = [], dict(zip(d.vars, args(t) if t else []))
                while ty[0] == 'arrow': out.append(put(ty[1], m)); ty = ty[2]
                return out
    def constructors_of(self, t): return [n for n, _ in self.own[t].data] if t in self.own and isinstance(self.own[t].data, list) else []
    def holes(self):
        """the functions and loops whose plain function is a hole, in the order
        of the file: the name, whether it is one of `rounds`, and the free
        names of a loop or None
        """
        out = []
        for m in re.finditer(r'(?m)^( *)(?:unfoldable|abbrev) pub (\S+?)(_upto)? :[^\n]*(?:\n(?!\n)[^\n]*)*?\n *\2(?:_upto \(suc n\))?(?: [^=]*)? =\s+\?(?:upto|\2)(?![\w\'])', self.text):
            above = [x for x in re.finditer(r'(?m)^mod _((?:(?!\bwhere\b)[\s\S])*)where$', self.text[:m.start()])] if m[1] else []
            loop = re.search(rf'(?m)^abbrev pub {re.escape(m[2])}_text :', self.text)
            out.append((m[2], bool(m[3]), (binders(above[-1][1]) if above else []) if loop else None))
        return out

class Block:
    """one function or loop: its clause, the lines into which this is split, and
    what is written for it
    """
    loops = False  # whether any of the blocks calls itself
    # the functions whose recursion on a constructor AnTT refused, since a call
    # gets a new constructor
    by_steps = set()
    def __init__(self, file, w, partial, rounds=False):
        global flat
        self.file, self.w, self.partial, self.rounds = file, w, partial, rounds; flat = True; d = file.defs.get(w + '-is')
        if not d or not d.ty: raise No(f'{w}: its clause has no form for loop/antt.py')
        t, self.types = d.ty, []
        while t[0] == 'pi': self.types.append((t[1], t[2])); t = t[3]
        if head(t) != '◌≡◌' or head(t[2][1]) in ('?clause', 'unfinished'): raise No(f'{w}: AnTT shows no clause')
        # the first argument is G
        self.types = self.types[1:]; raw = put(t[2][1], {}); self.clause = computed(raw)
        # a test of numbers alone was decided here, so a proof has to compute it
        self.closed_words = any((head(x) or '').endswith('b_ℤ') and None not in map(integer, args(x)) and 'wrap_int' in names(x) for x in every(raw))
        self.nested = partial and any(is_(x, 'on', 2) and is_(x[2][0], 'on', 2) for x in every(t[2][1]))
        Block.loops |= any(head(x) == 'G' for x in every(self.clause)); self.lines = self.cases(self.clause, [var(x) for x, _ in self.types])
        if not partial: self.lines = [(ps, computed(told(e))) for ps, e in self.lines]
        self.calls = [[] if rounds else self.calls_in(e) for _, e in self.lines]

    def cases(self, e, ps):
        """one line for each way in which the clause takes the arguments apart:
        the patterns of the arguments, and the clause for them
        """
        mine = {x for p in ps for x in names(p)}
        for x in every(e):
            if x[0] != 'elim': continue
            y, inside = x[1], False
            # a part of a tuple: the tuple has to be taken apart first
            while y[0] == 'proj': y, inside = y[1], True
            if y[0] == 'var' and y[1] in mine: return self.split(e, ps, y[1], [('tuple', [var('a')] * self.width(y[1])) ] if inside else [p for p, _ in x[2]])
        # a natural number that is counted down and tested
        for (_, t), p in zip(self.types, ps):
            if p[0] == 'var' and '#' not in p[1] and head(t) == 'ℕ' and any(is_(y, '◌-◌', 2) and y[2][0] == p and y[2][1][0] == 'num' for y in every(e)) \
               and any(head(y) in ('eqb', 'ltb', 'leb') and p in args(y) and any(z[0] == 'num' for z in args(y)) for y in every(e)): return self.split(e, ps, p[1], [var('zero'), app('suc', var('n'))])
        return [(ps, e)]
    def split(self, e, ps, x, patterns):
        out = []
        for p in patterns:
            q = var(p[1]) if p[0] == 'var' else ('tuple', [new(y[1]) for y in p[1]]) if p[0] == 'tuple' else ('app', p[1], [new(y[1]) for y in p[2]]); out += self.cases(computed(put(e, {x: q})), [put(y, {x: q}) for y in ps])
        return out

    def width(self, x):
        """the number of parts of a tuple: from the type of an argument, else
        two
        """
        return next((len(t[1]) for y, t in self.types if y == x and t[0] == 'times'), 2)

    def value(self, e):
        """the value of an outcome all of whose ends have a value"""
        f, xs = head(e), args(e)
        if f == 'gives' and len(xs) == 1: return xs[0]
        if f == 'G': return ('app', var(self.w), xs) if xs else var(self.w)
        if f == 'cond' and len(xs) == 3:
            # a word is below its bound
            if head(xs[2]) == 'unfinished' and is_(xs[0], 'ltb', 2) and is_(xs[1], 'gives', 1) and xs[0][2][0] == xs[1][2][0]: return xs[1][2][0]
            return app('cond', xs[0], self.value(xs[1]), self.value(xs[2]))
        if e[0] == 'elim': return ('elim', e[1], [(p, self.value(b)) for p, b in e[2]])
        if f == 'on' and len(xs) == 2: return self.value(computed(('app', xs[1], [self.value(xs[0])])))
        if x := self.of_callee(f): return ('app', var(x[0]), xs) if xs and x[1] else var(x[0]) if x[1] else self.none(x[0])
        self.none(f or e[0])
    def none(self, f): raise No(f'{self.w}: an end of the clause has no value: {f}')
    def of_callee(self, f):
        """if f is `X_F` or `X_F2` of a callee: its plain function, and whether
        this has a value
        """
        m = re.fullmatch(r'([^\s#]+)_F(\d*)', f or ''); return m and (m[1] + m[2], self.file.has_value(m[1]))
    def outcome(self, e):
        """the clause with the function itself instead of G"""
        f, xs = head(e), args(e)
        if f == 'G' and self.rounds: return app(self.w + '_upto', var('n'), *[self.outcome(x) for x in xs])
        if f == 'G': return ('app', var(self.w), [self.outcome(x) for x in xs]) if xs else var(self.w)
        if x := self.of_callee(f): y = ('app', var(x[0]), [self.outcome(z) for z in xs]) if xs else var(x[0]); return app('gives', y) if x[1] else y
        return each(e, self.outcome)

    def calls_in(self, e):
        """the recursive calls: the arguments of each call, as the plain
        function has them, and which names in them are bound around the call
        """
        out, seen = [], set()
        def go(x, bound):
            f, xs = head(x), args(x)
            if x[0] == 'var' and f == 'G': raise No(f'{self.w}: it passes itself to a function')
            if f == 'G':
                ys = [self.answers(y) for y in xs]; free = bound & {n for y in ys for n in names(y)}; key = ' '.join(show(called(y, {n: f'bound{i}' for i, n in enumerate(inner(y))}), 100) for y in ys)
                if key not in seen: seen.add(key); out.append((ys, free))
            # what follows is about the value of the first argument, which is
            # known
            if f == 'on' and len(xs) == 2 and xs[1][0] == 'lam' and not self.partial:
                go(xs[0], bound); return go(computed(('app', xs[1], [self.value(xs[0])])), bound)
            if x[0] == 'elim':
                go(x[1], bound); [go(b, bound | set(binds(p, True))) for p, b in x[2]]; return
            for y in xs if f else parts(x): go(y, bound | {n for p in x[1] for n in binds(p)} if x[0] == 'lam' else bound)
        go(e, frozenset()); return out
    def answers(self, e): return ('app', var(self.w), [self.answers(x) for x in args(e)]) if head(e) == 'G' else each(e, self.answers)

    def measure(self, t, p):
        """the size of the argument p of the type t, as a sum; None if the kit
        has no count for this type
        """
        f, k = head(t), head(p)
        if f not in ('List', 'ℕ') and f not in self.file.nodes: return None
        if p[0] == 'num' and f == 'ℕ': return {'': p[1]}
        if p[0] == 'list' and f == 'List': return {'': len(p[1])}
        if k in ('[]', 'zero'): return {'': 0}
        if is_(p, '◌∷◌', 2) or is_(p, 'suc', 1): return plus({'': 1}, self.measure(t, p[2][-1]))
        if k in self.file.fields and f in self.file.nodes:
            inner = [(g, args(p)[i]) for g, i in self.file.fields[k]]; type_ = {v[0]: x for x, v in self.file.nodes.items()}
            return plus({'': 1}, *[self.measure(var(type_[g]), x) for g, x in inner])
        return {show(p): 1}
    def size(self):
        """a number that gets smaller with each recursive call, made of as few
        arguments as possible, and what the proof has to unfold for it
        """
        rows = [(ps, xs) for (ps, _), calls in zip(self.lines, self.calls) for xs, _ in calls]
        if not rows: return '0', []
        # an argument, or a part of an argument that is a tuple: its type and
        # the way to it
        def places(t, i):
            return [p for j, u in enumerate(t[1]) for p in places(u, (*i, j))] if t[0] == 'times' else [(t, i)] if self.measure(t, var('x')) is not None else []
        def at(e, way):
            for j in way: e = computed(('proj', e, str(j)))
            return e
        can = [p for i, (_, t) in enumerate(self.types) for p in places(t, (i,))]
        for which in [[p] for p in can] + [[p, q] for i, p in enumerate(can) for q in can[i + 1:]] + ([can] if len(can) > 2 else []):
            if all(less(*[plus(*[self.measure(t, at(ys[i], way)) for t, (i, *way) in which]) for ys in (xs, ps)]) for ps, xs in rows):
                return ' + '.join(self.large(t, '.'.join(map(str, (self.types[i][0], *way))))[0] for t, (i, *way) in which), sorted({v[0] for v in self.file.nodes.values()}) if any(head(t) in self.file.nodes for t, _ in which) else []
        raise No(f'{self.w}: no argument, and no sum of two, gets smaller by a constructor in each call of itself')

    def short(self, ps, es):
        """names for what is bound in a line: `x` and `xs`, then `y` and `ys`,
        for the lists that the patterns PS take apart, `n` for a number,
        letters for the fields of the other constructors; after these the
        names that AnTT showed
        """
        taken = {x for x, _ in self.types} | {n for e in es for n in names(e) if '#' not in n} | {'G', 'calls', 'good', 'call', self.w} | ({'n'} if self.rounds else set()) | self.file.constructors | self.file.plain; k = {}
        def name(x, *bases):
            if x in k or '#' not in x: return
            n = next(n for i in range(1, 999) for b in bases for n in [f'{b}{i}' if i > 1 else b] if n not in taken); taken.add(n); k[x] = n
        def go(p):
            f, xs = head(p), args(p)
            # the head and the tail get the same letter
            if f == '◌∷◌' and p[2][0][0] == 'var':
                c = next(c for i in range(1, 999) for b in 'xyzuvw' for c in [f'{b}{i}' if i > 1 else b] if c not in taken and c + 's' not in taken); name(xs[0][1], c); taken.add(c)
                return name(xs[1][1], c + 's') if xs[1][0] == 'var' else go(xs[1])
            for x in p[1] if p[0] == 'tuple' else xs: name(x[1], *('n' if f == 'suc' else 'abcdeghijklm')) if x[0] == 'var' else go(x)
        for p in ps: go(p)
        for e in es:
            for x in in_order(e): name(x, re.sub(r"['\d]+$", '', x.split('#')[0]) or 'x')
        return k
    def text(self, ways):
        """the lines of the hand file; `ways` is 0, 1 or 2 and selects how a
        proof ends, for use after another end was refused
        """
        if self.rounds: return self.text_of_rounds(ways)
        self.file.found[self.w] = self.as_lines()
        if any(self.calls) and not self.partial:
            try: self.size()
            except No as e:
                try: return self.by_steps_(ways)
                except Bounds: raise
                except No as e2: raise No(f'{e}; and by steps: {str(e2).removeprefix(self.w + ": ")}')
            if self.w in Block.by_steps or 'all' in Block.by_steps: return self.by_steps_(ways)
        w, G = self.w, self.partial; values = [(self.outcome if G else self.value)(e) for _, e in self.lines]
        bad = {n for v in values for n in ends(self.silent(v))}
        if bad and not G or 'unfinished' in bad: self.none(sorted(bad)[-1])
        values = [self.silent(v) for v in values]; size, open_ = self.size(); o, used = [], set().union(*[{head(x) for x in every(v)} for v in values])
        for (ps, _), v in zip(self.lines, values): k = self.short(ps, [v]); o.append(' '.join([w] + [show(called(p, k), 100) for p in ps]) + ' = ' + show(called(v, k)))
        # this one is printed with `open`
        if self.appends(values) and re.search(rf'(?m)^ *abbrev pub {re.escape(w)} :', self.file.text): x, y = self.types[0][0], self.types[1][0]; o = [f'{w} {x} {y} = {x} ++ {y}']
        o += [''] + ([f'{w}_size {nested([x for x, _ in self.types], "_")} = {size}', ''] if any(self.calls) else [])
        fine = self.has_fine()
        open_ = (sorted((used & self.file.plain) - {w}) if ways else []) + open_ + (['fine', 'fits', 'fits_with'] if fine else []) + (['fits_int', 'wrap_int'] if 'wrap_int' in used or self.closed_words else []) + (['level', 'level_at', 'fits_all'] if fine and self.file.nodes else [])
        if self.nested: o += self.flat_lemma()
        if open_: o.append('unfolding ' + ' '.join(open_))
        for (ps, e), v, calls in zip(self.lines, values, self.calls):
            k = self.short(ps, [v, *[x for xs, _ in calls for x in xs]]); at = lambda x, q=0: show(called(x, k), q); lets, its = [], []
            for xs, bound in calls:
                it = 'call' if len(calls) == 1 and 'call' not in self.file.constructors else f'call{len(its) + 1}'; its.append(it)
                # for all values of an argument that depends on what is bound
                # around the call
                ys = [i for i, x in enumerate(xs) if names(x) & bound]
                vs = [f'y{i + 1}' if i in ys else at(x, 100) for i, x in enumerate(xs)]; right = ' '.join([w] + vs)
                fits = dict.fromkeys(f'wrap_int-fits {at(args(y)[0], 100)}' for x in xs for y in every(x) if is_(y, 'wrap_int', 1) and not names(x) & bound)
                lets.append(f'let {it} : ' + (' '.join(f'(y{i + 1} : {show(called(self.types[i][1], {}))})' for i in ys) + ' → ' if ys else '') + ' '.join(['G'] + vs) + ' ≡ ' + (right if G else f'gives ({right})')
                            + ' = ' + (f'λ {" ".join(f"y{i + 1}" for i in ys)}. ' if ys else '') + f'calls {nested([v if i in ys else at(x) for i, (x, v) in enumerate(zip(xs, vs))], "tt")} omega ' + (f'(grind ({", ".join(fits)}))' if fits else 'grind') + ' in')
            all_ = ', '.join(its); one = f'({all_})' if len(its) > 1 else all_; wide = any(b for _, b in calls)
            # it holds by computing alone
            there = head(e) != 'cond' and e[0] != 'elim' and not any(number(p) == 0 or is_(p, 'suc', 1) for p in ps)
            last = ('grind', 'first_of (grind_qf, cc)', 'refl')[ways]; end = f'{("grind", "grind_qf", "cc")[ways]} ({all_})' if wide else f'rw {one} {f"({last})" if " " in last else last}' if its else '' if there and ways != 1 else last
            if self.nested: more = ', '.join([*its, f'{w}-flat']); end = (f'simp ({more})', f'rw {one} grind' if its else 'grind', f'grind ({more})')[ways]
            o.append(('\n    ' if lets else ' ').join([f'{w}-solves G {nested([at(p) for p in ps], "_")} calls good ='] + lets + [' '.join([f'{w}-is G'] + [at(p, 100) for p in ps]) + (f' ∙ {end}' if end else '')]))
        return [l for x in o for l in x.split('\n')]
    def large(self, t, x):
        """how large an argument is, as terms, one for each part of a tuple: for
        `size`, and for the number of rounds that it may take
        """
        f = head(t[1] if t[0] == 'paren' else t)
        if t[0] == 'times': return [y for i, u in enumerate(t[1]) for y in self.large(u, f'{x}.{i}')]
        return [f'length {x}'] if f == 'List' else [x] if f == 'ℕ' else [f'magnitude {x}'] if f == 'ℤ' else [f'{self.file.nodes[f][0]} {self.file.nodes[f][1]}{x}'] if f in self.file.nodes else []
    def flat_lemma(self):
        return [f'{self.w}-flat : {{A B C : Type 0}} (o : Outcome A) (f : A → Outcome B) (g : B → Outcome C) → on (on o f) g ≡ on o (λ x. on (f x) g)', 'unfolding on', f'{self.w}-flat (gives x) f g = refl', f'{self.w}-flat throws f g = refl',
                f'{self.w}-flat unfinished f g = refl', '']
    def text_of_rounds(self, ways=0):
        w, xs = self.w, [x for x, _ in self.types]; o = [' '.join([w + '_upto', 'zero', *xs]) + ' = throws']; proofs = []
        for ps, e in self.lines:
            v = self.silent(self.outcome(e)); k = self.short(ps, [v]); at = ' '.join(show(called(p, k), 100) for p in ps); o.append(f'{w}_upto (suc n) {at} = {show(called(v, k))}')
            if 'unfinished' in ends(v): self.none('unfinished')
            proofs.append(f'{w}-more n {nested([show(called(p, k)) for p in ps], "u")} good = {w}-is ({w}_upto n) {at}' + (f' ∙ {("simp", "grind", "grind")[ways]} {w}-flat' if self.nested else ' ∙ grind' if any(number(p) == 0 or is_(p, 'suc', 1) for p in ps) else ''))
        # such as the `n` that a loop counts up to
        free = [(x, t) for x, t, implicit in self.file.defs[w].params if not implicit]
        many = ' + '.join([y for x, t in self.types + free for y in self.large(t, x)] + [str(n) for n in [self.up_to()] if n])
        return o + [''] + (self.flat_lemma() if self.nested else []) + [f'{w}_rounds {nested(xs, "_")} = ' + (f'suc ({many})' if many else '1'), ''] + proofs
    def up_to(self):
        """the greatest number that a test compares with an argument which a
        recursive call changes, as 32 in `if n >= 32 then 1 else 2 * f (n
        + 1)` and in `n - 30 >= 2`: the function may take this many more
        rounds; else 0
        """
        out = [0]
        for ps, e in self.lines:
            calls = [args(x) for x in every(e) if head(x) == 'G']; changed = {offset(p)[0] for ys in calls for p, y in zip(ps, ys) if show(bare(y)) != show(p)} - {''}
            tests = [[offset(bare(y)) for y in args(x)] for x in every(e) if (head(x) or '').removesuffix('_ℤ') in ('eqb', 'ltb', 'leb') and len(args(x)) == 2]
            out += [abs(b[1] - a[1]) for t in tests for a, b in (t, t[::-1]) if a[0] in changed and b[0] == '']
        return max(out)
    def has_fine(self):
        "whether `good` has the bounds of the arguments"
        m = re.search(rf'(?m)^ *{re.escape(self.w)}-solves\s*:(?:[^\n]*\n)(?: +[^\n]*\n)*', self.file.text); return bool(m and re.search(r'\bfine\b', m[0]))
    # its lines have no recursive call, so no lemma can follow them by recursion
    def by_steps_(self, ways): o = Steps(self).text(ways); self.file.found[self.w] = None; return o
    def as_lines(self):
        """the plain function in the form that `lines_of` returns for other
        files, used for what is written next in this file; None if it has no
        value
        """
        try: values = [self.silent(self.value(e)) for _, e in self.lines]
        except No: return None
        free = [p for p in self.file.defs[self.w].params if not p[2]]
        return self.w, [t for _, t, _ in free] + [t for _, t in self.types], [([var(x) for x, *_ in free] + ps, inside(v, self.w, [x for x, *_ in free])) for (ps, _), v in zip(self.lines, values)]
    def appends(self, values):
        """whether the function is `++`, which AnTT has. It is then printed with
        `open`, so that its callers have it under that name, along with what
        is proved about it
        """
        cons = lambda x, y: app('◌∷◌', x, y); ps = [p for p, _ in self.lines]
        return len(ps) == 2 and all(len(p) == 2 for p in ps) and ps[0][0] == var('[]') and values[0] == ps[0][1] and is_(ps[1][0], '◌∷◌', 2) and values[1] == cons(args(ps[1][0])[0], app(self.w, args(ps[1][0])[1], ps[1][1]))
    def silent(self, e):
        """simplifies a call stack that is passed on: `on x λ y. unfinished` is
        x where it is never evaluated, which AnTT checks
        """
        return e[2][0] if is_(e, 'on', 2) and e[2][1][0] == 'lam' and e[2][1][2] == var('unfinished') and e[2][0][0] == 'var' else each(e, self.silent)

class Steps:
    """a function in which a number gets smaller, or a list that a callee cut,
    and not an argument by a constructor. `NAME_turn` is one turn of it, with
    `go` for the calls. `NAME_upto n` takes at most n turns, and NAME takes
    one turn more than its arguments are large. By `NAME-eq`, NAME is the
    turn with NAME itself for the calls
    """
    def __init__(self, block):
        self.b, self.file, self.w = block, block.file, block.w; self.lemmas, self.known_of, self.firsts, self.count = [], {}, {}, 0; ty = self.file.defs[self.w].ty
        for _ in block.types: ty = ty[2]
        self.result = ty; self.values = [block.silent(block.value(e)) for _, e in block.lines]
        self.rows = [(ps, ys, before) for (ps, _), v in zip(block.lines, self.values) for ys, before in self.calls_in(v)]; self.measures = self.size()
    def no(self, why): raise No(f'{self.w}: {why}')

    def calls_in(self, v):
        """the recursive calls in a value: the arguments of each call, and what
        the tests and cases before it say; for a call that occurs twice, what
        they say at both places
        """
        out = {}
        def go(x, before):
            f, xs = head(x), args(x)
            if f == self.w:
                if not xs: self.no('it passes itself to a function')
                if any(self.w in names(y) for y in xs): self.no('a call of itself has another one in its argument')
                key = show(x); its = [(show(a), show(b)) for a, b in before]; out[key] = (xs, before if key not in out else [c for c in out[key][1] if (show(c[0]), show(c[1])) in its]); return
            if f == 'cond' and len(xs) == 3: go(xs[0], before); go(xs[1], before + [(xs[0], TRUE)]); return go(xs[2], before + [(xs[0], FALSE)])
            if x[0] == 'elim': go(x[1], before); [go(b, before + [(x[1], p)]) for p, b in x[2]]; return
            if x[0] == 'lam' and self.w in names(x): self.no('a call of itself depends on what a function binds')
            for y in parts(x): go(y, before)
        go(v, []); return list(out.values())

    # ---- what is not longer than an argument
    def upper(self, t, e, known, own=None):
        """sums that bound the size of e, of the type t, from above: one for
        each way in which its value may come about, each with the facts for
        it and the cases that it depends on
        """
        if e[0] == 'var' and e[1] in known: return known[e[1]]
        f, xs = head(e), args(e); more = lambda *us: [(plus(*[u[0] for u in x]), sum([u[1] for u in x], []), set().union(*[u[2] for u in x])) for x in itertools.product(*us)][:64]; one = [({'': 1}, [], set())]
        if f == '◌∷◌' and len(xs) == 2: return more(one, self.upper(t, xs[1], known, own))
        if f == 'suc' and len(xs) == 1: return more(one, self.upper(t, xs[0], known, own))
        if f == '◌++◌' and len(xs) == 2: return more(self.upper(t, xs[0], known, own), self.upper(t, xs[1], known, own))
        y, way = split_way(e); g, ys = head(y), args(y)
        if own and (g, way) == own[:2] and len(ys) == own[3]: return [(u[0], u[1] + [(own[4], ys)], u[2]) for u in self.upper(t, ys[own[2]], known, own)]
        if head(t) == 'List' and g and ys and g != self.w:
            for j, name in self.not_longer(g, way):
                if len(ys) > j: return [(u[0], u[1] + [(name, ys)], u[2]) for u in self.upper(t, ys[j], known, own)]
        return [(self.b.measure(t, e) or {show(e): 1}, [], set())]
    def not_longer(self, g, way):
        """the position of an argument that the list (g ..).way is never longer
        than, and the name of the lemma that says so, by recursion on the
        lines of g
        """
        if (g, way) in self.known_of: return self.known_of[g, way]
        self.known_of[g, way] = []; found = self.file.lines_of(g)
        for j, t in enumerate(found[1] if found else []):
            if head(t) != 'List' or not found[2] or all(len(ps[j]) == 2 and ps[j][1] == '[]' for ps, _ in found[2]): continue
            name = self.new_name('shorter'); clauses = []
            for ps, v in found[2]:
                hints = []; self.known_of[g, way] = []
                for e, before in ends_at(v, way):
                    us = self.upper(t, e, self.cases(t, before), (found[0], way, j, len(ps), name))
                    if not all(self.at_most(u[0], self.b.measure(t, ps[j])) for u in us): break
                    hints += [h for u in us for h in u[1] if h not in hints]
                else: clauses.append((ps, hints)); continue
                break
            if len(clauses) == len(found[2]): self.lemma(name, g, found, clauses, lambda xs: f'length {self.at_way(g, xs, way) if way else "(" + self.at_way(g, xs, way) + ")"} ≤ length {xs[j]}'); self.known_of[g, way] = [(j, name)]; break
        return self.known_of[g, way]
    def at_way(self, g, xs, way): s = ' '.join([g, *xs]); return f'({s})' + ''.join(f'.{i}' for i in way) if way else s
    def at_most(self, a, b): return all(n <= (b or {}).get(k, 0) for k, n in a.items())
    def lemma(self, name, g, found, clauses, says, more=(), last=lambda xs: []):
        """adds a lemma about each value of g, with a case for each line of g"""
        xs = [f'x{i + 1}' for i in range(len(found[1]))]; o = [f'{name} : ' + ' '.join(f'({x} : _)' for x in (*xs, *more)) + f' → {says(xs)}', f'unfolding {g}']
        for ps, hints in clauses:
            k = self.b.short(ps, [*ps, *[y for h in hints for y in h[1]]]); at = lambda x: show(called(x, k), 100)
            o.append(' '.join([name, *map(at, ps), *last(ps)]) + ' = grind' + self.listed(hints, at))
        self.lemmas.append(o); self.file.used(g)
    # `text` numbers the lemmas that it keeps
    def new_name(self, kind): self.count += 1; return f'{self.w}-{kind}§{self.count}'
    def listed(self, hints, at): return ' (' + ', '.join(dict.fromkeys(' '.join([n, *map(at, xs)]) for n, xs in hints)) + ')' if hints else ''
    def cases(self, t, before):
        """the sizes of the names that the cases before a place bind: the value
        that is taken apart is larger
        """
        known = {}
        for i, (a, p) in enumerate(before):
            if p[0] != 'app': continue
            inner = [('List', p[2][1])] if head(p) == '◌∷◌' else [(next((x for x, v in self.file.nodes.items() if v[0] == g), None), args(p)[n]) for g, n in self.file.fields.get(head(p), [])]
            for f, x in inner:
                if x[0] == 'var': known[x[1]] = [(plus(u[0], {'': -1}), u[1], u[2] | {i}) for u in self.upper(var(f), a, known)]
        return known

    # ---- the first element of the list that a callee leaves
    def first(self, g, way):
        """what the tests before it say about the first element of each list
        that (g ..).way can be, with `§i` for the arguments and `◦` for
        the element: one of these rows of tests holds, each test with its
        result. Also the name of the lemma
        """
        if (g, way) in self.firsts: return self.firsts[g, way]
        self.firsts[g, way] = None; found = self.file.lines_of(g); stay = set(range(99)); rows, clauses = [], []
        for ps, v in found[2] if found else []:
            again = []
            for e, before in ends_at(v, way):
                y, w = split_way(e)
                if head(y) == found[0] and w == way: stay &= {i for i, (p, x) in enumerate(zip(ps, args(y))) if p == x}; again.append(('', args(y))); continue
                if e == var('[]'): continue
                if not is_(e, '◌∷◌', 2) or e[2][0][0] != 'var': return None
                m = {**{p[1]: var(f'§{i}') for i, p in enumerate(ps) if p[0] == 'var'}, e[2][0][1]: var('◦')}; row = [(put(t, m), b) for t, b in before if b in (TRUE, FALSE) and not names(t) & {n for p in ps for n in binds(p)} - set(m)]
                if row not in rows: rows.append(row)
            clauses.append((ps, again))
        rows = [[(t, b) for t, b in row if all(int(n[1:]) in stay for n in names(t) if n[0] == '§')] for row in rows]
        if not rows or [] in rows: return None
        name = self.new_name('first'); all_ = lambda o, xs: functools.reduce(lambda a, b: app(o, a, b), xs)
        test, out = rows[0][0] if len(rows) == 1 and len(rows[0]) == 1 else (all_('◌||◌', [all_('◌&&◌', [t if b == TRUE else app('not', t) for t, b in row]) for row in rows]), TRUE)
        self.lemma(name, g, found, [(ps, [(name, [*ys, var('y0'), var('ys0')]) for _, ys in again]) for ps, again in clauses],
                   lambda xs: f'{self.at_way(g, xs, way)} ≡ y0 ∷ ys0 → {show(put(test, {**{f"§{i}": var(x) for i, x in enumerate(xs)}, "◦": var("y0")}), 5)} ≡ {show(out)}', ('y0', 'ys0'), lambda ps: ['y0', 'ys0', 'is0'])
        self.firsts[g, way] = (rows, name); return self.firsts[g, way]
    def opened(self, t, e, before):
        """like `upper`, for an argument of a callee that a case before it took
        apart: one step of the callee is computed there
        """
        for i, (a, p) in enumerate(before):
            if p[0] != 'app' or show(a) not in {show(x) for x in every(e)}: continue
            (y, way), (z, w), rows, hints = split_way(swapped(e, a, p)), split_way(a), [{}], []
            if head(p) == '◌∷◌' and args(z) and (f := self.first(head(z), w)):
                m = {**{f'§{n}': x for n, x in enumerate(args(z))}, '◦': p[2][0]}; rows = [{show(computed(put(t, m))): b for t, b in row} for row in f[0]]; hints = [(f[1], [*args(z), *p[2], var(f'§is{i}')])]
            found = self.file.lines_of(head(y) or '')
            for ps, v in found[2] if found and args(y) else []:
                ms = [match(q, x) for q, x in zip(ps, args(y))]
                if None in ms: continue
                known = self.cases(t, before); us = []
                for end, its in ends_at(computed(put(v, {k: x for m in ms for k, x in m.items()})), way):
                    # no list that is taken apart here begins like this
                    if all(any(b in (TRUE, FALSE) and row.get(show(x), b) != b for x, b in its) for row in rows): continue
                    us += [(u[0], u[1] + hints, u[2] | {i}) for u in self.upper(t, end, known)]
                return us, i, head(y)
        return [], None, None

    # ---- the size
    def facts(self, before):
        natural = [('', x, 0) for x, t in self.b.types if head(t) == 'ℕ']
        return natural + [f for t, b in before if b in (TRUE, FALSE) for f in facts_of(t, b == TRUE)]
    def moved(self, p, y):
        """how a call changes a number: `same`; `part`, if the new number is the
        quotient of the old one by a literal above 1, rounded down; `toward`,
        if it is such a quotient rounded toward 0, or the remainder of a
        division by the old number: these two are nearer to 0 also where the
        old number is below 0; or the number by which the new one is larger;
        None for any other change
        """
        y = bare(y)
        if show(p) == show(y): return 'same'
        f, (a, b) = head(y), args(y) if len(args(y)) == 2 else (y, y)
        if f in ('floor_quot', '◌/◌', '◌/ℤ◌') and show(a) == show(p) and offset(b)[0] == '' and offset(b)[1] > 1: return 'toward' if f == '◌/ℤ◌' else 'part'
        if f in ('floor_rem', '◌%◌', '◌%ℤ◌') and show(b) == show(p): return 'toward'
        (a, n), (b, m) = offset(p), offset(y); return m - n if a == b != '' else None
    def bound(self, p, before, up, to=''):
        """the literal that the tests before a call set as a bound for the
        number p, from above or from below, as its distance above TO
        """
        x, n = offset(p); d = distances(self.facts(before), x, to); m = d.get((x, to) if up else (to, x)); return None if m is None else m + n if up else n - m
    def number(self, t, i, way, at):
        """a size for a number that is an argument, such that no call makes it
        larger: its text for a given name and the other arguments, and for
        each call None where it stays the same, else the tests by which it
        falls
        """
        whole = head(t) == 'ℤ'; rows = [(ps, before, at(ps[i], way), at(ys[i], way)) for ps, ys, before in self.rows]; moves = [self.moved(p, y) for *_, p, y in rows]; steps = [m for m in moves if isinstance(m, int)]; part = {'part', 'toward'} & set(moves)
        up = any(n > 0 for n in steps)
        if None in moves or not steps and not part or up and (part or any(n < 0 for n in steps)): return None
        # what the tests compare the number with: a literal, an argument that
        # each call passes on unchanged, or a free name of a loop
        tos = [(lambda ps: '', lambda arg: '')]
        if steps and not any(head(y) == 'wrap_int' for *_, y in rows): tos += [(lambda ps, j=j: show(ps[j]), lambda arg, j=j: arg(j)) for j, (_, u) in enumerate(self.b.types) if j != i and show(u) == show(t) and all(ps[j][0] == 'var' and ps[j] == ys[j] for ps, ys, _ in self.rows)] \
            + [(lambda ps, x=x: x, lambda arg, x=x: x) for x, u, implicit in self.file.defs[self.w].params if show(u) == show(t) and not implicit]
        for to, text in tos:
            limits = [self.bound(p, before, up, to(ps)) if isinstance(m, int) else 1 for (ps, before, p, _), m in zip(rows, moves) if m != 'same']
            if None in limits or text(str) and not whole and not up: continue
            limit = max(limits) + 1 if up else min(limits) - 1; out = []
            if not whole and limit < 0: continue
            for (ps, before, p, _), m in zip(rows, moves):
                least = limit if isinstance(m, int) and whole else 0
                holds = lambda b: (n := self.bound(p, b, up, to(ps))) is not None and (n < limit if up else n > least) or m == 'toward' and not steps and any(x == '' and (y, k) == offset(p) or y == '' and (x, -k) == offset(p) for x, y, k, *apart in self.facts(b) if apart)
                need = list(range(len(before)))
                if m != 'same' and not holds(before): break
                for j in range(len(before)):
                    if m != 'same' and holds([before[n] for n in need if n != j]): need.remove(j)
                out.append(None if m == 'same' else need)
            else: return lambda x, arg: self.gap(whole, up, bool(steps), limit, text(arg), x), out
    def gap(self, whole, up, steps, limit, to, x):
        """the text of a size that falls: x itself, or how far x is below TO
        plus the limit, or how far above
        """
        if not whole and not up: return x
        if not steps: return f'magnitude {x}'
        end = (f'{to} + {limit}' if limit else to) if to and not whole else str(limit) if not whole else show(literal(limit)) if not to else to if not limit else f'{to} {"+" if limit > 0 else "-"}ℤ pos {abs(limit)}'
        if not whole: return f'{end} - {x}'
        return f'positive_part ({end} -ℤ {x})' if up else f'positive_part ({x} -ℤ {end})' if not to or not limit else f'positive_part ({x} -ℤ ({end}))'
    def size(self):
        """what gets smaller with each recursive call, as text for the names
        of the arguments; and for each call the facts for it, the cases and
        tests that they depend on, and what the proof unfolds
        """
        b = self.b
        if not self.rows: self.no('it does not call itself')
        def places(t, i): return [p for j, u in enumerate(t[1]) for p in places(u, (*i, j))] if t[0] == 'times' else [(t, i)]
        def at(e, way):
            for j in way: e = computed(('proj', e, str(j)))
            return e
        can = []
        for i, (_, t) in enumerate(b.types):
            for u, (_, *way) in places(t, (i,)):
                if head(u) in ('ℤ', 'ℕ') and (n := self.number(u, i, way, at)): can.append((u, i, way, n[0], [None if x is None else x for x in n[1]]))
                elif head(u) != 'ℤ' and b.measure(u, var('x')) is not None: can.append((u, i, way, lambda x, arg, u=u: b.large(u, x)[0], None))
        for which in [[p] for p in can] + [[p, q] for i, p in enumerate(can) for q in can[i + 1:]] + ([can] if len(can) > 2 else []):
            for deep in (False, True):
                out = []
                for r, (ps, ys, before) in enumerate(self.rows):
                    self.opens = None; total, old = [({}, [], set())], {}
                    for u, i, way, _, needs in which:
                        p, y = at(ps[i], way), at(ys[i], way)
                        if needs is not None: new_ = [({f'number{i}{way}': 1, '': 0 if needs[r] is None else -1}, [], set(needs[r] or []))]; old = plus(old, {f'number{i}{way}': 1})
                        else:
                            new_, old = [], plus(old, b.measure(u, p))
                            if deep: new_, on_, g = self.opened(u, y, before); self.opens = (on_, g) if new_ else self.opens
                            new_ = new_ or self.upper(u, y, self.cases(u, before))
                        total = [(plus(x[0], z[0]), x[1] + z[1], x[2] | z[2]) for x in total for z in new_][:64]
                    if not all(less(x[0], old) for x in total): break
                    hints = []; [hints.append(h) for x in total for h in x[1] if h not in hints]; out.append((hints, set().union(*[x[2] for x in total]), self.opens))
                else: self.falls = out; return which
        self.no('the tests before it do not show that an argument, or a sum of two, gets smaller in each call of itself')

    # ---- the text
    def cut_lists(self):
        """whether a call gets a list that is not a part of an argument but made
        by a callee
        """
        return any('List' in show(t) and (names(y) & {n for _, p in before for n in binds(p, True)} or any(args(z) and head(z) in self.file.plain for z in every(y))) for _, ys, before in self.rows for y, (_, t) in zip(ys, self.b.types))
    def typed(self, p, t):
        """the types of the names in a pattern, as far as they can be determined"""
        f, xs = head(p), args(p); inner = args(t) if t else []
        if p[0] == 'var': return {} if p[1] in CONSTANTS | self.file.constructors else {p[1]: t}
        us = inner * 2 if f == '◌∷◌' and len(inner) == 1 else [t] if f == 'suc' else inner if f == 'some' else t[1] if p[0] == 'tuple' and t and t[0] == 'times' else []
        if f == '◌∷◌': us = [*inner, t] if inner else []
        if not us and (d := self.file.constructor(f, t)): us = d
        xs = p[1] if p[0] == 'tuple' else xs; us = us if len(us) == len(xs) else [None] * len(xs); return {k: v for q, u in zip(xs, us) for k, v in self.typed(q, u).items()}
    def any_value(self, t, deep=3):
        """some value of a type, for zero turns: it is never reached"""
        f = head(t); plain = {'List': '[]', 'ℕ': '0', 'ℤ': 'pos 0', 'Bool': 'false', 'Option': 'none', 'Unit': 'tt'}
        if f in plain: return plain[f]
        if x := next((x for x, u in self.b.types if show(u) == show(t)), None): return x
        if t[0] == 'times' and None not in (xs := [self.any_value(u, deep) for u in t[1]]): return f'({", ".join(xs)})'
        for c in self.file.constructors_of(f) if deep else []:
            if None not in (xs := [self.any_value(u, deep - 1) for u in self.file.constructor(c, t) or []]): return ' '.join([c] + [f'({x})' if ' ' in x and x[0] != '(' else x for x in xs])
        return None
    def fall(self, call, falls, ps, types_, k):
        """for one call: names for the cases and tests that its proof depends
        on, as binders and as arguments, and the proof that the call is
        smaller. If this needs a lemma, the lemma is added to FALLS
        """
        (_, ys, before), (hints, need, opens) = call; at = lambda x, q=0: show(called(x, k), q); name_of = lambda n: k.get(n, n); need, free = set(need), {n for y in ys for n in names(y)}
        # includes each case that binds a name of the call, or a name of such a
        # case
        for _ in before:
            need |= {i for i, (_, p) in enumerate(before) if p not in (TRUE, FALSE) and set(binds(p, True)) & free}; free |= {n for i in need for n in names(before[i][0])}
        order = sorted(need); is_of = {i: self.word(f'is{n + 1 if n else ""}') for n, i in enumerate(order)}; around = [n for i in order if before[i][1] not in (TRUE, FALSE) for n in binds(before[i][1], True)]
        conds = ''.join(f'{at(before[i][0], 5)} ≡ {at(before[i][1], 5)} → ' for i in order); vs = [name_of(n) for n in around] + [is_of[i] for i in order]
        parts_ = lambda es: [functools.reduce(lambda e, j: computed(('proj', e, str(j))), way, es[i]) for _, i, way, *_ in self.measures]
        size = lambda es: ' + '.join(says(at(e, 100), lambda j: at(es[j], 100)) for (_, _, _, says, _), e in zip(self.measures, parts_(es)))
        if hints or any(needs is not None for *_, needs in self.measures):
            lemma = f'{self.w}-falls{len(falls) + 1 if falls else ""}'; used = [n for e in (*parts_(ys), *parts_(ps), *[before[i][0] for i in order]) for n in names(e)]; mine = [n for n in types_ if n in used]
            facts = [' '.join([h, *[is_of[int(x[1][3:])] if x[0] == 'var' and x[1][:3] == '§is' else at(x, 100) for x in xs]]) for h, xs in hints]; proof = 'grind' + (f' ({", ".join(facts)})' if facts else '')
            step = opens and opens[1]; opened = [step] if step else [f for f in ('floor_quot', 'floor_rem', 'wrap_int') if any(head(x) == f for y in parts_(ys) for x in every(y))]
            falls.append([f'{lemma} :' + ''.join(f' ({name_of(n)} : {show(types_[n]) if types_[n] else "_"})' for n in mine) + ''.join(f' ({name_of(n)} : _)' for n in around) + f' → {conds}{size(ys)} < {size(ps)}']
                         + ([f'unfolding {" ".join(opened)}'] if opened else []) + [' '.join([lemma, *map(name_of, mine), *vs]) + ' = ' + (f'rw {is_of[opens[0]]} ({proof})' if step else proof)])
            smaller = '(' + ' '.join([lemma, *map(name_of, mine), *vs]) + ')'
        else: smaller = 'omega'
        return ''.join(f'({name_of(n)} : _) ' for n in around) + ('→ ' if around else '') + conds, f'λ {" ".join(vs)}. ' if vs else '', smaller
    def word(self, x): """x, or another name if the program has a constructor of that name"""; return x if x not in self.file.constructors else self.word(x + '_')
    def text(self, ways=0):
        "the lines of the hand file, `ways` as in `Block.text`"
        b, w, types = self.b, self.w, [t for _, t in self.b.types]; fine = ' fine fits fits_with' if b.has_fine() else ''; none_ = self.any_value(self.result); turn, near, solves, falls = [], [], [], []; go, go2, same, m, n, p, q, l = map(self.word, ('go', 'go2', 'same', 'm', 'n', 'p', 'q', 'l'))
        if none_ is None: self.no(f'no value of its type is known: {show(self.result)}')
        if fine and self.cut_lists(): raise Bounds(f'{w}: the bounds of the elements of a list that a callee cut are not shown')
        xs, ys = [x for x, _ in b.types], [f'y{i + 1}' for i in range(len(types))]; X, Y = ' '.join(xs), ' '.join(ys); F = ' → '.join([*[show(t, 1) for t in types], show(self.result)]); bound = lambda vs: ' '.join(f'({v} : {show(t)})' for v, t in zip(vs, types))
        size = lambda vs: ' + '.join(says('.'.join([vs[i], *map(str, way)]), lambda j: vs[j]) for _, i, way, says, _ in self.measures); par = lambda s: f'({s})' if ' ' in s else s; rows = iter(zip(self.rows, self.falls)); used = set().union(*[{head(x) for x in every(v)} for v in self.values])
        for (ps, _), v in zip(b.lines, self.values):
            calls = [next(rows) for _ in self.calls_in(v)]; k = b.short(ps, [v, *[t for (_, zs, before), _ in calls for t in (*zs, *[y for c in before for y in c])]]); at = lambda x, q=0: show(called(x, k), q); pats, types_ = ' '.join(at(p, 100) for p in ps), {}
            for pattern, t in zip(ps, types): types_ |= self.typed(pattern, t)
            turn.append(f'{w}_turn {go} {pats} = {at(called(v, {w: go}))}'); lets, lets2 = [], []; its = ['call'] if len(calls) == 1 and 'call' not in self.file.constructors else [f'call{n + 1}' for n in range(len(calls))]
            for it, call in zip(its, calls):
                zs = call[0][1]; to = ' '.join(at(z, 100) for z in zs); before, lam, smaller = self.fall(call, falls, ps, types_, k); fits = dict.fromkeys(f'wrap_int-fits {at(args(y)[0], 100)}' for z in zs for y in every(z) if is_(y, 'wrap_int', 1))
                lets.append(f'let {it} : {before}{go} {to} ≡ {go2} {to} = {lam}{same} {to} {smaller} in')
                lets2.append(f'let {it} : {before}G {to} ≡ gives ({w} {to}) = {lam}calls {nested([at(z) for z in zs], "tt")} {smaller} ' + (f'(grind ({", ".join(fits)}))' if fits else 'grind') + ' in')
            end = f'{("grind only", "grind", "grind_qf only")[ways]} ({", ".join(its)})' if its else 'refl'; join = lambda *ls: ('\n    ' if its else ' ').join(ls)
            near.append(join(f'{w}-near {go} {go2} {pats} {same} =', *lets, end)); solves.append(join(f'{w}-solves G {nested([at(p) for p in ps], "_")} calls good =', *lets2, f'{w}-is G {pats} ∙ rw ({w}-eq {pats}) {par(end if its or head(v) != "cond" and v[0] != "elim" else ("grind", "first_of (grind_qf, cc)", "refl")[ways])}'))
        open_ = ''.join(f' {f}' for f in sorted((used & self.file.plain) - {w})) if ways else ''; open_ += fine + (' fits_int' if fine and ways and 'wrap_int' in used else '') + (' wrap_int' if b.closed_words else '') + (' level level_at fits_all' if fine and self.file.nodes else '')
        kept = []; [kept.insert(0, x) for x in reversed(self.lemmas) if any(re.search(re.escape(x[0].split()[0]) + r'(?!\d)', y) for z in (*falls, *kept) for y in z)]
        o = [f'unfoldable pub {w}_turn : ({F}) → {F}', *turn, '', f'unfoldable pub {w}_upto : ℕ → {F}', f'{w}_upto zero {X} = {none_}', f'{w}_upto (suc {n}) {X} = {w}_turn ({w}_upto {n}) {X}', '',
             f'{w} {X} = {w}_upto (suc {par(size(xs))}) {X}', '', f'{w}_size {nested(xs, "_")} = {size(xs)}', '', *[l for x in (*kept, *falls) for l in (*x, '')],
             f'{w}-near : ({go} {go2} : {F}) {bound(xs)} → ({bound(ys)} → {size(ys)} < {size(xs)} → {go} {Y} ≡ {go2} {Y}) → {w}_turn {go} {X} ≡ {w}_turn {go2} {X}', f'unfolding {w}_turn', *near, '',
             f'{w}-enough : ({m} {n} : ℕ) {bound(xs)} → {size(xs)} < {m} → {size(xs)} < {n} → {w}_upto {m} {X} ≡ {w}_upto {n} {X}', f'unfolding {w}_upto', f'{w}-enough zero {n} {X} {p} {q} = absurd omega', f'{w}-enough (suc {m}) zero {X} {p} {q} = absurd omega',
             f'{w}-enough (suc {m}) (suc {n}) {X} {p} {q} = {w}-near ({w}_upto {m}) ({w}_upto {n}) {X} λ {Y} {l}. {w}-enough {m} {n} {Y} (omega ({l}, {p})) (omega ({l}, {q}))', '',
             f'pub {w}-eq : {bound(xs)} → {w} {X} ≡ {w}_turn {w} {X}', f'unfolding {w} {w}_upto', f'{w}-eq {X} = {w}-near ({w}_upto {par(size(xs))}) {w} {X} λ {Y} {l}. {w}-enough {par(size(xs))} (suc {par(size(ys))}) {Y} {l} omega', '',
             f'unfolding {w}_turn{open_}', *solves]
        o = '\n'.join(o); kinds = []
        for x in kept: name = x[0].split()[0]; kind = name.split('§')[0]; kinds.append(kind); o = re.sub(re.escape(name) + r'(?!\d)', kind + (str(n_) if (n_ := kinds.count(kind)) > 1 else ''), o)
        return o.split('\n')

def written(path, partial=False, ways=0):
    """the text for a printed file with its clauses: the sections of a hand
    file without its first line; empty if the print has no hole for a plain
    function
    """
    f = Print(path); o = []
    for w, rounds, free in f.holes():
        lines = Block(f, w, partial, rounds).text(ways)
        o += [f'mod {w}' + ''.join(f' ({x} : _)' for x in free) + ' where'] + ['  ' + l if l else l for l in lines] + [''] if free is not None else lines + ['']
    return '\n'.join([*f.uses.values(), ''] * bool(f.uses) + o)

def asked_about(path, name, order):
    """the functions without a loop whose value is tested before an exception,
    such as the divisor in `cond (eqb_ℤ (paysInYear x2) (pos 0)) throws
    ..`: with their text in the clause, the test may be decided
    """
    t = open(path).read(); near = os.path.dirname(path); out = {}
    helpers = {l.split()[1] for l in open(order) if l.startswith('+ ') and 'helper' in l.split()[2:]} - {name} if os.path.exists(order) else set()
    words = {m[1]: n for f in os.listdir(near) if f.startswith('Eq') for u in [open(f'{near}/{f}').read()] if (n := u.split(':', 1)[0].removeprefix('-- ')) in helpers for m in [re.search(r'-- ---- the function\s+abbrev pub (\S+)_type :', u)] if m}
    for c in re.finditer(r'\S+-is :((?:(?!\n *unfolding )[\s\S])*)', t):
        for m in re.finditer(r'\bcond\s+(?=\()', c[1]):
            end = closing(c[1], m.end())
            if re.match(r'\s*\(?\s*throws\b', c[1][end:]): out |= {words[x]: 0 for x in re.findall(r"[\w']+", c[1][m.end():end]) if x in words}
    return list(out)
def of_rounds(path):
    """for the accepted file of a function that gives an outcome: where it says
    nothing about the Core although nothing throws there
    """
    f = Print(path); its = sorted(f.rounds_of(re.findall(r'(?m)^abbrev pub (\S+)_F :', f.text)[-1])); return f', `throws` where the rounds of {", ".join(its)} end' if its else ''
NOBODY = '-- The plain function is by writes.py, from the Core: a fault of the program is in it too, so the theorem says what the Core does. No spec says what it should do.'
# writes.py or skeleton.py failed, which says nothing about the function
ITSELF = 'no answer, since writes.py itself fails: '
def not_printed(r):
    """why skeleton.py left no print: what it says about the function, or the
    end of a Python error message
    """
    s = (r.stdout + r.stderr).strip()[-300:]; return ITSELF + s.split('\n')[-1] if r.returncode < 0 or 'Traceback (most recent call last)' in r.stderr else f'not written: {s}'
def tried(base, name, *given, helper=False):
    """tries each variant with a fresh print: first as requested, then without
    the bounds of the arguments, then with outcomes instead of values; and
    each text with three ends for its proofs. Returns the module and the
    messages
    """
    src = f'{base}/antt/src'; run = lambda *a: subprocess.run([sys.executable, *a], capture_output=True, text=True)
    # a tree of make.sh is then no longer the one that it made
    os.makedirs(f'{base}/written', exist_ok=True); [os.remove(f'{base}/{x}') for x in ('finished', 'from.hands') if os.path.exists(f'{base}/{x}')]
    m = run(f'{kit}/skeleton.py', base, 'module', name); module = m.stdout.strip(); eq = f'{src}/{module}.antt'; said = []
    if m.returncode or not module: return module, [not_printed(m)]
    # the functions passed as arguments that are left out, by their numbers in
    # the first print; `marks`: those of the callees, since skeleton.py has none
    # for what it prints without `partial`
    file = f'{base}/written/{module[2:]}.antt'; out_ = set()
    if os.path.exists(file): os.remove(file)
    marks = open(f'{base}/partial').read() if os.path.exists(f'{base}/partial') else ''; tries = [list(given)]
    # as in put.sh: the step limit says something about the text
    late = 'no answer, since a limit of memory or time was reached'; limited = lambda: r.returncode in (3, 124) and 'at the step limit' not in out
    # with a higher number a theorem says less; `met`: the lowest number of a
    # text that reached a limit
    weak = lambda how: 2 if 'rounds' in how else 1 if 'partial' in how else 0; met = 2
    for how in tries:
        # the text that says more may be right, so no weaker one replaces it
        if weak(how) > met: continue
        if os.path.exists(eq): os.remove(eq)
        # skeleton.py records in this file what is printed with `partial`
        open(f'{base}/partial', 'w').write(marks)
        r = run(f'{kit}/skeleton.py', base, name, *how); out = r.stdout + r.stderr; open(f'{base}/out/{module}.put', 'w').write(out)
        first = ' '.join(['-- by tool:', name, *how]) + '\n'; more = lambda *w: tries.append([*how, *w]) if [*how, *w] not in tries else None; rounds = [x for x in how if x != 'partial'] + ['rounds']
        if not os.path.exists(eq): said.append(not_printed(r)); break
        head_, more_ = open(eq).read().split('\n', 1); open(eq, 'w').write(f'{head_}\n{NOBODY}\n{more_}'); shutil.copy(eq, f'{base}/out/{module}.print')
        partial, clause = 'partial' in how or 'rounds' in how, open(eq).read()
        ends = [0, 1, 2]
        while ends:
            ways = ends.pop(0); shutil.copy(f'{base}/out/{module}.print', eq)
            try: text = written(eq, partial, ways)
            except Exception as e:
                if limited() and 'AnTT shows no clause' in str(e): met = min(met, weak(how)); said.append(f'{late}: {e}')
                else: said.append(f'not written: {e}' if isinstance(e, (No, Refused)) else f'{ITSELF}{e!r}')
                text = ''
                if 'has no value: throws' in str(e) and not any(x.startswith('-in=') for x in how) and (its := asked_about(eq, name, f'{base}/order')): more(*[f'-in={x}' for x in its])
                if isinstance(e, Bounds): more('unbounded')
                if not partial and 'has no value' in str(e) and not (helper and str(e).endswith('has no value: throws')): more('partial')
                break
            if ways == 0 and 'open' not in how and re.search(r"(?m)^\S+ \[\] (\S+) = \1\n(\S+) \((\S+) ∷ (\S+)\) (\S+) = \3 ∷ \2 \4 \5$", text): more('open'); break
            open(file, 'w').write(first + (f'\n{text}' if text else ''))
            if text:
                r = subprocess.run([f'{kit}/on', f'{MADE}/tools/hand', 'put', file, f'{base}/out/{module}.print', eq], capture_output=True, text=True)
                if r.returncode: said.append(f'not written: {(r.stdout + r.stderr).strip()[-300:]}'); os.remove(file); break
                r = run(f'{kit}/clause.py', base, module); out = r.stdout + r.stderr; open(f'{base}/out/{module}.put', 'a').write(out)
            # after this line skeleton.py prints the name of the file
            last = ([l for l in out.split('\n') if re.match(r'Eq\S*: exit \d+, holes:', l)] or out.strip().split('\n'))[-1]
            if r.returncode == 0 and re.search(r'exit 0, holes: *$', last): return module, ['accepted' + (f' ({" ".join(how)})' if how else '') + (of_rounds(eq) if partial else '') + (f', by the end {ways} of a proof' if ways else '') + ('' if text else ', with the clause as the plain function'), *said]
            os.replace(file, f'{base}/out/{module}.refused{ways or ""}'); why = next((l.strip()[:300] for l in out.split('\n') if re.search(r': [A-Z][A-Za-z]+:', l)), last[:300])
            if limited(): met = min(met, weak(how))
            said.append(f'{late if limited() else "refused by AnTT"}{" (" + " ".join(how) + ")" if how else ""}: {why}')
            at = re.search(rf'{module}\.antt:(\d+):(\d+): NoProofFound', out); line = open(eq).read().split('\n')[int(at[1]) - 1][:int(at[2])] if at else ''
            none = re.findall(r'\?clause in `\S+?_arg(\d+)-is`', last)
            # the ones that are printed, by their numbers in the first print
            left = [n for n in range(1, 999) if n not in out_]
            # a function that is passed as an argument has no clause: perhaps
            # nothing refers to its entry
            if none and text: out_ |= {left[int(n) - 1] for n in none}; tries.append([*[x for x in how if not x.startswith('-arg')], *[f'-arg{n}' for n in sorted(out_)]]); break
            # a call gets a new constructor, not a part of an argument, so this
            # goes by steps
            if not partial and (at_new := set(re.findall(r'NotStructural: in `([^`]+)`', out)) - Block.by_steps): Block.by_steps |= at_new; ends = [0, 1, 2]; continue
            # the arguments of the next call are not shown to be within their
            # bounds: no other end of the proof helps
            if not text or 'omega' in line: break
        if text and 'unbounded' not in how and re.search(r'\bfine\b', clause): more('unbounded')
        # only in the clauses: another line of the file, the one with `use`,
        # always has the word
        if not partial and any(re.search(r'\bthrows\b', x) for x in re.findall(r'(?m)^ *\S+-is :[\s\S]*?(?=\n *unfolding )', clause)) and not (helper and any('has no value: throws' in x for x in said)): more('partial')
        # the last thing left to try
        if how is tries[-1] and Block.loops and not any('rounds' in x for x in tries): tries.append(rounds)
    if os.path.exists(eq): os.remove(eq)
    open(f'{base}/partial', 'w').write(marks); return module, list(dict.fromkeys(said))

if __name__ == '__main__':
    if len(sys.argv) < 3: sys.exit(__doc__)
    if sys.argv[1] == 'show':
        if 'steps' in sys.argv: Block.by_steps.add('all')
        try: print(written(sys.argv[2], bool({'partial', 'rounds'} & set(sys.argv[3:])), next((int(x) for x in sys.argv[3:] if x.isdigit()), 0)), end=''); sys.exit()
        except (No, Refused) as e: sys.exit(f'not written: {e}')
    base, name = sys.argv[1].rstrip('/'), sys.argv[2]; began = time.time()
    try: module, said = tried(base, *[x for x in sys.argv[2:] if x != 'helper'], helper='helper' in sys.argv[3:])
    except Exception: traceback.print_exc(); sys.exit(2)
    # if nothing is accepted, a failure of the scripts comes first
    ok = said[0].startswith('accepted'); said.sort(key=lambda l: not ok and not l.startswith(ITSELF))
    # for loop/written.py
    if module: open(f'{base}/written/{module[2:]}.json', 'w').write(json.dumps(dict(name=name, said=said, seconds=round(time.time() - began, 1))))
    print('\n'.join(f'{name}: {l}' for l in said)); sys.exit(0 if ok else 2 if said[0].startswith(ITSELF) else 1)
