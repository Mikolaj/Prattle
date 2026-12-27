#!/usr/bin/env python3
"""Runs the loop without proofs: Haskell -> Core -> clauses, computed by AnTT
-> Haskell printed from the clauses. GHC runs both Haskell versions, and the
results are compared.

usage: noproof.py DIR FILE.hs SUFFIX EFFORT NAME... [-- option..]

The options are for antt2hs.py, and a NAME is as for start.sh. DIR is deleted
and made again. Nothing is written by hand, and nothing is proved.

For each NAME one line is printed: `closed`; `different`, with the try;
`weaker`, if the clause throws, or gives nothing within a second, where GHC
has a value; or `refused`, with the part that refused it and the reason.

The environment may have these, and what place.py lists:

  REUSE  a finished project of the same program, whose Core, clauses and
         refusals are used again, for example with another printer
  EDIT   a JSON list of [old, new] for the printed module, to plant a fault;
         each old text must occur there once
"""
import glob, json, os, re, shutil, subprocess, sys, time
from place import CACHE, CHECKED, GHC_TREE, KIT, LOOP, MADE, PRINTER, RATTLE_TREE, here
sys.path.insert(0, CHECKED)
from codes import unfinished

def run(*a, **k): return subprocess.run(a, capture_output=True, text=True, **k)

def fresh(base):
    """makes an empty directory for a project; the library is checked once for
    all projects
    """
    shutil.rmtree(base, ignore_errors=True); os.makedirs(f'{base}/out')
    for c in 'cache', 'cache-shown': os.makedirs(f'{CACHE}/{c}', exist_ok=True); os.symlink(f'{CACHE}/{c}', f'{base}/{c}')

def module_of(n): return 'Eq' + ''.join(p[:1].upper() + p[1:] for p in re.sub(r'\W', '_', n.split('`')[1]).split('_'))

def short(text, *lead):
    """the line of a message that gives the reason, without the folders of this
    machine, since the record keeps it
    """
    for d in (LOOP, MADE, GHC_TREE, RATTLE_TREE, KIT): text = text.replace(f'{d}/', '')
    ls = [l.strip() for l in text.strip().split('\n') if l.strip()]
    for w in lead:
        for l in ls:
            if w in l: return l[:220]
    return ls[-1][:220] if ls else 'no message'

def because(text):
    """why GHC refuses a module: its first error and the text of this error"""
    m = re.search(r'(\S+: error: \[GHC-\d+\])\s*\n?\s*(?:\u2022\s*)?(.*)', text); return short(f'{m[1]} {m[2]}') if m and not m[2].startswith('|') else short(text, 'rror', 'time limit') if text else 'no answer'

def compare(out, effort, hsdir, base):
    """runs the claims of a printed module: name -> its result; or a message"""
    d = os.path.dirname(out)
    for m in 'haskell/Tries', 'haskell/Agree', '../checked/properties/Say', '../checked/properties/harness/Said': shutil.copy(f'{here}/{m}.hs', d)
    r = run(f'{here}/ghc.sh', f'{base}/run', os.path.basename(out)[:-3], str(effort), d, hsdir)
    said = dict(re.findall(r'(?m)^(\w+[\w\']*): (.*)$', r.stdout)) if 'rror:' not in r.stdout else {}
    return said, '' if r.returncode == 0 else 'time limit' if r.returncode == 124 else (r.stdout + r.stderr).strip()


def instances(base, plan, asked, log):
    """the plan together with what it leaves out: the instances of classes,
    and their methods that have a file in checked/library/, such as `==` on
    lists. `skeleton.py order` lists them for hand files, callees first; so
    each requested function gets a hand file here that has only its name
    """
    d = f'{base}/out/asked'; os.makedirs(d, exist_ok=True); fs = []
    for i, n in enumerate(asked): fs.append(f'{d}/{i}.antt'); open(fs[-1], 'w').write(f'-- by hand: {n}\n')
    q = run(f'{CHECKED}/on', '-T', '60', sys.executable, f'{CHECKED}/skeleton.py', base, 'order', *fs); out, left = [], [(n, what, ()) for n, what in plan]
    if q.returncode: log(f'  no instances: {short(q.stdout + q.stderr)}'); return left
    for l in q.stdout.splitlines():
        f, n, *how = l.split(' ')
        if n not in [x[0] for x in left + out]: out.append((n, '', how if f == '-' else ()))
        while n in [x[0] for x in left]: out.append(left.pop(0))
    return out + left

def without_value(text):
    """the functions in whose clause clause.py finds a place without a
    value. This includes local loops and functions that are passed as
    arguments, whose lemmas are indented. Such a place is printed as an
    exception, and a function that is `closed` may have one that no try
    reaches
    """
    return [x[2] for x in re.finditer(r'(?ms)^( *)(\S+)-is : (.*?)^\1unfolding ', text) if unfinished(x[3])]

def loop(base, file, suffix, effort, names, opts=(), log=lambda s: None):
    "name -> (verdict, reason)"
    fresh(base); res = {}; names = list(names); hs = f'{base}/hs'; os.makedirs(hs); beside = os.path.dirname(os.path.abspath(file)); todo = [os.path.basename(file)]
    # if the module was printed by the loop, this is a second round, and its
    # imports are where the first round left the program
    folders = [beside, *([os.path.join(os.path.dirname(beside), 'hs')] if os.path.basename(beside) == 'gen' else [])]
    def text_of(f): return next((p for d in folders if os.path.exists(p := f'{d}/{f}')), None)
    # copies the program with everything exported, since the comparison calls
    # its functions by name
    while todo:
        f = todo.pop(); x = open(text_of(f)).read(); open(f'{hs}/{f}', 'w').write(re.sub(r'(?ms)^(module\s+[\w.]+)\s*\(.*?\)\s*where', r'\1 where', x, count=1))
        todo += [m + '.hs' for m in re.findall(r'(?m)^import\s+(?:qualified\s+)?(\w+)', x) if text_of(f'{m}.hs') and not os.path.exists(f'{hs}/{m}.hs')]
    # the texts of a program in checked/programs/ are kept with those of the
    # other everyday programs
    texts = [f for d in (f'{here}/programs/everyday', *folders) for f in glob.glob(f'{d}/*.texts') if os.path.exists(f'{hs}/{os.path.basename(f)[:-6]}.hs')]
    file = f'{hs}/{os.path.basename(file)}'; start = lambda ns: run(f'{CHECKED}/start.sh', base, file, *ns)
    # the file of each function
    old = os.environ.get('REUSE'); old = old if old and os.path.exists(f'{old}/out/plan') else None; kept = f'{base}/out/refused.json'; gone = why = {}; file_of = {}
    if old:
        its = lambda d: {os.path.basename(f): open(f).read() for f in glob.glob(f'{d}/hs/*.hs')}; a, b = its(base), its(old); other = sorted(f for f in {*a, *b} if a.get(f) != b.get(f))
        if other: raise ValueError(f'REUSE: the project there is not of the same program: {", ".join(other)}')
        shutil.rmtree(base); shutil.copytree(old, base, symlinks=True); r = None
        if os.path.exists(kept): gone, why, *files = json.load(open(kept)); file_of.update(*files); res = {n: tuple(v) for n, v in gone.items() if n in names}; names = [n for n in names if n not in gone]
    else: r = start(names)
    for f in texts: shutil.copy(f, hs)
    # one name at a time, so that one refused name does not hide the others
    if r and r.returncode:
        for n in list(names):
            q = start([n])
            if q.returncode: names.remove(n); res[n] = 'refused', 'start: ' + short(q.stdout + q.stderr, 'nowhere', 'refused', 'no form', 'rror')
        if not names: return res
        r = start(names)
        if r.returncode: return dict(res, **{n: ('refused', 'start: ' + short(r.stdout + r.stderr, 'refused', 'nowhere')) for n in names})
    if r: open(f'{base}/out/plan', 'w').write(r.stdout)
    plan = re.findall(r'(?m)^  (\S+): (.*)$', open(f'{base}/out/plan').read()); gone = dict(res, **gone); why = dict(why)
    # `z` stands for the main module; a function of the library with the same
    # name does not count
    def mark(n):
        *m, f = n.rsplit(':', 1); m = m[0] if m and m[0] != os.path.basename(file)[:-3] else 'z'; return next((p for p, _ in plan if p == f'{m}`' + f.replace('.', 'dot')), None)
    marks = {n: mark(n) for n in names}
    steps = [(n, what, ()) for n, what in plan] if old else instances(base, plan, [m for m in marks.values() if m], log); whose = {}
    # only skeleton.py says which file a function has, for example for `f'`
    # beside `f`. If two functions had the same file, one would get the verdict
    # of the other
    for n, what, _ in steps:
        if 'REFUSED' in what: why[n] = 'plan: ' + what.split('REFUSED')[-1].strip(' :'); continue
        if n not in file_of:
            q = run(f'{CHECKED}/on', '-T', '60', sys.executable, f'{CHECKED}/skeleton.py', base, 'module', n); m = q.stdout.strip()
            if q.returncode or not re.fullmatch(r'Eq\w+', m): why[n] = 'clause: no file: ' + short(q.stdout + q.stderr); continue
            file_of[n] = m
        if (other := whose.setdefault(file_of[n], n)) != n: why[n] = why[other] = f'clause: {other} and {n} would both have the file {file_of[n]}.antt'
    for n, what, how in steps:
        if n in why: continue
        t = time.time(); m = file_of[n]; path = f'{base}/antt/src/{m}.antt'
        if old and os.path.exists(path): continue
        q = run(f'{CHECKED}/on', '-T', '120', sys.executable, f'{CHECKED}/skeleton.py', base, n, *how); text = q.stdout + q.stderr if q.returncode != 124 else 'time limit of 2 min'
        s = open(path).read() if os.path.exists(path) else ''
        if q.returncode == 0 and s and '?clause' not in s and not (how and 'holes: ?' in text): log(f'  {n}: clause, {time.time() - t:.0f} s'); continue
        why[n] = 'clause: ' + short(text, 'too long to show', 'refused', 'no clause', 'rror', f'{m}.antt:', 'note'); log(f'  {n}: NO clause, {time.time() - t:.0f} s: {why[n]}')
        if s: os.remove(path); l = f'{base}/antt/src/Lib.antt'; x = open(l).read(); open(l, 'w').write(x.replace(f'pub mod {m}\n', ''))
    # what start.sh refused, and what has no clause
    json.dump([gone, why, file_of], open(kept, 'w')); good = []
    for n in names:
        k = marks[n]
        if k is None: res[n] = 'refused', 'plan: no function of this name gets a file: there is none, or its text is a part of the clause of its caller'; continue
        if k in why: res[n] = 'refused', why[k]; continue
        m = file_of[k]; good.append((n, f'{m}.' + re.search(r'(?m)^pub (\S+)-right :', open(f'{base}/antt/src/{m}.antt').read())[1]))
    out = f'{base}/gen/{os.path.basename(file)[:-3]}{suffix}.hs'; os.makedirs(f'{base}/gen', exist_ok=True); printed = []
    pr = lambda out, gs: run(sys.executable, PRINTER, base, out, '--suffix', suffix, '--clause', '--same', *opts, *gs)
    for n, g in good:  # each one separately, to find out which one is refused
        q = pr(f'{base}/gen/One.hs', [g])
        if q.returncode: res[n] = 'refused', 'printer: ' + short(q.stdout + q.stderr, 'refused').replace(os.path.abspath(base), '').split('refused: ')[-1]
        else: printed.append((n, g))
    if not printed: return res
    q = pr(out, [g for _, g in printed]); edits = json.loads(os.environ.get('EDIT', '[]'))
    if edits:
        x = open(out).read()
        for a, b in edits: assert x.count(a) == 1, f'not once in {out}: {a}'; x = x.replace(a, b)
        open(out, 'w').write(x)
    said, bad = compare(out, effort, hs, base) if q.returncode == 0 else ({}, 'printer: ' + short(q.stdout + q.stderr))
    def lines(g): w = re.sub(r'[^\x00-\x7f]', lambda m: 'u%x' % ord(m[0]), re.sub(r"[^\w']", '_', g.split('.', 1)[1])); w = w[:1].lower() + w[1:] + suffix; return [said.get(f'{x}_{w}') for x in ('same', 'full', 'seen')]
    left = [(n, g) for n, g in printed if None in lines(g)]
    if left and edits: raise SystemExit('the edited module: ' + because(bad))
    for n, g in left:  # one by one
        one = f'{base}/gen/One.hs'; pr(one, [g]); a, b = compare(one, effort, hs, base); said.update(a)
        if None in lines(g): res[n] = 'refused', 'GHC: ' + because(b)
    for n, g in printed:
        if n in res: continue
        w = without_value(open(f"{base}/antt/src/{g.split('.')[0]}.antt").read())
        a, b, c = lines(g); res[n] = ('different', a) if not a.startswith('Unknown') else ('weaker', 'throws, says nothing or does not terminate where GHC has a value: ' + b) if not b.startswith('Unknown') else ('refused', 'GHC: nothing to compare: ' + c) if c.startswith('a value at 0 ') else ('closed', c)
        if w: res[n] = res[n][0], res[n][1] + f'; `unfinished` is in the clause of {", ".join(w)}'
    return res

if __name__ == '__main__':
    args = sys.argv[1:]; opts = []
    if '--' in args: i = args.index('--'); opts = args[i + 1:]; args = args[:i]
    if len(args) < 5: sys.exit(__doc__)
    began = time.time(); res = loop(args[0].rstrip('/'), args[1], args[2], args[3], args[4:], opts, print)
    for n in args[4:]: print(f'{n}: {res[n][0]}: {res[n][1]}')
    print(f'{time.time() - began:.0f} s')
