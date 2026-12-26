#!/usr/bin/env python3
"""Compares the plain functions of two hand files, for example one by
checked/writes.py and a handwritten one. The result is `equal` if they agree
letter by letter except for spaces. It is `names` if they are equal up to the
names of what is bound, with each `let` replaced by its value, and with `[ x
]` for `x ∷ []`. Otherwise it is `other`, with the lines that differ.

usage: alike.py FILE FILE OWN

OWN is the file Own.antt of the tree. It has the constructors without a
field, which look like names in a pattern.

The lines of `NAME_size`, `NAME_ok` and the proofs are not compared, since
AnTT checks those. A definition that only one of the files has, such as a
help function, shows in the lines that call it.
"""
import os, re, sys
here = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, f'{here}/../checked')
from writes import No, Refused, app, args, called, computed, each, head, put, show, var
from antt import Parser, bare, lex

def functions(path):
    """the clauses of the plain functions of a hand file: (section, name,
    patterns, right side, other names for the free names of the section)
    """
    # the free names of a section, by their position: another file may name them
    # differently
    out, section = [], ''; rows = {}; free = {}
    for t in lex(open(path).read()): rows.setdefault(t[2], []).append(t)
    items = []
    for k in sorted(rows):
        r = rows[k]
        if r[0][0] == 'mod':
            section = r[1][0]; items.append((section, None)); words = [t[0] for t in r]; given = [w for i, x in enumerate(words) if x == '(' for w in words[i + 1:words.index(':', i)]] if ':' in words else []
            free[section] = {w: f'free{i}' for i, w in enumerate(given)}; continue
        col = r[0][3]; section = '' if col == 1 else section
        if col == (3 if section else 1) or not items or items[-1][1] is None: items.append((section, list(r)))
        else: items[-1][1].extend(r)
    for section, toks in items:
        if not toks: continue
        words = [t[0] for t in toks]
        if words[0] in ('from', 'use', 'unfolding', 'mutual', 'pub', 'abbrev', 'unfoldable') or '=' not in words or ':' in words[:words.index('=')]: continue
        if re.search(r'(_size|_ok|_type|_F|-\w+)$', words[0]): continue
        p = Parser(toks, path)
        try: left = bare(p.expr(5)); p.take('='); right = bare(p.expr())
        except Refused as e: out.append((section, words[0], None, str(e), {})); continue
        out.append((section, head(left), args(left), right, free.get(section, {})))
    return out

def put_in(e):
    """the term with each `let` replaced by its value where the name is used,
    and each list by its elements
    """
    if e[0] == 'let': return put(put_in(e[3]), {e[1][1]: put_in(e[2])})
    if e[0] == 'list':
        out = var('[]')
        for x in reversed(e[1]): out = app('◌∷◌', put_in(x), out)
        return out
    return each(e, put_in)

def plain_form(ps, e, free):
    """the text with the names that it binds, or that the patterns bind,
    numbered in the order in which they occur
    """
    ps, e = [put_in(p) for p in ps], called(computed(put(put_in(e), {})), free)
    count = iter(range(9999)); k = {}
    def pattern(p):
        if p[0] == 'var' and p[1] == '_': return var(f'v{next(count)}')
        if p[0] == 'app': return ('app', p[1], [pattern(x) for x in p[2]])
        if p[0] == 'var' and p[1] not in ('[]', 'zero', 'none', 'true', 'false') and p[1] not in BARE: k[p[1]] = f'v{next(count)}'
        return called(p, k)
    ps = [pattern(p) for p in ps]
    def bound(x):
        if x[0] == 'lam': [k.setdefault(p[1], f'v{next(count)}') for p in x[1] if p[0] == 'var']; bound(x[2]); return
        if x[0] == 'elim': bound(x[1]); [(p[0] == 'app' and [k.setdefault(q[1], f'v{next(count)}') for q in p[2] if q[0] == 'var'], bound(b)) for p, b in x[2]]; return
        if x[0] in ('app', 'tuple', 'proj'): [bound(y) for y in ([x[1], *x[2]] if x[0] == 'app' else x[1] if x[0] == 'tuple' else [x[1]])]
    bound(e); return ' '.join(show(p, 100) for p in ps) + ' = ' + show(called(e, k))

BARE = set()  # the constructors without a field, which look like names
def compare(a, b, own):
    # a program without data types has no such file
    text = open(own).read() if os.path.exists(own) else ''; BARE.clear()
    BARE.update(x for d in re.finditer(r'(?m)^ *pub data [^\n]*where((?:\n +(?!pub )[^\n]*)*)', text) for x in re.findall(r'(?m)^ +(\S+) : (?!.*→)', d[1]))
    one, two = functions(a), functions(b); both = {x[1] for x in one} & {x[1] for x in two}; one, two = [[x for x in f if x[1] in both] for f in (one, two)]
    if not both: return 'other', ['no function that both have']
    text = lambda f: [f'{s}|{n} ' + (' '.join(show(p, 100) for p in ps) + ' = ' + show(put(e, {})) if ps is not None else e) for s, n, ps, e, _ in f]
    form = lambda f: [f'{s}|{n} ' + plain_form(ps, e, k) if ps is not None else f'{s}|{n} {e}' for s, n, ps, e, k in f]
    try:
        clean = lambda f: [re.sub(r'#\d+', '', x) for x in text(f)]
        if clean(one) == clean(two): return 'equal', []
    except No: pass
    try: x, y = form(one), form(two)
    except No as e: return 'other', [str(e)]
    return ('names', []) if sorted(x) == sorted(y) else ('other', [f'- {l}' for l in x if l not in y] + [f'+ {l}' for l in y if l not in x])

if __name__ == '__main__':
    if len(sys.argv) != 4: sys.exit(__doc__)
    said, more = compare(*sys.argv[1:]); print(said); [print('  ' + l) for l in more]; sys.exit(said == 'other')
