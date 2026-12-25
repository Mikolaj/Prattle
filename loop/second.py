#!/usr/bin/env python3
"""The second pass without handwritten parts: writes EqX2.antt for a function X2
that antt2hs.py printed from the plain function X of the first pass.

usage: second.py DIR NAME MODULE.x [turns]

NAME is as in Program.antt without its mark. MODULE.x is the plain function
that it was printed from. F' is a call of that function. `size` and `ok` are
those of MODULE if it has them; otherwise `size` is the length of the list,
or the number, that the clause takes apart. `solves` is made from the clause:
a line for each case, a `let` for each recursive call, and `grind`. The
script prints how the check ends. Nothing here is trusted.
"""
import os, re, subprocess, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from antt import File, OPS, Refused

from place import CHECKED

def show(e, p=0):
    """a tree in the syntax of AnTT"""
    k = e[0]; par = lambda s, yes: f'({s})' if yes else s
    if k == 'var': return e[1]
    if k == 'num': return str(e[1])
    if k == 'app':
        n = e[1][1] if e[1][0] == 'var' else ''; o = n[1:-1] if n[:1] == '◌' else None
        if o in OPS and len(e[2]) == 2: q, side = OPS[o]; return par(f'{show(e[2][0], q + (side != "l"))} {o} {show(e[2][1], q + (side != "r"))}', p > q)
        return par(' '.join([show(e[1], 100)] + [show(x, 100) for x in e[2]]), p >= 100)
    if k == 'tuple': return '(' + ', '.join(show(x) for x in e[1]) + ')'
    if k == 'list': return '[ ' + ', '.join(show(x) for x in e[1]) + ' ]'
    if k == 'proj': return f'{show(e[1], 100)}.{e[2]}'
    if k == 'lam': return par('λ ' + ' '.join(show(x, 100) for x in e[1]) + '. ' + show(e[2]), p > 0)
    if k == 'elim': return par(f'elim {show(e[1], 100)} [ ' + ' | '.join(f'{show(q)} ↦ {show(b)}' for q, b in e[2]) + ' ]', p >= 100)
    raise Refused(f'a term of the form {k}')

def put(e, x, y):
    if e[0] == 'var': return y if e[1] == x else e
    go = lambda z: put(z, x, y) if isinstance(z, tuple) and z and isinstance(z[0], str) else tuple(go(w) for w in z) if isinstance(z, tuple) else [go(w) for w in z] if isinstance(z, list) else z
    return tuple(go(z) for z in e)

def plain(e):
    """the term with `on (gives E) λ x. B` computed"""
    if not isinstance(e, tuple): return [plain(x) for x in e] if isinstance(e, list) else e
    e = tuple(plain(x) for x in e) if e[0] not in ('var', 'num') else e
    if e[0] == 'app' and e[1][:2] == ('var', 'on') and e[2][0][0] == 'app' and e[2][0][1][:2] == ('var', 'gives') and e[2][1][0] == 'lam':
        f = e[2][1]; b = put(f[2], f[1][0][1], e[2][0][2][0]); return plain(b if len(f[1]) == 1 else ('lam', f[1][1:], b))
    return e

def leaves(e):
    "the values that an outcome may give, as far as its text shows them"
    if e[0] != 'app' or e[1][0] != 'var': return []
    n, xs = e[1][1], e[2]
    if n == 'gives': return [xs[0]]
    if n == 'cond' and len(xs) == 3: return leaves(xs[1]) + leaves(xs[2])
    if n == 'on' and xs[1][0] == 'lam' and len(xs[1][1]) == 1: return [v for x in leaves(xs[0]) for v in leaves(put(xs[1][2], xs[1][1][0][1], x))]
    return []

def calls(e, bound=()):
    """the calls of G: those whose arguments are known here, and those in
    lambdas, whose arguments are not
    """
    if not isinstance(e, (tuple, list)) or not e: return []
    if e[0] == 'app' and e[1][:2] == ('var', 'G'): return [e[2]] + [c for x in e[2] for c in calls(x, bound)]
    if e[0] == 'var': return []
    if e[0] == 'app' and e[1][:2] == ('var', 'on') and e[2][1][0] == 'lam' and (vs := leaves(e[2][0])):
        f = e[2][1]; return calls(e[2][0]) + [c for v in vs for c in calls(put(f[2], f[1][0][1], v))]
    return [c for x in e for c in calls(x, bound)]

def names(e):
    if not isinstance(e, (tuple, list)) or not e: return set()
    if e[0] == 'var': return {e[1]}
    return set().union(*[names(x) for x in e])

def bound(e):
    if not isinstance(e, (tuple, list)) or not e: return set()
    own = names(e[1]) if e[0] == 'lam' else set().union(*[names(p) for p, _ in e[2]]) if e[0] == 'elim' else set()
    return own | set().union(*[bound(x) for x in e])

def cases(e, xs, known):
    """the lines of `solves`: patterns for the arguments, and the clause for
    these
    """
    if e[0] == 'elim' and e[1][0] == 'var' and e[1][1] in [x[1] for x in xs if x[0] == 'var']:
        out = []
        for p, b in e[2]:
            out += cases(put(b, e[1][1], p), [put(x, e[1][1], p) for x in xs], known)
        return out
    return [(xs, e)]

def tup(xs, end='_'):
    for x in reversed(xs): end = f'({x}, {end})'
    return end

def solves(s, path, w, base, f=None, word='', listed=False):
    """the text of a printed file, with `solves` made from its clause. `word`:
    the plain function of another file that w calls; `listed`: the calls
    become facts for `grind` and are not rewritten
    """
    if '∙ ?solves' not in s: return s
    f = f or File(os.path.abspath(path)); xs = f.defs[w].clauses[0][0]; t = f.defs[w + '-is'].ty
    while t[0] == 'pi': t = t[3]
    clause = plain(t[2][1]); known = set(f.defs)
    lines = []
    for ps, e in cases(clause, xs, known):
        left = f'{w}-solves G {tup([show(p) for p in ps])} calls good ='; lets, used = [], []
        for c in calls(e):
            if any(names(x) & (bound(e) - names(ps)) for x in c): continue
            a = [show(x, 100) for x in c]; l = f'let call{len(used) + 1} : G {" ".join(a)} ≡ gives ({w} {" ".join(a)}) = calls {tup([show(x) for x in c], "tt")} omega grind in'
            if l.split(' : ')[1] not in [q.split(' : ')[1] for q in lets]: lets.append(l); used.append(f'call{len(used) + 1}')
        rw = f'grind ({", ".join(used)})' if listed and used else f'rw ({", ".join(used)}) grind' if len(used) > 1 else f'rw {used[0]} grind' if used else 'grind'
        lines.append('\n    '.join([left] + lets + [f'{w}-is G {" ".join(show(p, 100) for p in ps)} ∙ {rw}']))
    s = re.sub(rf'(?m)^{re.escape(w)}-solves G .*\n?.*∙ \?solves$', lambda m: '\n'.join(lines), s)
    callees = [n for n in sorted(names(clause)) if re.search(rf'(?m)^from Deep.Eq\w+ use[^\n]*(?:\n    [^\n]*)*?\b{re.escape(n)}\b', s) and n not in (word, w)]
    s = re.sub(rf'(?m)^unfolding {re.escape(w)} on$', f'unfolding {" ".join([w] + [word] * (word != "") + callees)} on' + (' fine fits fits_with' if 'fits_with' in s else ''), s)
    return s

def main(base, name, origin, *how):
    word = origin.split('.')[1]; module = 'Eq' + ''.join(p[:1].upper() + p[1:] for p in name.replace("'", '_').split('_')); path = f'{base}/antt/src/{module}.antt'
    if os.path.exists(path): os.remove(path)
    r = subprocess.run([sys.executable, f'{CHECKED}/skeleton.py', base, name, *how], capture_output=True, text=True)
    if not os.path.exists(path): return f'refused: the skeleton: {(r.stdout + r.stderr).strip()[-300:]}'
    s = open(path).read(); f = File(os.path.abspath(path)); w = re.search(r'(?m)^pub (\S+)-right :', s)[1]
    first = File.of(f'{base}/antt/src/{origin.split(".")[0]}.antt'); has = lambda n: n in first.defs
    d = f.defs[w]; xs = d.clauses[0][0]; use = [word]
    t = f.defs[w + '-is'].ty
    while t[0] == 'pi': t = t[3]
    clause = plain(t[2][1])
    s = s.replace(f'?{w}\n', f'{word} {" ".join(show(x) for x in xs)}\n', 1)
    s = re.sub(rf'(?m)^pub {re.escape(w)} :', f'unfoldable pub {w} :', s)
    if '?size' in s:
        if has(word + '_size'): use.append(word + '_size'); s = s.replace('?size', f'{word}_size {tup([show(x) for x in xs], "tt")}')
        elif clause[0] == 'elim' and clause[1][0] == 'var': s = s.replace('?size', f'length {clause[1][1]}')
    if has(word + '_ok'):
        s = re.sub(rf'(?m)^({re.escape(w)}_ok .*) = true$', lambda m: f'{m[1]} = {word}_ok {tup([show(x) for x in xs], "tt")}', s); use.append(word + '_ok')
    made = lambda listed: re.sub(r'(?m)^from ', f'from Deep.{origin.split(".")[0]} use {", ".join(use)}\nfrom ', solves(s, path, w, base, f, word, listed), count=1)
    said = check(base, module, path, made(False))
    return said if said == 'accepted' or made(True) == made(False) else check(base, module, path, made(True))

def check(base, module, path, s):
    open(path, 'w').write(s)
    r = subprocess.run([f'{CHECKED}/check.sh', base, module], capture_output=True, text=True)
    if r.returncode == 0 and re.search(r'\b0 with holes', r.stdout): return 'accepted'
    return 'refused: ' + next((l.strip()[:300] for l in r.stdout.split('\n') if 'rror' in l or 'refused' in l), 'holes are left')

if __name__ == '__main__':
    if len(sys.argv) < 4: sys.exit(__doc__)
    said = main(sys.argv[1].rstrip('/'), *sys.argv[2:]); print(f'{sys.argv[2]}: {said}'); sys.exit(said != 'accepted')
