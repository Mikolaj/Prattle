"""usage: checked/spec.py STEP ROW FILE ; the steps of the matrix of tests that
use the properties of a program: STEP is `property`, `changed`, `wrong`
or `allowed`. It runs properties.sh for each module of properties that is
about the program (properties/of.sh). For each cell it prints `STEP ROW.NAME
passed|failed|none WHY`, and in a fifth field why a failure is expected, if a
mark in the module says it.
"""
import os, re, subprocess, sys
H = os.path.dirname(os.path.abspath(__file__)); step, row, file = sys.argv[1:]; m = os.path.basename(file)[:-3]
of = dict(l.split() for l in open(f'{H}/properties/of.sh') if re.fullmatch(r'\w+ \w+\n', l)); specs = [b for b in sorted(f[:-8] for f in os.listdir(f'{H}/properties') if f.endswith('Props.hs')) if of.get(b, b) == m]
# for the others properties.sh would report that nothing was run
if step == 'allowed': specs = [b for b in specs if os.path.exists(f'{H}/properties/allowed/{b}.txt')]
words = {'property': [], 'wrong': ['wrong'], 'changed': ['others'], 'allowed': ['allowed']}[step]; out = []
if specs and os.path.dirname(os.path.abspath(file)) == f'{H}/programs':
    made = os.environ.get('MADE') or f'{H}/../made'
    r = subprocess.run([f'{H}/properties.sh', *words, *specs], capture_output=True, text=True, errors='replace', env={**os.environ, 'ROWS': '1', 'PROPERTIES_OUT': f'{made}/matrix/{row}/{step}'}); print(r.stderr[-2000:], file=sys.stderr)
    if r.returncode: print(r.stdout[-2000:]); sys.exit(f'STOP: properties.sh {" ".join(words + specs)} ends with {r.returncode}')
    for k, n, *said in (l.split('\t') for l in r.stdout.splitlines() if l.count('\t') > 2):
        # a method of a class has no separate cell
        if step == 'changed' and said[1].startswith('NOT TRIED, it is a method of a class'): print(f'no cell: {n}: {said[1]}', file=sys.stderr); continue
        if k == step and not n.endswith('.none'): out.append((n.split('.', 1)[1], *said))
def counted(v, why):
    """The words for a pass, which begin with the number of what was compared:
    the number of tests, the smallest over the types, or of properties.
    """
    if v != 'passed' or re.match(r'\d', why): return why
    if why.startswith('noticed by '): return f'{len(why.split()) - 2} notice it: {why[11:]}'
    return f'{min(map(int, re.findall(r"(\d+) tests", why)), default=0)} tests: {why}'
for n, v, why, *more in out: print(step, f'{row}.{n}', v, counted(v, why), *more, sep='\t')
print('end', step, row, len(out), sep='\t')
