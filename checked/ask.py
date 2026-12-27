"""Runs expressions on the machine (machine/, compiled by tool.sh into
MADE/tools/machine), for test.py and runs.py. An expression is written as in
Program.antt; the functions below write some of the forms.

A value is a number, (constructor, fields) or 'closure'. There are three
other results: 'raise' is an exception; 'stuck' is a run that stops at
something that GHC never does, for which the machine by name reports 'raise'
too; None is a run that was given up.
"""
import hashlib, os, subprocess
H = os.path.dirname(os.path.abspath(__file__)); MADE = os.environ.get('MADE') or H + '/../made'

def marked(names):
    """the number of these names and, after a colon, a mark of them, so that
    other names of the same number are not mistaken for them
    """
    return f'{len(names)}:{hashlib.sha256(chr(10).join(sorted(names)).encode()).hexdigest()[:4]}' if names else '0'

def app(f, *args):
    for a in args: f = f'(app {f} {a})'
    return f
top = lambda n: f'(top {n})'
nat = lambda n: f'(lit {n})'
con = lambda k, *xs: app(f'(con {k})', *xs)
int_ = lambda n: con(0, f'(lit_int ({"pos" if n >= 0 else "negsuc"} {n if n >= 0 else -1 - n}))')
word8 = lambda n: con(0, nat(n))
def lst(xs):
    e = con(0)
    for x in reversed(xs): e = con(1, x, e)
    return e
def aslist(v):
    out = []
    while v[0] == 1: out.append(v[1][0]); v = v[1][1]
    return out

def value(words):
    if words[0] in ('raise', 'stuck', 'beyond'): return None if words[0] == 'beyond' else words[0]
    # the list that the next values go into, and how many
    out = []; todo = [[out, 1]]
    for w in words:
        while todo[-1][1] == 0: todo.pop()
        todo[-1][1] -= 1; k, slash, n = w.partition('/'); fields = []
        todo[-1][0].append((int(k), fields) if slash else w if w == 'closure' else int(w))
        if slash: todo.append([fields, int(n)])
    return out[0]

def run(program, exprs, shared, limit):
    """For each expression, its value and the number of steps. PROGRAM is a
    Program.antt; LIMIT is a number of steps.
    """
    r = subprocess.run([H + '/on', MADE + '/tools/machine'] + ['--shared'] * shared + ['--limit', str(limit), program], input=''.join(e + '\n' for e in exprs), capture_output=True, text=True)
    lines = [l.split() for l in r.stdout.splitlines()]
    if r.returncode or len(lines) != len(exprs): raise SystemExit(f'the machine ended with {r.returncode} after {len(lines)} of {len(exprs)} runs: {r.stderr[:500]}')
    return [(value(words), int(steps)) for steps, seconds, *words in lines]
