#!/usr/bin/env python3
"""For functions of nofib that pass the survey, checks whether AnTT computes the
clause of each function that needs a file. Nothing is handwritten: each hand
file has only its first line.

usage: loop/clauses.py N SEED
       loop/clauses.py @FILE WORD
       loop/clauses.py read SEED

The first form draws N functions by SEED from those that pass;
survey.py has to have run. It runs on CPUS, and the results go to
MADE/loop/clauses.SEED.jsonl. The second form takes the functions of an
earlier result file, and the results go to MADE/loop/clauses.WORD.jsonl.
`read` summarises an earlier run.

For each function that is not a success it prints the results of its parts:
`too long`, `unfinished`, `no clause`, `not known` where AnTT reached a
limit, `print:` where skeleton.py stopped, or REFUSED. A clause that is
computed is not yet a proof.
"""
import json, os, random, re, shutil, subprocess, sys
from collections import Counter
from concurrent.futures import ThreadPoolExecutor
from queue import Queue
K = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); MADE = os.path.realpath(os.environ.get('MADE') or f'{K}/made'); SV = f'{MADE}/survey'; here = f'{MADE}/loop'
def read(seed):
    R = [json.loads(l) for l in open(f'{here}/clauses.{seed}.jsonl')]; c = Counter(); good = 0; own = 0
    for r in R:
        if r['end'] != 'tried': print(r['program'], r['name'], r['end'].upper(), r.get('why', '')[-130:].replace('\n', ' ')); continue
        e = {k: v.replace('library ', '') for k, v in r['each'].items()}
        for v in e.values(): c[v.split(' throws')[0][:30]] += 1
        ok = bool(e) and all(v.startswith('clause') for v in e.values()) and not r['refused']; good += ok; own += bool(e) and list(e.values())[-1].startswith('clause')
        if not ok: print(r['program'], r['name'], {k: v[:170] for k, v in e.items() if not v.startswith('clause')}, [x[:200] for x in r['refused']])
    print(dict(c)); print(len(R), 'functions; every part has a clause:', good, '; the function itself has one:', own)
if len(sys.argv) != 3: sys.exit(__doc__)
if sys.argv[1] == 'read': read(sys.argv[2]); sys.exit()
seed, cpus = sys.argv[2], (os.environ.get('CPUS') or '0').split(',')
rows = [l.rstrip('\n').split('\t') for l in open(f'{SV}/facts')]
good = [r for r in rows if not r[3] and not r[4]]
if sys.argv[1][0] == '@': earlier = [json.loads(l) for l in open(sys.argv[1][1:])]; picks = [[r['program'], r['name'], r.get('kind', '')] for r in earlier]
else: random.seed(int(seed)); picks = random.sample(good, int(sys.argv[1]))
free = Queue(); [free.put(c) for c in cpus]
print(len(rows), 'functions', len(good), 'pass', flush=True)
def one(r):
    p, name, kind = r[:3]; cpu = free.get(); d = f'{here}/clauses/{seed}-{picks.index(r)}'
    try:
        env = {**os.environ, 'CPUS': cpu}; run = lambda *c: subprocess.run([f'{K}/checked/on', '-T', '300', *c], capture_output=True, text=True, env=env)
        shutil.rmtree(d, ignore_errors=True); src = f'{SV}/{p.replace("/", "_")}'; main = open(f'{src}/main').read()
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
        mine = [a for a, l in need if a not in libs and 'REFUSED' not in l]
        for i, a in enumerate(mine): open(f'{d}/hands/f{i}.antt', 'w').write(f'-- by hand: {a}\n')
        # put.sh stops at the first file with a hole, so its steps are run one
        # by one here
        x = run('python3', f'{K}/checked/skeleton.py', d, 'order', *[f'{d}/hands/f{i}.antt' for i in range(len(mine))]); o = x.stdout; each = {}
        if x.returncode: return {**res, 'end': 'order', 'why': (x.stdout + x.stderr)[-200:]}
        shutil.rmtree(f'{d}/hands/none', ignore_errors=True)
        for l in o.splitlines():
            file, a, *how = l.split()
            # a dictionary: it gets a file if its clause is its value, as in
            # put.sh
            if file == '-':
                x = run('python3', f'{K}/checked/skeleton.py', d, a, *how); m_ = run('python3', f'{K}/checked/skeleton.py', d, 'module', a).stdout.strip()
                if x.returncode or 'holes: ?' in x.stdout:
                    if os.path.exists(f'{d}/antt/src/{m_}.antt'): os.remove(f'{d}/antt/src/{m_}.antt')
                continue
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
with ThreadPoolExecutor(len(cpus)) as ex, open(f'{here}/clauses.{seed}.jsonl', 'w') as out:
    for r in ex.map(one, picks): out.write(json.dumps(r) + '\n'); out.flush()
read(seed)
