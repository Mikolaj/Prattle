#!/usr/bin/env python3
"""The standing test: runs the loop without proofs over the programs of
programs/programs.py. It is meant to run after Prattle was rebuilt, for
example for a new GHC.

usage: standing.py [WORD ...] | accept | names

  WORD ...  runs only the programs with one of these names; a WORD that is
            not a name stands for all programs whose file name contains it
  accept    makes the last results of each program the record, which is
            standing.json beside this file
  names     prints the names of the programs, a line for each

EFFORT in the environment, by default 3000, is the maximal number of
arguments that are tried for each function.

For each function it prints `closed`, `weaker`, `different`, or `refused` and
by what. Then it prints the refusals counted by reason, what differs from the
record, and the time.

The exit status is 1 if a function is `different`, or if one that is `closed`
in the record is not `closed` now. The work is split over CPUS, by default
those of `checked/on`.

The last results of each program are in LOOP/results/PROGRAM.json, and its
project in LOOP/standing/PROGRAM. If two runs cover the same program, the
second waits until the first has finished.
"""
import fcntl, json, multiprocessing, os, re, sys, time
from place import LOOP, cpus, here
from noproof import loop, short
sys.path.insert(0, f'{here}/programs')
from programs import STANDING

RECORD = f'{here}/standing.json'

def name(file): return os.path.basename(file)[:-3]

def results():
    "the last results of each program"
    of = lambda f: f'{LOOP}/results/{name(f)}.json'; return {f: json.load(open(of(f))) for f, *_ in STANDING if os.path.exists(of(f))}

def reason(text):
    """a refusal without the names that occur in it"""
    by, _, why = text.partition(': '); why = re.sub(r'^\S+-is: |^\S*\.(antt|hs|core):[\d:]+ ', '', why)
    return f'{by}: {re.sub(r"`[^`]*`|\S*`\S+", "..", why)[:110]}' if by != 'printer' else f'{by}: {re.sub(r"\d+", "n", why)[:110]}'

def closed(file, n):
    """whether it is `closed` in the record"""
    return os.path.exists(RECORD) and json.load(open(RECORD)).get(file, {}).get('res', {}).get(n, [''])[0] == 'closed'

def called(base, n, names):
    """the function, and those of the requested functions that it calls: a
    callee that is requested has a file and appears in the clause as a call
    """
    calls = json.load(open(f'{base}/build/linked.json'))['calls']; todo, seen = ['z`' + n], []
    while todo:
        if (x := todo.pop()) not in seen: seen.append(x); todo += calls.get(x, [])
    return [n] + [m for m in names if m != n and 'z`' + m in seen]

def on_one(cpu): os.environ['CPUS'] = cpu.get()

def part(job):
    k, file, names, opts, effort, where = job; t = time.time(); to = f'{LOOP}/{where}/{os.path.basename(file)[:-3]}{f"-{k}" if k else ""}'
    try:
        res = loop(to, f'{here}/{file}', '2', effort, names, opts)
        # a callee may be in another part, and is then not requested together
        # with its caller. Also, what is linked beside a function can make it
        # lose its clause: a library function that is then used at two types has
        # no entry in the table
        for n in names:
            if len(names) > 1 and (res[n][0] in ('refused', 'weaker') and closed(file, n) or res[n][0] == 'refused' and 'shows no clause' in res[n][1]):
                again = loop(f'{to}-{n}', f'{here}/{file}', '2', effort, called(to, n, next((ns for f, ns, _ in STANDING if f == file), names)), opts)[n]
                res[n] = ('closed', f'alone: {again[1]}; beside the others {res[n][0]}, ' + res[n][1]) if again[0] == 'closed' else again if res[n][0] == 'refused' or again[0] == 'different' else res[n]
    # a fault of these scripts is reported as one
    except Exception as e: res = {n: ('refused', f'the loop: {type(e).__name__}: {short(str(e))}') for n in names}
    return file, res, time.time() - t

def standing(rows=STANDING, effort=3000, where='standing', log=print, size=8):
    """runs a program in parts of at most `size` functions, on one CPU as
    on several. What is requested beside a function decides which other
    functions have a file, so a program in one part has other verdicts than
    one in several parts, and the comparison with the record would mean
    nothing
    """
    cs = cpus(); order = [f for f, *_ in rows]; out = {f: dict(res={}, seconds=0) for f in order}; names = {f: ns for f, ns, _ in rows}
    jobs = [(i // size, f, ns[i:i + size], opts, effort, where) for f, ns, opts in rows for i in range(0, len(ns), size)]
    q = multiprocessing.Queue(); [q.put(c) for c in cs]
    with multiprocessing.Pool(len(cs), on_one, (q,)) as pool:
        for f, res, s in pool.imap_unordered(part, sorted(jobs, key=lambda j: -len(j[2])), chunksize=1):
            out[f]['res'].update(res); out[f]['seconds'] += round(s)
            if len(out[f]['res']) < len(names[f]): continue
            out[f]['res'] = {n: out[f]['res'][n] for n in names[f]}; log(f'{f}  [{out[f]["seconds"]} s]')
            for n, (v, why) in out[f]['res'].items(): log(f'  {n}: {v}' + (f': {why}' if why else ''))
            sys.stdout.flush()
    return out

def changed(now, before):
    """the functions whose verdict is not the one in the record, and those of
    them that were `closed` there
    """
    of = lambda o: {(f, n): v[0] for f, p in o.items() for n, v in p['res'].items()}; a, b = of(now), of(before)
    ks = [k for k in a if k in b and a[k] != b[k]]; new = [k for k in a if k not in b]; gone = [k for k in b if k not in a and k[0] in now]
    say = [f'{f} {n}: {b[f, n]} in the record, now {a[f, n]}' for f, n in ks] + ([f'{len(new)} functions are not in the record'] if new else []) + [f'{f} {n}: in the record, not run' for f, n in gone]
    return say, [k for k in ks if b[k] == 'closed'] + gone

if __name__ == '__main__':
    if sys.argv[1:] == ['accept']: json.dump(results(), open(RECORD, 'w'), indent=1); sys.exit()
    if sys.argv[1:] == ['names']: print(*[name(f) for f, *_ in STANDING], sep='\n'); sys.exit()
    began = time.time(); names = {name(f) for f, *_ in STANDING}; rows = [r for r in STANDING if not sys.argv[1:] or any(w == name(r[0]) if w in names else w in r[0] for w in sys.argv[1:])]
    if not rows: sys.exit('no program of this name in programs/programs.py')
    os.makedirs(f'{LOOP}/results', exist_ok=True); locks = [open(f'{LOOP}/results/{n}.lock', 'w') for n in sorted(name(r[0]) for r in rows)]
    for l in locks: fcntl.flock(l, fcntl.LOCK_EX)
    out = standing(rows, int(os.environ.get('EFFORT', 3000))); count = {}; kinds = {}
    for p in out.values():
        for v, why in p['res'].values():
            kinds[v] = kinds.get(v, 0) + 1; r = f'{v}: {reason(why) if v == "refused" else ""}'
            if v != 'closed': count[r] = count.get(r, 0) + 1
    print('\n' + ', '.join(f'{k} {n}' for k, n in sorted(kinds.items())), 'of', sum(kinds.values()), 'functions in', len(out), 'programs')
    for k, n in sorted(count.items(), key=lambda x: -x[1]): print(f'{n:4} {k}')
    say, lost = changed(out, json.load(open(RECORD)) if os.path.exists(RECORD) else {}); print('\n'.join(['against the record: ' + ('the same verdicts' if not say else '')] + say))
    for f, p in out.items(): json.dump(p, open(f'{LOOP}/results/{name(f)}.json', 'w'), indent=1)
    print(f'{time.time() - began:.0f} s on CPUs {",".join(cpus())}'); sys.exit(kinds.get('different', 0) > 0 or bool(lost))
