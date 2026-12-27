#!/usr/bin/env python3
"""Makes the loop with proofs again from the prototype and the handwritten
parts:

  programs/NAME/ -> DIR/one, the first pass
  -> DIR/gen/NAME2.hs, printed from the plain functions
  -> GHC compares, and runs the facts as claims
  -> DIR/two, the second pass, with the prototype beside it
  -> one theorem on both Cores

usage: full.py DIR NAME [EFFORT]

NAME is one of PROVED in programs/programs.py. In the environment, KIT and
PRINTER are as for noproof.py, HANDS is another folder to use for programs/,
and EDIT is a JSON list of [old, new] for NAME2.hs.

A handwritten part is a file FUNCTION.hand with blocks that begin with `@@
WHAT`. WHAT is `function` (its clauses), `size`, `ok`, `solves` (clauses),
`before` or `after` (declarations before or after the function), `unfolding`
(names for the proof of `solves`), or `use` (imports). What is left out is
made from the clause. No printed file is kept.
"""
import json, os, re, shutil, sys, time
from noproof import compare, fresh, module_of, run, short
from place import CHECKED, PRINTER, here
import second
sys.path.insert(0, f'{here}/programs')
from programs import PROVED

def blocks(path): return dict(re.findall(r'(?ms)^@@ (\w+)\n(.*?)(?=^@@ |\Z)', open(path).read()))

def by_hand(where):
    """the numbers of lines written by a person or an LLM, without blank lines,
    comments and headings
    """
    n = {}
    for f in sorted(os.listdir(where)):
        if f.endswith(('.hand', '.antt')): n[f] = len([l for l in open(f'{where}/{f}') if l.strip() and not l.strip().startswith(('--', '@@', 'from '))])
    return n

def first(base, name, hand):
    """makes one file of the first pass: prints it, puts in the handwritten
    parts, and checks it
    """
    r = run(sys.executable, f'{CHECKED}/skeleton.py', base, name); module = module_of('z`' + name); path = f'{base}/antt/src/{module}.antt'
    if not os.path.exists(path): return 'refused: ' + short(r.stdout + r.stderr, 'refused', 'rror')
    s = open(path).read(); b = blocks(hand); w = re.search(r'(?m)^pub (\S+)-right :', s)[1]
    def put(pattern, new):
        nonlocal s
        assert len(re.findall(pattern, s)) == 1, (name, pattern, len(re.findall(pattern, s))); s = re.sub(pattern, lambda m: new(m) if callable(new) else new, s)
    if 'solves' not in b and '∙ ?solves' in s: s = second.solves(s, path, w, base)
    put(rf'(?m)^(?:unfoldable )?pub {re.escape(w)} : (.*(?:\n .*)*)\n{re.escape(w)} .*= \?{re.escape(w)}\n',
        lambda m: b.get('before', '') + f'unfoldable pub {w} : {m[1]}\n' + b['function'] + '\n' + b.get('after', ''))
    if 'size' in b: put(r'\?size', b['size'].strip())
    if 'ok' in b: put(rf'(?m)^({re.escape(w)}_ok .*) = true$', lambda m: f'{m[1]} = {b["ok"].strip()}')
    if 'solves' in b: put(rf'(?m)^{re.escape(w)}-solves G .*\n?.*∙ \?solves$', b['solves'].rstrip('\n'))
    if 'unfolding' in b: put(rf'(?m)^unfolding {re.escape(w)} on$', f'unfolding {w} on {b["unfolding"].strip()}')
    if 'use' in b: put(r'(?m)\Afrom |(?<=\n)from Deep\.EqLink ', lambda m: b['use'] + m[0])
    open(path, 'w').write(s); return check(base, module)

def check(base, m):
    r = run(f'{CHECKED}/check.sh', base, m); ok = r.returncode == 0 and re.search(r'\b0 with holes', r.stdout)
    return 'accepted' if ok else 'refused: ' + short(r.stdout, 'rror', m)

def start(base, file, *names):
    fresh(base); r = run(f'{CHECKED}/start.sh', base, file, *names)
    return None if r.returncode == 0 else 'refused at start.sh: ' + short(r.stdout + r.stderr, 'refused', 'nowhere', 'rror')

def full(d, name, effort=3000, log=print):
    """check -> its result"""
    P = PROVED[name]; where = f'{os.environ.get("HANDS", here + "/programs")}/{name}'
    out = {}; t = time.time(); one, two, gen = f'{d}/one', f'{d}/two', f'{d}/gen'; os.makedirs(gen, exist_ok=True); file = next(f for f in (f'{where}/{name}.hs', f'{CHECKED}/programs/{name}.hs') if os.path.exists(f))
    def say(k, v): out[k] = v; log(f'{k}: {v}  [{time.time() - t:.0f} s]'); return v
    bad = start(one, file, *P['functions'])
    if bad: say('first pass', bad); return out
    rs = {f: first(one, f, f'{where}/{f}.hand') for f in P['functions']}
    wrong = {k: v for k, v in rs.items() if v != 'accepted'}
    say('first pass', 'accepted' if not wrong else '; '.join(f'{k} {v}' for k, v in wrong.items()))
    fs = {}
    for m in [f[:-5] for f in sorted(os.listdir(where)) if f.endswith('.antt')]:
        shutil.copy(f'{where}/{m}.antt', f'{one}/antt/src/'); open(f'{one}/antt/src/Lib.antt', 'a').write(f'pub mod {m}\n'); fs[m] = check(one, m)
    if fs: say('the facts, proved', 'accepted' if set(fs.values()) == {'accepted'} else '; '.join(f'{k} {v}' for k, v in fs.items() if v != 'accepted'))
    plain = [f'{module_of("z`" + f)}.{f}' for f in P['functions']]; h2 = f'{gen}/{name}2.hs'
    r = run(sys.executable, PRINTER, one, h2, *P.get('options', []), '--same', *plain, *P['facts'])
    if r.returncode: say('printer', 'refused: ' + short(r.stdout + r.stderr, 'refused')); return out
    weak = re.findall(r'(?m)^cannot refute: (.*)$', r.stdout)
    if weak: say('claims that can never say No', '; '.join(weak))
    shutil.copy(file, gen); x = open(h2).read()
    for old, new in json.loads(os.environ.get('EDIT', '[]')):
        assert old in x, f'not in {name}2.hs: {old}'; x = x.replace(old, new)
    open(h2, 'w').write(x); said, bad = compare(h2, effort, os.path.dirname(file), d)
    if bad: say('GHC', 'refused: ' + short(bad, 'rror', 'time limit'))
    tell = lambda ks: 'no difference' if all(said[k].startswith('Unknown') for k in ks) else '; '.join(f'{k}: {said[k]}' for k in ks if not said[k].startswith('Unknown'))
    if said:
        same, never = tell([k for k in said if k.startswith(('same_', 'full_'))]), [k[5:] for k, v in said.items() if k.startswith('seen_') and v.startswith('a value at 0 ')]
        say('GHC, same function', same if same != 'no difference' or not never else 'no value at any of the tries: ' + ', '.join(never))
        say('GHC, the facts', tell([k for k in said if not k.startswith(('same_', 'full_', 'seen_'))]))
    if wrong: say('second pass', 'not run: the first one is refused'); return out
    bad = start(two, h2, *[n for n, _ in P['second']], *[f'{name}:{f}' for f in P['functions']])
    if bad: say('second pass', bad); return out
    # the files of the first pass, where z`f becomes NAME`f
    for f in sorted(os.listdir(f'{one}/antt/src')):
        if not os.path.exists(f'{two}/antt/src/{f}'):
            open(f'{two}/antt/src/{f}', 'w').write(open(f'{one}/antt/src/{f}').read().replace('z`', f'{name}`')); open(f'{two}/antt/src/Lib.antt', 'a').write(f'pub mod {f[:-5]}\n')
    rs = {n: second.main(two, n, o) for n, o in P['second']}
    wrong = [f'{n} {v}' for n, v in rs.items() if v != 'accepted']
    if say('second pass', 'accepted' if not wrong else '; '.join(wrong)) != 'accepted': return out
    pairs = [f'{p}={module_of("z`" + p.split(".")[1] + "2")}.{p.split(".")[1]}2' for p in plain]
    r = run(sys.executable, f'{here}/same.py', two, *pairs); say('one theorem on both Cores', 'accepted' if r.returncode == 0 and re.search(r'\b0 with holes', r.stdout) else 'refused: ' + short(r.stdout + r.stderr, 'rror'))
    return out

def passed(out, weak=''):
    """whether no step was refused and the claims that can never say No are the
    known ones. A program without handwritten facts has no entry for their
    proofs
    """
    wants = {'GHC, same function': 'no difference', 'GHC, the facts': 'no difference', 'one theorem on both Cores': 'accepted'}
    return all(out.get(k) == v for k, v in wants.items()) and out.get('the facts, proved', 'accepted') == 'accepted' and 'GHC' not in out and out.get('claims that can never say No', '') == weak

if __name__ == '__main__':
    if len(sys.argv) < 3: sys.exit(__doc__)
    out = full(sys.argv[1].rstrip('/'), sys.argv[2], *sys.argv[3:4]); n = by_hand(f'{here}/programs/{sys.argv[2]}'); print('lines by hand:', n, sum(n.values()))
    sys.exit(not passed(out, PROVED[sys.argv[2]].get('weak', '')))
