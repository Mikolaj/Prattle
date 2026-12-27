"""usage: checked/reached.py

Checks whether each cut of trusted/cuts.core and each operation of
trusted/primitives.rows, except those that the printer replaces, occurs
in a program that the step `run` of the matrix has linked for some row of
tests/codes.list. It reads what that step left in MADE/matrix. If a cut or an
operation occurs in none, no run would notice that its meaning is wrong. If
it occurs, that does not show that a call reaches it. The last line has the
number of those that no row reaches, with a mark of their names.
"""
import glob, os, subprocess, sys
from ask import *
# with the module in the form that the linker writes, so that a function of the
# same name in another module does not count
short = lambda n: n.strip('`').removeprefix('GHC.Internal.').replace('.', '_').replace(':', '`', 1)
lines = lambda f: [l for l in open(f) if l.strip() and not l.startswith(('--', ' '))]
cuts, prims = [l.split(' = ', 1)[0] for l in lines(f'{H}/../trusted/cuts.core')], [n for l in lines(f'{H}/../trusted/primitives.rows') if not l.startswith('printer |') for n in l.split(' | ')[1].split()]; there, rows = set(), 0
# for each file the last line of codes.list that has it, as in the test program;
# MADE may still have the folder of a row that no longer exists
row_of = {}
for of, prefix, _, files in (l.rstrip('\n').split(' | ') for l in open(f'{H}/../tests/codes.list') if l.strip() and l[0] != '#'):
    here = '' if prefix == '-' else prefix
    if files.startswith('= '): row_of.update({f'{prefix}{x}': f'{prefix}{x}' for x in subprocess.run(files[2:], shell=True, cwd=f'{H}/..', capture_output=True, text=True, check=True).stdout.split()}); continue
    row_of.update({f: None if of == 'none' else here + os.path.splitext(os.path.basename(f))[0] for p in files.split() for f in glob.glob(p.replace('$MADE', MADE), root_dir=f'{H}/..')})
for f in (f'{MADE}/matrix/{r}/run/linked' for r in set(row_of.values()) - {None}):
    if os.path.exists(f): rows += 1; there |= set(open(f).read().split())
if rows < 100: sys.exit(f'STOP: `run` left the programs of only {rows} rows, too few for this check: run that step first')
cuts = [short(n) for n in cuts]; prims = [f'Prim`{n}' for n in prims]; lost = [n for n in cuts + prims if n not in there]
if lost: print('in no program: ' + ' '.join(lost))
print(f'{marked(lost)} not reached, of {len(cuts)} cuts and {len(prims)} primitive operations; {rows} rows')
