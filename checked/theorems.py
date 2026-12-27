"""usage: checked/theorems.py proof|ok ROW FILE

Two steps of the matrix of tests, over the trees of proofs.list for this
module. `proof`: prove.sh checks each tree; for a module of properties
the cells are those that are not marked as not proved. `ok`: whether the
condition of each theorem about a function holds at the calls that `run`
made.

A theorem says that the Core returns the value of the plain function X
where `X_ok` holds, and where X returns a value, if X is written with an
outcome. AnTT accepts a condition that is too narrow as well as the right
one, and `run` does not test it. So each call at which GHC has a value has
to be inside the condition. A call that is outside for a good reason is in
tests/outside.tsv: the name, the exact number of such calls with a mark of
them, and the reason; the theorem then passes under this condition.

If the definition of X_ok is `true` and X returns a value, there is nothing
to check, and neither if a handwritten theorem has no condition. Otherwise
AnTT evaluates both at the calls in the files that run.py lists in
MADE/matrix/ROW/run/pools; compare.sh does the same for handwritten
calls. Two kinds of calls are left out: those with something undefined, and
those with an argument that is a function drawn by `run`, for which AnTT has
no source. The verdict says how many of the second kind there are.
"""
import fcntl, json, os, re, shutil, subprocess, sys
from ask import *
step, row, file = sys.argv[1:]; kit = os.path.dirname(H); W = f'{MADE}/matrix/{row}/ok'; out = []; os.environ.setdefault('GHC_TREE', f'{kit}/../ghc')
def sh(*a, t=600, **k): return subprocess.run([f'{H}/on', '-t', str(t), *a], capture_output=True, text=True, errors='replace', **k)
def home(m, name):
    """The file of a name of proofs.list, which can be from another module than
    that of its line, and the last part of the name.
    """
    f = os.path.normpath(f'{H}/programs/{m}.hs'); a, _, b = name.partition(':'); return (os.path.join(os.path.dirname(f), f'{a}.hs'), b) if b and a[:1].isupper() else (f, name)
lines = [l.split('#')[0].split() for l in open(f'{H}/proofs.list') if l.strip() and l[0] != '#']; mine = os.path.normpath(os.path.join(kit, file))
asked = {home(m, n)[1]: (tree, n) for tree, m, *ns in lines for n in ns if home(m, n)[0] == mine}

def stated(tree, name):
    """What the last claim of a handwritten statement says about this name, if
    the tree has exactly one statement and that claim is about this name.
    """
    said = [l.split(' ', 2)[2] for l in open(f'{H}/statements.record') if l.startswith(f'{tree} ')]; ends = [s[at[-1].end():] for s in said if (at := list(re.finditer(r'Name_right ', s)))]
    return ends[0][len(k[0]):] if len(ends) == 1 and (k := re.match(rf'\w+`{re.escape(name)} ', ends[0])) else None

if step == 'proof':
    asked |= {n: (tree, n) for tree, m, *ns in lines if m.startswith('../properties/') and home(m, '')[0] == mine for n in subprocess.run([f'{H}/properties/wanted.sh', os.path.basename(m)], capture_output=True, text=True, check=True).stdout.split()}
    for tree in dict.fromkeys(t for t, _ in asked.values()):
        # two rows can have theorems in one tree, such as Loan and LoanProgram,
        # and prove.sh writes into the tree
        os.makedirs(f'{MADE}/tmp', exist_ok=True)
        with open(f'{MADE}/tmp/proof.{tree}.lock', 'w') as lock: fcntl.flock(lock, fcntl.LOCK_EX); r = subprocess.run([f'{H}/prove.sh', tree], capture_output=True, text=True, errors='replace')
        print(r.stdout + r.stderr, file=sys.stderr); ls = r.stdout.splitlines()
        last = next((l for l in ls if re.match(rf'{tree}: exit ', l)), ''); good = r.returncode == 0 and last.startswith(f'{tree}: exit 0;'); under = re.search(r'CONDITIONAL: .*', last)
        why = next((l for l in ls if re.search(r'STOP|differs from (?:what|that) |NOT |refuse|error|exit [1-9]|did not finish', l)), (ls or ['no output'])[0])
        for n, (t, long) in asked.items():
            if t == tree:
                where = next((l.split(':', 1)[1] if ':' not in long else l.split(long, 1)[1][1:] for l in ls if l.startswith(f'  {long}: ')), '').strip() or (stated(tree, n) and 'by hand')
                if good and not where: out.append((n, 'failed', f'no theorem about it: prove.sh does not report one, and the statement of {tree} in statements.record is not about this name'))
                else: out.append((n, 'passed', f'1 theorem, {where}' + (f'; {under[0]}' if under else '')) if good else (n, 'none' if 'did not finish' in why else 'failed', why.strip()))
    asked = {}
else: shutil.rmtree(W, ignore_errors=True); os.makedirs(W)
outside = {l[0]: l[1:] for l in (l.rstrip('\n').split('\t') for l in open(f'{kit}/tests/outside.tsv') if l.strip() and l[0] != '#')}
# an older pool that `run` did not use is not read
left = f'{MADE}/matrix/{row}/run/pools'; pools = [f'{MADE}/matrix/{row}/{p}' for p in open(left).read().split()] if os.path.exists(left) else []

def condition(eq, x):
    """The definition of the condition, and whether the plain function always
    returns a value.
    """
    # for each of the clauses
    s = open(eq).read(); rhs = lambda n: [r.strip() for r in re.findall(rf'(?m)^{re.escape(x)}_{n} [^\n]*?=\s+(.*(?:\n +.*)*)', s)]; ok = rhs('ok'); f = rhs('F')
    if len(ok) == 1 and ok[0].startswith(f'{x}_early_ok (first_args '): ok = rhs('early_ok')
    return 'true' if ok and set(ok) == {'true'} else '; '.join(ok), bool(f) and all(r.startswith('gives ') for r in f)

def by_hand(tree, name):
    """For a handwritten theorem, by its statement in statements.record, which
    `proof` compares with the tree: its last claim is about this name. Only
    `if_` puts a condition on the arguments, and `gives` in front of the
    plain function says that it returns a value; for anything else this has
    not been checked.
    """
    parts, depth = [''], 0
    # the type and the plain function, each in brackets
    for c in stated(tree, name) or '':
        depth += (c == '(') - (c == ')'); parts[-1] += c
        if c == ')' and depth == 0: parts.append('')
    if len(parts) == 3 and not parts[2].strip() and 'if_' not in parts[0] + parts[1] and re.match(r' \(λ [^.()]*\. gives ', parts[1]): return 'passed', 'all calls: its theorem, stated by hand, has no condition on the arguments, and the plain function gives a value; CONDITIONAL: on claims about other functions, which `proof` has'
    return 'failed', 'its theorem is by hand, and no plain function is printed for it'

def insides(text):
    """For each pair in the list that AnTT prints, `inside` if `ok` holds and
    the plain function returns a value; `outside` if `ok` is false or the
    plain function throws; otherwise a note that neither is said. This is
    parsed here and not by `hand`, which every tree is made with, so that a
    change of this step does not cause any tree to be made again.
    """
    said, pair, depth = [], [], 0
    for w in re.findall(r'"(?:\\.|[^"\\])*"|[][(){},∷]|[^][(){},∷\s"]+', text):
        if depth == 0 and w not in '(∷': break  # the end of the list
        depth -= w in ')]}'
        if depth > 0: pair.append(w)
        elif w == ')': said.append('outside' if pair[:2] == ['false', ','] or [x for x in pair[2:] if x not in '()'] == ['throws'] else 'inside' if pair[:2] == ['true', ','] else 'it is not said'); pair = []
        depth += w in '([{'
    return said

def evaluated(name, tree, eq, x):
    """The output of AnTT for each call."""
    d = f'{MADE}/trees/{tree}'; t = f'{W}/{name}'; os.makedirs(t); written = f'{H}/inputs/{row.replace("/", ".")}.{name}'
    calls = [(a, v) for pool in pools for n, a, w, _, v in json.load(open(pool))['calls'] if n == name and w != 'undefined' and v not in ('raise', 'endless')]; drawn[name] = len(calls)
    calls = [(a, v) for a, v in calls if not re.search(r'\(\\(?=[\w_ (])', a)]; drawn[name] -= len(calls)
    if not calls: return [], []
    open(f'{t}/calls', 'w').write(''.join(l for l in (open(written) if os.path.exists(written) else ()) if l.startswith(('haskell ', 'antt '))) + ''.join(a + '\n' for a, _ in calls))
    shutil.copytree(f'{d}/antt', f'{t}/antt')
    r = sh(f'{MADE}/tools/hand', 'antt', eq, x, f'{d}/antt/src/{eq}.antt', f'{d}/out/types', f'{t}/calls', f'{t}/antt/src/Try.antt')
    if r.returncode: sys.exit(f'STOP: {name}: {r.stdout + r.stderr}')
    open(f'{t}/antt/src/Lib.antt', 'a').write('pub mod Try\n')
    r = sh(os.environ.get('ANTT') or f'{kit}/../antt-target/release/antt', 'nf', 'src/Try.antt', 'tried', cwd=f'{t}/antt', env={**os.environ, 'ANTT_CACHE_DIR': f'{d}/cache'}); shutil.rmtree(f'{t}/antt')
    open(f'{t}/said', 'w').write(r.stdout + r.stderr)
    if r.returncode: return calls, ' '.join((r.stdout + r.stderr).split())[:200]
    return calls, insides(r.stdout)

drawn = {}
for name, (tree, long) in asked.items():
    say = lambda verdict, why: out.append((name, verdict, why)); d = f'{MADE}/trees/{tree}'
    if not os.path.exists(f'{d}/finished'): say('none', f'make.sh did not finish the tree {tree}'); continue
    os.utime(f'{d}/out/types') if os.path.exists(f'{d}/out/types') else open(f'{d}/out/types', 'w')
    eq = subprocess.run([sys.executable, f'{H}/skeleton.py', d, 'module', long.replace(':', '`')], capture_output=True, text=True).stdout.strip(); f = f'{d}/antt/src/{eq}.antt'
    xs = re.findall(r'(?m)^abbrev pub (\S+)_F : ', open(f).read())
    if not xs: say(*by_hand(tree, name)); continue
    x = xs[-1]; text, total = condition(f, x)
    if text == 'true' and total and f'{row}.{name}' in outside: say('failed', 'tests/outside.tsv has a line for it, and nothing is outside: the condition is `true`, and the plain function gives a value'); continue
    if text == 'true' and total: say('passed', 'all calls: the condition is `true`, and the plain function gives a value'); continue
    if not pools: say('none', '`run` left no calls'); continue
    calls, said = evaluated(name, tree, eq, x)
    if isinstance(said, str): say('failed', f'antt nf: {said}'); continue
    if len(said) != len(calls) or set(said) - {'inside', 'outside'}: say('failed', f'AnTT gives an answer for {len(said)} of {len(calls)} calls: {[s for s in said if s not in ("inside", "outside")][:1]}'); continue
    bad = [a for (a, _), s in zip(calls, said) if s == 'outside']; n = len(calls) - len(bad); known, why = outside.get(f'{row}.{name}', ['0', '']); now = marked(bad)
    more = f'; {drawn[name]} more have a function that was drawn, for which AnTT has no text' if drawn[name] else ''
    if now == known: say('passed', f'{n} calls inside the condition{more}' + (f'; CONDITIONAL: {len(bad)} calls at which GHC has a value are outside: {why}' if bad else ''))
    else: say('failed', f'the condition leaves out {now} of {len(calls)} calls at which GHC has a value' + (f', and tests/outside.tsv says {known}' if known != '0' else '') + (f', as {bad[0]}' if bad else '') + more)
for n, v, why in out: print(step, f'{row}.{n}', v, ' '.join(why.split()), sep='\t')
print('end', step, row, len(out), sep='\t')
