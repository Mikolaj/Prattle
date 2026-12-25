#!/usr/bin/env python3
"""The loop without proofs: Haskell -> Core -> clauses, computed by AnTT ->
Haskell printed from the clauses -> both run by GHC and compared.

usage: noproof.py DIR FILE.hs SUFFIX EFFORT NAME... [-- option..]

The options are for antt2hs.py. The NAMEs are as for start.sh. DIR is made
again.

Nothing is handwritten and nothing is proved. For each NAME it prints one
line: closed, different (at which try), weaker (the clause throws where
GHC has a value), or refused, by what and why. place.py says which other
variables the environment may set. REUSE names a finished project of the same
program, whose Core and clauses are used again.
"""
import os, re, shutil, subprocess, sys, time
from place import CACHE, CHECKED, GHC_TREE, KIT, LOOP, MADE, PRINTER, RATTLE_TREE, here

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

def compare(out, effort, hsdir, base):
    """runs the claims of a printed module: name -> its result; or a message"""
    d = os.path.dirname(out)
    for m in 'haskell/Tries', 'haskell/Agree', '../checked/properties/Say', '../checked/properties/harness/Said': shutil.copy(f'{here}/{m}.hs', d)
    r = run(f'{here}/ghc.sh', f'{base}/run', os.path.basename(out)[:-3], str(effort), d, hsdir)
    said = dict(re.findall(r'(?m)^(\w+[\w\']*): (.*)$', r.stdout)) if 'rror:' not in r.stdout else {}
    return said, '' if r.returncode == 0 else 'time limit' if r.returncode == 124 else (r.stdout + r.stderr).strip()


def loop(base, file, suffix, effort, names, opts=(), log=lambda s: None):
    "name -> (verdict, reason)"
    fresh(base); res = {}; names = list(names); hs = f'{base}/hs'; os.makedirs(hs); beside = os.path.dirname(os.path.abspath(file)); todo = [os.path.basename(file)]
    # copies the program with everything exported, since the comparison calls
    # its functions by name
    while todo:
        f = todo.pop(); x = open(f'{beside}/{f}').read(); open(f'{hs}/{f}', 'w').write(re.sub(r'(?ms)^(module\s+[\w.]+)\s*\(.*?\)\s*where', r'\1 where', x, count=1))
        todo += [m + '.hs' for m in re.findall(r'(?m)^import\s+(?:qualified\s+)?(\w+)', x) if os.path.exists(f'{beside}/{m}.hs') and not os.path.exists(f'{hs}/{m}.hs')]
    file = f'{hs}/{os.path.basename(file)}'; start = lambda ns: run(f'{CHECKED}/start.sh', base, file, *ns)
    # a finished project of the same program, whose Core and clauses are used
    # again, for example with another printer
    old = os.environ.get('REUSE')
    if old: shutil.rmtree(base); shutil.copytree(old, base, symlinks=True); r = None
    else: r = start(names)
    # one name at a time, so that one refused name does not hide the others
    if r and r.returncode:
        for n in list(names):
            q = start([n])
            if q.returncode: names.remove(n); res[n] = 'refused', 'start: ' + short(q.stdout + q.stderr, 'nowhere', 'refused', 'no form', 'rror')
        if not names: return res
        r = start(names)
        if r.returncode: return dict(res, **{n: ('refused', 'start: ' + short(r.stdout + r.stderr, 'refused', 'nowhere')) for n in names})
    if r: open(f'{base}/out/plan', 'w').write(r.stdout)
    plan = re.findall(r'(?m)^  (\S+): (.*)$', open(f'{base}/out/plan').read()); why = {}
    marks = {n: next((p for p, _ in plan if p.split('`')[1] == n.split(':')[-1].replace('.', 'dot') and p[0] != 'l'), None) for n in names}
    for n, what in plan:
        if 'REFUSED' in what: why[n] = 'plan: ' + what.split('REFUSED')[-1].strip(' :'); continue
        t = time.time(); m = module_of(n); path = f'{base}/antt/src/{m}.antt'
        if old and os.path.exists(path): continue
        q = run(f'{CHECKED}/on', '-T', '120', sys.executable, f'{CHECKED}/skeleton.py', base, n); text = q.stdout + q.stderr if q.returncode != 124 else 'time limit of 2 min'
        s = open(path).read() if os.path.exists(path) else ''
        if q.returncode == 0 and s and '?clause' not in s: log(f'  {n}: clause, {time.time() - t:.0f} s'); continue
        why[n] = 'clause: ' + short(text, 'too long', 'refused', 'no clause', 'rror', f'{m}.antt:', 'note'); log(f'  {n}: NO clause, {time.time() - t:.0f} s: {why[n]}')
        if s: os.remove(path); l = f'{base}/antt/src/Lib.antt'; x = open(l).read(); open(l, 'w').write(x.replace(f'pub mod {m}\n', ''))
    good = []
    for n in names:
        k = marks[n]
        if k is None: res[n] = 'refused', 'plan: no function of this name gets a file: there is none, or its text is a part of the clause of its caller'; continue
        if k in why: res[n] = 'refused', why[k]; continue
        good.append((n, f'{module_of(k)}.' + re.search(r'(?m)^pub (\S+)-right :', open(f'{base}/antt/src/{module_of(k)}.antt').read())[1]))
    out = f'{base}/gen/{os.path.basename(file)[:-3]}{suffix}.hs'; os.makedirs(f'{base}/gen', exist_ok=True); printed = []
    pr = lambda out, gs: run(sys.executable, PRINTER, base, out, '--suffix', suffix, '--clause', '--same', *opts, *gs)
    for n, g in good:  # each one separately, to find out which one is refused
        q = pr(f'{base}/gen/One.hs', [g])
        if q.returncode: res[n] = 'refused', 'printer: ' + short(q.stdout + q.stderr, 'refused').replace(os.path.abspath(base), '').split('refused: ')[-1]
        else: printed.append((n, g))
    if not printed: return res
    q = pr(out, [g for _, g in printed])
    said, bad = compare(out, effort, hs, base) if q.returncode == 0 else ({}, 'printer: ' + short(q.stdout + q.stderr))
    if bad and not said:  # one by one
        for n, g in printed:
            one = f'{base}/gen/One.hs'; pr(one, [g]); a, b = compare(one, effort, hs, base); said.update(a)
            if b: res[n] = 'refused', 'GHC: ' + short(b, 'rror', 'time limit')
    for n, g in printed:
        w = re.sub(r"[^\w']", '_', g.split('.', 1)[1]); w = w[:1].lower() + w[1:] + suffix; a, b = said.get(f'same_{w}'), said.get(f'full_{w}')
        if n in res: continue
        res[n] = ('refused', 'GHC: ' + (bad or 'no answer')) if a is None or b is None else ('different', a) if not a.startswith('Unknown') else ('weaker', 'throws, or says nothing, where GHC has a value: ' + b) if not b.startswith('Unknown') else ('closed', a)
    return res

if __name__ == '__main__':
    args = sys.argv[1:]; opts = []
    if '--' in args: i = args.index('--'); opts = args[i + 1:]; args = args[:i]
    if len(args) < 5: sys.exit(__doc__)
    began = time.time(); res = loop(args[0].rstrip('/'), args[1], args[2], args[3], args[4:], opts, print)
    for n in args[4:]: print(f'{n}: {res[n][0]}: {res[n][1]}')
    print(f'{time.time() - began:.0f} s')
