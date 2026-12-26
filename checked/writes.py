#!/usr/bin/env python3
"""Writes the hand file of a function: the plain function, its size and the
proof that it solves the clause, all derived from the clause that AnTT
computed.

usage: checked/writes.py DIR NAME [partial | rounds] [chars] [unbounded]
[open]
       checked/writes.py show EQFILE [partial | rounds] [0 | 1 | 2]

NAME is as for skeleton.py. The first form prints each try, and leaves the
text that AnTT accepted in DIR/written/, which put.sh uses like a handwritten
one, and its Eq file in DIR/antt/src. With exit status 1 there is none, and
each line says `not written`, `refused by AnTT` or `no answer`, and why.
`show` prints the text for a printed file with its clauses, without a run of
AnTT.

This is for structural recursion. The clause of a function is what its Core
does on unknown arguments, where `G` stands for the function itself. Each
case of the clause is a line of the plain function: an argument that the
clause takes apart is a pattern, `G ..` is a call of the plain function, and
`on (gives a) λ x. b` is computed. The result says what the Core does and
not what the function should do. Nothing here is trusted: AnTT refuses a
wrong text.

If the clause ends without a value somewhere, the function is printed with
`partial`: its plain function then gives an outcome, and its theorem says
nothing where this is `throws`. If no argument gets smaller by a constructor,
`rounds` is tried last: the plain function is what a number of rounds give,
one more than the size of the arguments; where these are too few it is
`throws`. The first line is `-- by tool: NAME ..`.
"""
import json, os, re, shutil, subprocess, sys, time
kit = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, f'{kit}/../loop'); had = os.environ.get('PLAIN')
from antt import File, OPS, Refused, lex
from place import MADE
# place.py sets it for the scripts of loop/; here clause.py has to insert what
# it finds itself
if had is None: os.environ.pop('PLAIN', None)

class No(Exception):
    """there is no text for this clause; the message says why"""

# ---- terms, in the form of loop/antt.py but without places. Each name that a
# term binds is unique, NAME#NUMBER, so that nothing is captured

# `flat`: writes `on (on a f) g` as `on a λ x. on (f x) g`; not where outcomes
# remain, since AnTT then has to get the clause again by computation alone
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
    if k in ('tuple', 'list'): return (k, [f(x) for x in e[1]])
    if k == 'proj': return ('proj', f(e[1]), str(e[2]))
    if k == 'lam': return ('lam', e[1], f(e[2]))
    if k == 'elim' and e[1]: return ('elim', f(e[1]), [(p, f(b)) for p, b in e[2]])
    raise No(f'no form for a term of the kind {k}')
def parts(e):
    k = e[0]
    return [] if k in ('var', 'num') else [e[1], *e[2]] if k == 'app' else e[1] if k in ('tuple', 'list') else [e[1]] if k == 'proj' else [e[2]] if k == 'lam' else [e[1], *[b for _, b in e[2]]]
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
    if f == 'cond' and len(xs) == 3 and xs[0] in (TRUE, FALSE): return xs[1] if xs[0] == TRUE else xs[2]
    if f in ('eqb', 'ltb', 'leb') and len(xs) == 2: return test(f, *xs) or e
    if f == '◌-◌' and len(xs) == 2 and (n := number(xs[1])) is not None:
        a = xs[0]
        while n and is_(a, 'suc', 1): a, n = a[2][0], n - 1
        return a if n == 0 else app(f, a, ('num', n))
    return e

# ---- what the tests before a place say about a test there, by differences of
# two terms

def offset(e):
    """a term as another term plus a number: `x + 2`, `suc x`, `pos 3`"""
    f, xs = head(e), args(e); n = number(e)
    if n is not None: return '', n
    if f == 'pos' and len(xs) == 1: return offset(xs[0]) if number(xs[0]) is not None else (show(e), 0)
    if f == 'suc' and len(xs) == 1: x, k = offset(xs[0]); return x, k + 1
    if f in ('◌+◌', '◌+ℤ◌', '◌-ℤ◌') and len(xs) == 2:
        (x, k), (y, m) = offset(xs[0]), offset(xs[1])
        if y == '': return x, k - m if f == '◌-ℤ◌' else k + m
        if x == '' and f != '◌-ℤ◌': return y, k + m
    return show(e), 0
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
    # a natural number is not below 0
    (x, k), (y, m) = map(offset, xs); more = [('', z, 0) for z in (x, y) if g == f and z]
    at_most = lambda n: (x, y, m - k + n); at_least = lambda n: (y, x, k - m - n)  # x + k <= y + m + n; x + k >= y + m + n
    return more + ({'eqb': [at_most(0), at_least(0)], 'ltb': [at_most(-1)], 'leb': [at_most(0)]} if yes else {'eqb': [(x, y, m - k, 'not')], 'ltb': [at_least(0)], 'leb': [at_least(1)]})[g]
def follows(facts, t):
    """the result of the test t by these facts: True, False, or None if they do
    not decide it
    """
    new_, (x, k), (y, m) = [f for f in facts_of(t, True) if f[0] == '' and f[2] == 0], *map(offset, args(t)); d = {}
    facts = facts + new_; nodes = {'', x, y} | {z for f in facts for z in f[:2]}
    def close():
        for z in nodes: d[z, z] = min(0, d.get((z, z), 0))
        for c in nodes:
            for a in nodes:
                for b in nodes:
                    if (a, c) in d and (c, b) in d and d[a, c] + d[c, b] < d.get((a, b), 10 ** 9): d[a, b] = d[a, c] + d[c, b]
    for f in facts:
        if len(f) == 3 and f[2] < d.get(f[:2], 10 ** 9): d[f[:2]] = f[2]
    close()
    # x is not y + n: where the difference is at most n, it is less
    for _ in facts:
        for a, b, n, *_ in [f for f in facts if len(f) == 4]:
            if d.get((a, b)) == n: d[a, b] = n - 1; close()
            if d.get((b, a)) == -n: d[b, a] = -n - 1; close()
    below = lambda n: d.get((x, y), 10 ** 9) <= m - k + n; above = lambda n: d.get((y, x), 10 ** 9) <= k - m - n; g = head(t).removesuffix('_ℤ')
    if g == 'eqb': return True if below(0) and above(0) else False if below(-1) or above(1) or any(len(f) == 4 and f[:3] in ((x, y, m - k), (y, x, k - m)) for f in facts) else None
    return (True if below(-1) else False if above(0) else None) if g == 'ltb' else True if below(0) else False if above(1) else None
def told(e, facts=()):
    """an outcome without the branches that the tests before them exclude"""
    f, xs = head(e), args(e); facts = list(facts)
    if f == 'cond' and len(xs) == 3:
        known = follows(facts, xs[0]) if (head(xs[0]) or '').removesuffix('_ℤ') in ('eqb', 'ltb', 'leb') and len(args(xs[0])) == 2 else None
        return told(xs[2 - known], facts) if known is not None else app('cond', xs[0], told(xs[1], facts + facts_of(xs[0], True)), told(xs[2], facts + facts_of(xs[0], False)))
    return each(e, lambda x: told(x, facts)) if f == 'on' or e[0] in ('lam', 'elim') else e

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

class Print(File):
    """a printed file, and what the files beside it say about the names in it"""
    def __init__(self, path):
        self.path, self.text, self.defs, self.lines, self.sem, self._sem = path, re.sub(r'\brecord\s*\{\s*\}', 'tt', open(path).read()), {}, {}, {}, True
        self.toks = lex(self.text); rows = {}
        for t in self.toks: rows.setdefault(t[2], []).append(t)
        self.block([rows[k] for k in sorted(rows)], [], (), self.defs, True)
        folder = os.path.dirname(os.path.abspath(path)); own = open(f'{folder}/Own.antt').read() if os.path.exists(f'{folder}/Own.antt') else ''
        self.near = [open(f'{folder}/{f}').read() for f in sorted(os.listdir(folder)) if f.startswith('Eq') and f != os.path.basename(path)] + [self.text]
        # the plain functions of the tree
        self.plain = {m[1] for t in self.near for m in re.finditer(r'(?m)^ *abbrev pub (\S+)_F :', t)}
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
    def __init__(self, file, w, partial, rounds=False):
        global flat
        self.file, self.w, self.partial, self.rounds = file, w, partial, rounds; flat = not partial; d = file.defs.get(w + '-is')
        if not d or not d.ty: raise No(f'{w}: its clause has no form for loop/antt.py')
        t, self.types = d.ty, []
        while t[0] == 'pi': self.types.append((t[1], t[2])); t = t[3]
        if head(t) != '◌≡◌' or head(t[2][1]) in ('?clause', 'unfinished'): raise No(f'{w}: AnTT shows no clause')
        # the first argument is G
        self.types = self.types[1:]; self.clause = computed(put(t[2][1], {}))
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
        if self.rounds: return self.text_of_rounds()
        w, G = self.w, self.partial; values = [(self.outcome if G else self.value)(e) for _, e in self.lines]
        bad = {n for v in values for n in ends(self.silent(v))}
        if bad and not G or 'unfinished' in bad: self.none(sorted(bad)[-1])
        values = [self.silent(v) for v in values]; size, open_ = self.size(); o, used = [], set().union(*[{head(x) for x in every(v)} for v in values])
        for (ps, _), v in zip(self.lines, values): k = self.short(ps, [v]); o.append(' '.join([w] + [show(called(p, k), 100) for p in ps]) + ' = ' + show(called(v, k)))
        # this one is printed with `open`
        if self.appends(values) and re.search(rf'(?m)^ *abbrev pub {re.escape(w)} :', self.file.text): x, y = self.types[0][0], self.types[1][0]; o = [f'{w} {x} {y} = {x} ++ {y}']
        o += [''] + ([f'{w}_size {nested([x for x, _ in self.types], "_")} = {size}', ''] if any(self.calls) else [])
        fine = re.search(rf'(?m)^ *{re.escape(w)}-solves\s*:(?:[^\n]*\n)(?: +[^\n]*\n)*', self.file.text); fine = fine and re.search(r'\bfine\b', fine[0])
        open_ = (sorted((used & self.file.plain) - {w}) if ways else []) + open_ + (['fine', 'fits', 'fits_with'] if fine else []) + (['fits_int', 'wrap_int'] if 'wrap_int' in used else []) + (['level', 'level_at', 'fits_all'] if fine and self.file.nodes else [])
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
            o.append(('\n    ' if lets else ' ').join([f'{w}-solves G {nested([at(p) for p in ps], "_")} calls good ='] + lets + [' '.join([f'{w}-is G'] + [at(p, 100) for p in ps]) + (f' ∙ {end}' if end else '')]))
        return [l for x in o for l in x.split('\n')]
    def large(self, t, x):
        """how large an argument is, as terms, one for each part of a tuple: for
        `size`, and for the number of rounds that it may take
        """
        f = head(t[1] if t[0] == 'paren' else t)
        if t[0] == 'times': return [y for i, u in enumerate(t[1]) for y in self.large(u, f'{x}.{i}')]
        return [f'length {x}'] if f == 'List' else [x] if f == 'ℕ' else [f'magnitude {x}'] if f == 'ℤ' else [f'{self.file.nodes[f][0]} {self.file.nodes[f][1]}{x}'] if f in self.file.nodes else []
    def text_of_rounds(self):
        w, xs = self.w, [x for x, _ in self.types]; o = [' '.join([w + '_upto', 'zero', *xs]) + ' = throws']; proofs = []
        for ps, e in self.lines:
            v = self.silent(self.outcome(e)); k = self.short(ps, [v]); at = ' '.join(show(called(p, k), 100) for p in ps); o.append(f'{w}_upto (suc n) {at} = {show(called(v, k))}')
            if 'unfinished' in ends(v): self.none('unfinished')
            proofs.append(f'{w}-more n {nested([show(called(p, k)) for p in ps], "u")} good = {w}-is ({w}_upto n) {at}' + (' ∙ grind' if any(number(p) == 0 or is_(p, 'suc', 1) for p in ps) else ''))
        many = ' + '.join(y for x, t in self.types for y in self.large(t, x))
        return o + ['', f'{w}_rounds {nested(xs, "_")} = ' + (f'suc ({many})' if many else '1'), ''] + proofs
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

def written(path, partial=False, ways=0):
    """the text for a printed file with its clauses: the sections of a hand
    file without its first line; empty if the print has no hole for a plain
    function
    """
    f = Print(path); o = []
    for w, rounds, free in f.holes():
        lines = Block(f, w, partial, rounds).text(ways)
        o += [f'mod {w}' + ''.join(f' ({x} : _)' for x in free) + ' where'] + ['  ' + l if l else l for l in lines] + [''] if free is not None else lines + ['']
    return '\n'.join(o)

NOBODY = '-- The plain function is by writes.py, from the Core: a fault of the program is in it too, so the theorem says what the Core does. No spec says what it should do.'
def tried(base, name, *given):
    """tries each variant with a fresh print: first as requested, then without
    the bounds of the arguments, then with outcomes instead of values; and
    each text with three ends for its proofs. Returns the module and the
    messages
    """
    src = f'{base}/antt/src'; run = lambda *a: subprocess.run([sys.executable, *a], capture_output=True, text=True)
    # a tree of make.sh is then no longer the one that it made
    os.makedirs(f'{base}/written', exist_ok=True); [os.remove(f'{base}/{x}') for x in ('finished', 'from.hands') if os.path.exists(f'{base}/{x}')]
    m = run(f'{kit}/skeleton.py', base, 'module', name); module = m.stdout.strip(); eq = f'{src}/{module}.antt'; said = []
    if m.returncode or not module: return module, [f'not written: {(m.stdout + m.stderr).strip()[-300:]}']
    # the numbers, in the first print, of the functions passed on that are left
    # out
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
        if not os.path.exists(eq): said.append(f'not written: {out.strip()[-300:]}'); break
        head_, more_ = open(eq).read().split('\n', 1); open(eq, 'w').write(f'{head_}\n{NOBODY}\n{more_}'); shutil.copy(eq, f'{base}/out/{module}.print')
        partial, clause = 'partial' in how or 'rounds' in how, open(eq).read()
        for ways in (0, 1, 2):
            shutil.copy(f'{base}/out/{module}.print', eq)
            try: text = written(eq, partial, ways)
            except Exception as e:
                if limited() and 'AnTT shows no clause' in str(e): met = min(met, weak(how)); said.append(f'{late}: {e}')
                else: said.append('not written: ' + (str(e) if isinstance(e, (No, Refused)) else f'writes.py itself fails: {e!r}'))
                text = ''
                if not partial and 'has no value' in str(e): more('partial')
                break
            if ways == 0 and 'open' not in how and re.search(r"(?m)^\S+ \[\] (\S+) = \1\n(\S+) \((\S+) ∷ (\S+)\) (\S+) = \3 ∷ \2 \4 \5$", text): more('open'); break
            open(file, 'w').write(first + (f'\n{text}' if text else ''))
            if text:
                r = subprocess.run([f'{kit}/on', f'{MADE}/tools/hand', 'put', file, f'{base}/out/{module}.print', eq], capture_output=True, text=True)
                if r.returncode: said.append(f'not written: {(r.stdout + r.stderr).strip()[-300:]}'); os.remove(file); break
                r = run(f'{kit}/clause.py', base, module); out = r.stdout + r.stderr; open(f'{base}/out/{module}.put', 'a').write(out)
            last = out.strip().split('\n')[-1]
            if r.returncode == 0 and re.search(r'exit 0, holes: *$', last): return module, ['accepted' + (f' ({" ".join(how)})' if how else '') + (f', by the end {ways} of a proof' if ways else '') + ('' if text else ', with the clause as the plain function'), *said]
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
            # the arguments of the next call are not shown to be within their
            # bounds: no other end of the proof helps
            if not text or 'omega' in line: break
        if text and 'unbounded' not in how and re.search(r'\bfine\b', clause): more('unbounded')
        if not partial and re.search(r'\bthrows\b', clause): more('partial')
        # the last thing left to try
        if how is tries[-1] and Block.loops and not any('rounds' in x for x in tries): tries.append(rounds)
    if os.path.exists(eq): os.remove(eq)
    open(f'{base}/partial', 'w').write(marks); return module, list(dict.fromkeys(said))

if __name__ == '__main__':
    if len(sys.argv) < 3: sys.exit(__doc__)
    if sys.argv[1] == 'show':
        try: print(written(sys.argv[2], bool({'partial', 'rounds'} & set(sys.argv[3:])), next((int(x) for x in sys.argv[3:] if x.isdigit()), 0)), end=''); sys.exit()
        except (No, Refused) as e: sys.exit(f'not written: {e}')
    base, name = sys.argv[1].rstrip('/'), sys.argv[2]; began = time.time(); module, said = tried(base, *sys.argv[2:])
    # for loop/written.py
    if module: open(f'{base}/written/{module[2:]}.json', 'w').write(json.dumps(dict(name=name, said=said, seconds=round(time.time() - began, 1))))
    print('\n'.join(f'{name}: {l}' for l in said)); sys.exit(not said[0].startswith('accepted'))
