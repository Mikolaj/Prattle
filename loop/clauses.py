#!/usr/bin/env python3
"""Takes functions of nofib that pass the survey, and checks whether AnTT
computes the clause of each function that needs a file. Nothing is written by
hand: each hand file has only its first line.

usage: loop/clauses.py N SEED | @FILE WORD | read SEED

  N SEED      draws N functions by SEED from those that pass. The step
              `take` of the matrix must have run over nofib. Runs on CPUS;
              the results go to MADE/loop/clauses.SEED.jsonl
  @FILE WORD  takes the functions of an earlier result file, or of a file
              with a line for each, PROGRAM and NAME; the results go to
              MADE/loop/clauses.WORD.jsonl
  read SEED   sums up an earlier run

For each function without success it prints the result of each part: `too
long`, `unfinished`, `no clause`, `not known` where AnTT reached a limit,
`print:` where skeleton.py stopped, REFUSED. A computed clause is not yet a
proof.
"""
import json, os, random, re, shutil, subprocess, sys
from collections import Counter
from concurrent.futures import ThreadPoolExecutor
from queue import Queue
K = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); MADE = os.path.realpath(os.environ.get('MADE') or f'{K}/made'); SV = f'{MADE}/matrix/nofib'; here = f'{MADE}/loop'
def read(seed):
    R = [json.loads(l) for l in open(f'{here}/clauses.{seed}.jsonl')]; c = Counter(); good = 0; own = 0
    for r in R:
        if r['end'] != 'tried': print(r['program'], r['name'], r['end'].upper(), r.get('why', '')[-130:].replace('\n', ' ')); continue
        e = {k: v.replace('library ', '') for k, v in r['each'].items()}
        for v in e.values(): c[v.split(' throws')[0][:30]] += 1
        ok = bool(e) and all(v.startswith('clause') for v in e.values()) and not r['refused']; good += ok
        # not the last one, which is a callee if the function itself got no file
        m, f = r['name'].split(':', 1); own += any(e.get(k, '').startswith('clause') for k in ('z`' + f, m.replace('.', '_') + '`' + f))
        if not ok: print(r['program'], r['name'], {k: v[:170] for k, v in e.items() if not v.startswith('clause')}, [x[:200] for x in r['refused']])
    print(dict(c)); print(len(R), 'functions; every part has a clause:', good, '; the function itself has one:', own)
if len(sys.argv) != 3: sys.exit(__doc__)
if sys.argv[1] == 'read': read(sys.argv[2]); sys.exit()
seed, cpus = sys.argv[2], (os.environ.get('CPUS') or '0').split(',')
rows = [l.rstrip('\n').split('\t') for d, _, fs in sorted(os.walk(SV)) if 'facts' in fs for l in open(f'{d}/facts')]
good = [r for r in rows if not r[3] and not r[4]]
if sys.argv[1][0] == '@': picks = [[r['program'], r['name'], r.get('kind', '')] if l[0] == '{' else [*l.split(), ''] for l in open(sys.argv[1][1:]) for r in [json.loads(l) if l[0] == '{' else {}]]
else: random.seed(int(seed)); picks = random.sample(good, int(sys.argv[1]))
free = Queue(); [free.put(c) for c in cpus]
print(len(rows), 'functions', len(good), 'pass', flush=True)
def one(r):
    p, name, kind = r[:3]; cpu = free.get(); d = f'{here}/clauses/{seed}-{picks.index(r)}'
    try:
        env = {**os.environ, 'CPUS': cpu}; run = lambda *c: subprocess.run([f'{K}/checked/on', '-T', '300', *c], capture_output=True, text=True, env=env)
        shutil.rmtree(d, ignore_errors=True); src = f'{SV}/{p}'; main = open(f'{src}/main').read()
        os.makedirs(f'{d}/out'); os.makedirs(f'{d}/hands'); os.makedirs(f'{d}/antt/src'); shutil.copytree(f'{src}/build', f'{d}/build', ignore=lambda a, b: ['linked.json'])
        run(f'{K}/checked/project.sh', d); run('sh', '-c', f'cp {K}/trusted/*.antt {K}/checked/tree/*.antt {d}/antt/src/')
        m, f = name.split(':', 1); res = {'program': p, 'name': name, 'kind': kind}
        x = run(f'{K}/trusted/link.sh', '--quiet', '--kit', d, main, f if m == main else name)
        if x.returncode: return {**res, 'end': 'link', 'why': (x.stdout + x.stderr)[-200:]}
        x = run('python3', f'{K}/checked/shapes.py', d)
        if x.returncode: return {**res, 'end': 'shapes', 'why': (x.stdout + x.stderr)[-200:]}
        x = run('python3', f'{K}/checked/skeleton.py', d, 'plan'); plan = x.stdout
        if x.returncode: return {**res, 'end': 'plan', 'why': (x.stdout + x.stderr)[-200:]}
        need = [(l.split(': ')[0].strip(), l) for l in plan.split('functions, callees first:')[-1].splitlines() if l.startswith('  ')]
        bad = [l for a, l in need if 'REFUSED' in l]; res['functions'] = len(need)
        libs = {open(f'{K}/checked/library/{a}').readline().split(':', 1)[1].split()[0].split('.')[0] for a in os.listdir(f'{K}/checked/library')}
        # as the plan says
        partly = {x for _, l in need for m in re.finditer('it is given to (.*?) itself', l) for x in m[1].split(', ')}
        mine = [a for a, l in need if (a not in libs or a in partly) and 'REFUSED' not in l]; res['partial'] = sorted(partly)
        for i, a in enumerate(mine): open(f'{d}/hands/f{i}.antt', 'w').write(f'-- by hand: {a}{" partial" if a in partly else ""}\n')
        # put.sh stops where AnTT refuses a file, so its steps are done here one
        # at a time
        x = run('python3', f'{K}/checked/skeleton.py', d, 'order', *[f'{d}/hands/f{i}.antt' for i in range(len(mine))]); o = x.stdout; each = {}
        if x.returncode: return {**res, 'end': 'order', 'why': (x.stdout + x.stderr)[-200:]}
        shutil.rmtree(f'{d}/hands/none', ignore_errors=True)
        for l in o.splitlines():
            file, a, *how = l.split()
            # a dictionary: it gets a file if its clause is its value, as in
            # put.sh
            if file == '-':
                x = run('python3', f'{K}/checked/skeleton.py', d, a, *how); m_ = run('python3', f'{K}/checked/skeleton.py', d, 'module', a).stdout.strip()
                # put.sh stops here too: it is not known whether the dictionary
                # has a value
                if x.returncode in (3, 124) and 'at the step limit' not in ' '.join(x.stdout.split()): each[a] = f'not known, exit {x.returncode}'
                if x.returncode or 'holes: ?' in x.stdout:
                    if os.path.exists(f'{d}/antt/src/{m_}.antt'): os.remove(f'{d}/antt/src/{m_}.antt')
                continue
            # put.sh would call writes.py for this one, for example for the `==`
            # of a type that contains itself; here it gets only a first line,
            # like the others
            if file == '+':
                file = f'{d}/hands/more{len(each)}.antt'; how = [w for w in how if w != 'helper']; open(file, 'w').write(' '.join(['-- by hand:', a, *how]) + '\n')
            x = run('python3', f'{K}/checked/skeleton.py', d, a, *how, 'hand', file)
            if x.returncode: each[a] = 'print: ' + (x.stdout + x.stderr).strip()[-160:]; continue
            path = x.stdout.strip().splitlines()[-1]; mod = os.path.basename(path)[:-5]
            if '/library/' in file:
                # as in put.sh: a hand file refers to a function that is passed
                # as an argument by its plain function, which a print has only
                # after this step
                if '-- ---- a function that is passed on' in open(path).read(): run('python3', f'{K}/checked/clause.py', d, mod)
                os.rename(path, f'{d}/out/{mod}.print'); h_ = run(f'{MADE}/tools/hand', 'put', file, f'{d}/out/{mod}.print', path)
                if h_.returncode: each[a] = 'library no place: ' + (h_.stdout + h_.stderr).strip()[-120:]; continue
            y = run('python3', f'{K}/checked/clause.py', d, mod, 'again')
            says = y.stdout; c = open(path).read().count('?clause')
            how_ = f'not known, exit {y.returncode}' if 'ResourceLimit' in says or y.returncode not in (0, 1) else 'no clause' if 'shows no clause' in says else 'too long' if 'too long' in says else 'unfinished' if '`unfinished` is in' in says else f'left {c}' if c else 'refused' if re.search(r'(?m): (?!DependsOn)[A-Z][A-Za-z]+:', says) else 'clause'
            each[a] = ('library ' if '/library/' in file else '') + how_ + (' throws' if '`throws` is in' in says else '')
            if how_ != 'clause': res.setdefault('notes', []).append([a, x.stdout[-700:], says[:700]])
        res['each'] = each; res['refused'] = [b[:300] for b in bad]; res['end'] = 'tried'
        return res
    except Exception as e: return {'program': p, 'name': name, 'end': 'script', 'why': repr(e)[:300]}
    finally: free.put(cpu); shutil.rmtree(f'{d}/cache', ignore_errors=True)
os.makedirs(here, exist_ok=True)
with ThreadPoolExecutor(len(cpus)) as ex, open(f'{here}/clauses.{seed}.jsonl.part', 'w') as out:
    for r in ex.map(one, picks): out.write(json.dumps(r) + '\n'); out.flush()
# so that a run that is stopped leaves the results of the previous one
os.replace(f'{here}/clauses.{seed}.jsonl.part', f'{here}/clauses.{seed}.jsonl')
read(seed)
