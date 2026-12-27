#!/usr/bin/env python3
"""Finds what the standing test does not reach: the cases of the printer of
Core, the rows of primitives.rows and the cuts, each with a function that
notices it.

usage: reach.py runs all steps, after a complete run of standing.py

usage: reach.py WORD ... runs only these steps, of `kit functions tests
notice table`

The table goes to LOOP/reach/table.md, and the results to
LOOP/reach/reach.json.

The printer is compiled with a marker in each case (Reach.hs), and the
library modules that the programs reach are printed with it. So the linked
program of a function shows which cases printed it.

A case that is reached is not yet noticed, since much of a linked program
never runs. So each case is then removed: what it printed is replaced by
`raise` in the linked program, and AnTT computes the clause again. The case
is noticed if the clause of a function that is `closed` changes. The same is
done for each operation and each cut, whose definition becomes `raise`.

The tests of checked/tests are tried first in the same way, on the
machine. The loop is tried only for what they do not notice.
"""
import json, os, re, shutil, subprocess, sys, time
from place import CACHE, GHC_TREE, LOOP, MADE, ON, TRUSTED, here
from noproof import module_of
sys.path.insert(0, f'{here}/programs')
R = f'{LOOP}/reach'; K = f'{R}/kit'; KM = f'{K}/made'; TOOL = f'{R}/tool/reach'; MOST = int(os.environ.get('MOST', 3)); TESTS = 'Spelled Literals Repairs Prims Lists Optimised Cuts'.split()
ENV = dict(os.environ, KIT=K, MADE=KM, CACHE=CACHE)

def run(*a, env=None, **k): return subprocess.run(a, capture_output=True, text=True, env=env, **k)
def tool(*a):
    r = run(TOOL, *a); assert r.returncode == 0, r.stderr[:500]; return r.stdout
def must(r):
    if r.returncode: sys.exit((r.stdout + r.stderr)[-1500:])
def results(): return json.load(open(f'{LOOP}/standing.json'))
def folder(file, n): return f'{R}/functions/{os.path.basename(file)[:-3]}-{n}'
def closing(): return [(f, n) for f, p in results().items() for n, v in p['res'].items() if v[0] == 'closed']

def kit():
    shutil.rmtree(R, ignore_errors=True); os.makedirs(f'{R}/tool'); os.makedirs(f'{KM}/library')
    must(run(ON, f'{GHC_TREE}/_build/stage1/bin/ghc', '-XGHC2024', '-package-env', '-', '-Wall', '-O1', '-v0', '-outputdir', f'{R}/tool', '-o', TOOL, f'{here}/Reach.hs', f'{here}/ReachTool.hs'))
    for d in 'trusted', 'checked': shutil.copytree(f'{TRUSTED}/../{d}', f'{K}/{d}', ignore=shutil.ignore_patterns('__pycache__'))
    open(f'{R}/cases', 'w').write(tool('mark', f'{TRUSTED}/PrintCore.hs', f'{K}/trusted/PrintCore.hs'))
    must(run(f'{K}/checked/plugin.sh', f'{KM}/plugin', env=ENV))
    for f in os.listdir(f'{MADE}/library'): os.symlink(os.path.realpath(f'{MADE}/library/{f}'), f'{KM}/library/{f}')
    os.symlink(os.path.realpath(f'{MADE}/primitives.core'), f'{KM}/primitives.core')
    os.symlink(f'{MADE}/tools', f'{KM}/tools')
    ms = sorted({m for f in results() for d in [f'{LOOP}/standing'] for p in os.listdir(d) if p.split('-')[0] == os.path.basename(f)[:-3] and os.path.exists(f'{d}/{p}/build/linked.json')
                 for m in json.load(open(f'{d}/{p}/build/linked.json'))['modules'] if os.path.exists(f'{MADE}/library/{m}.core')})
    must(run(f'{K}/trusted/print.sh', f'{R}/library', *ms, env=ENV))
    for m in ms:
        for e in 'core', 'types': os.remove(f'{KM}/library/{m}.{e}'); shutil.copy(f'{R}/library/{m}.{e}', f'{KM}/library/')
    print(len(open(f'{R}/cases').readlines()), 'cases;', len(ms), 'modules of the library printed with markers')

def start(to, file, n):
    os.makedirs(to, exist_ok=True)
    for c in 'cache', 'cache-shown':
        if not os.path.lexists(f'{to}/{c}'): os.symlink(f'{CACHE}/{c}', f'{to}/{c}')
    name = os.path.basename(file)[:-3]; hs = next(f'{LOOP}/standing/{p}/hs/{name}.hs' for p in sorted(os.listdir(f'{LOOP}/standing')) if p.split('-')[0] == name)
    return run(f'{K}/checked/start.sh', to, hs, n, env=ENV)

def functions():
    got = {}
    for file, n in closing():
        d = folder(file, n); r = start(d, file, n); must(r); open(f'{d}/out/plan', 'w').write(r.stdout)
        ms, ns = tool('found', f'{d}/antt/src/Program.antt').split('\n')[:2]; got[d] = dict(cases=sorted(set(map(int, ms.split()))), names=ns.split(), plan=re.findall(r'(?m)^  (\S+): ', r.stdout))
    json.dump(got, open(f'{R}/functions.json', 'w')); print(len(got), 'functions linked')

def tests():
    """runs the tests with markers, and finds which of their bindings notices
    what. Of the bindings that reach something, the few with the fewest
    definitions are run separately on the machine, with it and without it; of
    a list, each_.., the first 200 elements are used
    """
    os.environ.update(MADE=KM); sys.path.insert(0, f'{K}/checked'); from ask import run as machine, top
    os.makedirs(f'{KM}/tests', exist_ok=True); shutil.copy(f'{MADE}/tests/Prims.hs', f'{KM}/tests/'); got = {}; base = {}; todo = {}
    def said(p, t):
        if not t.startswith('each_'): return repr(machine(p, [top('z`' + t)], True, 3_000_000)[0][0])
        out, e = [], top('z`' + t)
        for _ in range(200): out.append(f'(case {e} (alt 1 (var 1) no_alt))'); e = f'(case {e} (alt 1 (var 0) no_alt))'
        return repr([v for v, _ in machine(p, out, True, 100_000)])
    for t in TESTS:
        r = run(sys.executable, f'{K}/checked/test.py', t, env=ENV); print((r.stdout or r.stderr).strip().split('\n')[-1][:160], flush=True)
        p = f'{KM}/tests/{t}/antt/src/Program.antt'; calls = json.load(open(f'{KM}/tests/{t}/build/linked.json'))['calls']; marks = {}
        for l in open(p):
            if l.startswith('program '): marks[l.split(' ')[1]] = {int(n) for n in re.findall(r'\{-@(\d+)-\}', l)}
        for b in [n for n in marks if re.match(r'z`(t_|each_)', n)]:
            seen, stack = set(), [b]
            while stack:
                if (x := stack.pop()) not in seen: seen.add(x); stack += calls.get(x, [])
            for x in {('name', n) for n in seen} | {('case', str(c)) for n in seen for c in marks.get(n, ())}: todo.setdefault(x, []).append((len(seen), t, b[2:]))
    for kind, x in things():
        has = sorted(todo.get((kind, x), [])); r = dict(linked=len(has), by=None)
        for _, t, b in has[:MOST]:
            p = f'{KM}/tests/{t}/antt/src/Program.antt'; q = f'{KM}/tests/{t}/without/src/Program.antt'; os.makedirs(os.path.dirname(q), exist_ok=True); tool('without', x, p, q)
            if (t, b) not in base: base[t, b] = said(p, b)
            if said(q, b) != base[t, b]: r['by'] = f'{t}.{b}'; break
        got[f'{kind} {x}'] = r; json.dump(got, open(f'{R}/tests.json', 'w'), indent=1)
    print(sum(r['by'] is not None for r in got.values()), 'of', len(got), 'noticed by a test')

def things():
    "each case of the printer, each operation with a row, each cut: (kind, number or name)"
    out = [('case', c.split('\t')[0]) for c in open(f'{R}/cases').read().splitlines()] + [('name', n) for l in tool('rows', f'{TRUSTED}/primitives.rows').splitlines() for n in l.split('\t')[1].split()]
    return out + [('name', n) for n in tool('cuts', f'{TRUSTED}/cuts.core').split()]

def clauses(d, plan):
    """the clauses that AnTT computes for the program in d, as texts; None where
    a limit was reached, which says nothing
    """
    out = {}
    for f in os.listdir(f'{d}/antt/src'):
        if f.startswith('Eq') and f not in ('EqFoldr.antt', 'EqLink.antt', 'Equation.antt'): os.remove(f'{d}/antt/src/{f}')
    for n in plan:
        r = run(f'{K}/checked/on', '-T', '60', sys.executable, f'{K}/checked/skeleton.py', d, n, env=ENV)
        p = f'{d}/antt/src/{module_of(n)}.antt'; s = open(p).read() if os.path.exists(p) else (r.stdout + r.stderr)[-300:]
        out[n] = re.sub(r'\{-.*?-\}', '', s) if r.returncode in (0, 1) and 'ResourceLimit' not in r.stdout else None
    return out

def notice():
    got = json.load(open(f'{R}/functions.json')); base = {}; res = {}; path = f'{R}/reach.json'; order = sorted(got, key=lambda d: (len(got[d]['plan']), len(got[d]['names'])))
    # what a test notices is not tried here, unless ALL is set
    tested = {} if os.environ.get('ALL') else {k for k, r in json.load(open(f'{R}/tests.json')).items() if r['by']}
    for kind, x in things():
        if f'{kind} {x}' in tested: continue
        has = [d for d in order if (int(x) in got[d]['cases'] if kind == 'case' else x in got[d]['names'])]; r = dict(linked=len(has), tried=0, by=None); began = time.time()
        for d in has[:MOST]:
            keep = f'{d}/Program.marked'; program = f'{d}/antt/src/Program.antt'; lib = f'{d}/antt/src/Lib.antt'
            # otherwise nothing could differ
            if d not in base: shutil.copy(program, keep); shutil.copy(lib, f'{d}/Lib.first'); base[d] = clauses(d, got[d]['plan']); assert any(s and '-is' in s and '?clause' not in s for s in base[d].values()), (d, base[d])
            shutil.copy(f'{d}/Lib.first', lib); tool('without', x, keep, program); now = clauses(d, got[d]['plan']); shutil.copy(keep, program); shutil.copy(f'{d}/Lib.first', lib); r['tried'] += 1
            if any(None not in (s, now[n]) and s != now[n] for n, s in base[d].items()): r['by'] = os.path.basename(d); break
            if any(None in (s, now[n]) for n, s in base[d].items()): r['limit'] = True
        res[f'{kind} {x}'] = r; json.dump(res, open(path, 'w'), indent=1)
        if has: print(kind, x, r, f'{time.time() - began:.0f} s', flush=True)

def table():
    res = json.load(open(f'{R}/reach.json')); ts = json.load(open(f'{R}/tests.json')); what = {}; none = dict(linked=0, by=None)
    for c in open(f'{R}/cases').read().splitlines(): n, f, l = c.split('\t'); what[f'case {n}'] = f'case {n}, {f}: `{l}`'
    for l in tool('rows', f'{TRUSTED}/primitives.rows').splitlines(): what.update({f'name {n}': f'row `{l.split(chr(9))[0]}`: {n}' for n in l.split('\t')[1].split()})
    what.update({f'name {n}': f'cut {n}' for n in tool('cuts', f'{TRUSTED}/cuts.core').split()}); o = [(w, ts.get(k, none), res.get(k, none)) for k, w in what.items()]
    kinds = [('noticed by a test', lambda t, r: t['by']), ('noticed by a function of the loop only', lambda t, r: not t['by'] and r['by']),
             ('reached, and no test that was run notices it', lambda t, r: not t['by'] and not r['by'] and t['linked'] + r['linked']), ('reached by nothing', lambda t, r: not t['linked'] + r['linked'])]
    text = []
    for title, yes in kinds: rs = [x for x in o if yes(*x[1:])]; text += [f'## {title}: {len(rs)}', '', '| what | by | tests, functions that reach it |', '|---|---|---|'] + [f'| {w.replace("|", "/")} | {t["by"] or r["by"] or ("a limit was met" if r.get("limit") else "")} | {t["linked"]}, {r["linked"]} |' for w, t, r in rs] + ['']
    open(f'{R}/table.md', 'w').write('\n'.join(text)); print('; '.join(f'{title}: {sum(bool(yes(*x[1:])) for x in o)}' for title, yes in kinds))

if __name__ == '__main__':
    for s in sys.argv[1:] or ['kit', 'functions', 'tests', 'notice', 'table']: t = time.time(); print('==', s, flush=True); globals()[s](); print(f'   {time.time() - t:.0f} s', flush=True)
