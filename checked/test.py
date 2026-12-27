"""usage: test.py MODULE

Links tests/MODULE.hs and runs its closed bindings t_.. :: [Int] on the
machine, by name and with sharing, and in GHC at -O0. A binding whose names
cannot be linked is left out and reported.

For a binding each_.. each element is compared separately: a number, `raise`,
or `endless`, which says only that both sides gave it up, so it counts as
given up.

For a binding none_.. GHC only gives the number of elements, since it
guarantees nothing about them and its program may die: on the machine each
has to be `raise`.

A binding that has to be refused has a line `-- refused NAME..: WORDS` in its
module, and the linker's message has to have these words: another refusal, or
a linker that died, is DIFFERENT.

GHC runs them at -O1 too. If the result differs from that at -O0, a line says
so; this is no failure, since the order of evaluation can differ.
"""
import os, re, subprocess, sys
from ask import *
M = sys.argv[1]; D = f'{MADE}/tests/{M}'; GHC = (os.environ.get('GHC_TREE') or H + '/../../ghc') + '/_build/stage1/bin/ghc'
F = f'{H}/tests/{M}.hs' if os.path.exists(f'{H}/tests/{M}.hs') else f'{MADE}/tests/{M}.hs'
text = open(F).read(); names = sorted(set(re.findall(r'\b(?:t_\w+|each_\w+|none_\w+|ds)\b', re.sub(r'(?m)^--.*', '', text)))); os.makedirs(D + '/ghc', exist_ok=True)
# the bindings that have to be refused, each with the words of the message
why = {t: w for ts, w in re.findall(r'(?m)^-- refused ([^:]+): (.+)$', text) for t in ts.split()}
if gone := [t for t in why if t not in names]: sys.exit(f'STOP: {F} has a line `-- refused` for {" ".join(gone)}, which it does not define')
I = f'-i{os.path.dirname(F)}:{H}/../trusted:{H}'; os.environ['FLAGS'] = I
if subprocess.run([H + '/core.sh', D, F]).returncode: sys.exit(1)
linked = []
for t in names:
    r = subprocess.run([H + '/../trusted/link.sh', '--quiet', D, M, t], capture_output=True, text=True)
    if r.returncode: print('REFUSED', t, r.stderr.strip()[:int(os.environ.get('WIDTH', 420))])
    else: linked.append(t)
    if r.returncode not in (0, 1): sys.exit(f'STOP: the linker ended with {r.returncode} at {t}, which says nothing about it: {r.stderr.strip()[-200:]}')
    if (r.returncode != 0) != (t in why) or r.returncode and why[t] not in r.stderr:
        print('DIFFERENT', t, f'the linker ended with {r.returncode}', '| expected', f'refused: {why[t]}' if t in why else 'linked')
subprocess.run([H + '/../trusted/link.sh', D, M, *linked], check=True, stdout=open(D + '/link', 'w'))
main = 'import Control.Exception\nimport System.IO\nimport System.Timeout\nimport ' + M + '\nr :: String -> [Int] -> IO ()\nr n x = do { v <- try (evaluate (sum (map (`seq` 0) x) `seq` x)); putStrLn (n ++ " " ++ either (\\e -> const "raise" (e :: SomeException)) show v) }\ne :: String -> [Int] -> IO ()\ne n x = do { v <- mapM (\\y -> try (timeout ' + str(round(30000 * float(os.environ.get('SLOW') or 1))) + ' (evaluate y))) x; putStrLn (n ++ " " ++ unwords (map (either (\\z -> const "raise" (z :: SomeException)) (maybe "endless" show)) v)) }\np :: String -> [Int] -> IO ()\np n x = putStrLn (n ++ concatMap (const " raise") x)\nmain :: IO ()\nmain = do\n  hSetBuffering stdout LineBuffering\n' + ''.join(f'  {"e" if t[:5] == "each_" else "p" if t[:5] == "none_" else "r"} "{t}" {t}\n' for t in linked)
open(D + '/ghc/Main.hs', 'w').write(main)
def ghc(o):
    out = f'{D}/ghc{o}'; os.makedirs(out, exist_ok=True)
    subprocess.run([H + '/on', GHC, o, '-fno-omit-yields', '-w', '-v0', '-XGHC2024', '-package-env', '-', '-clear-package-db', '-global-package-db', I, '-outputdir', out, '-o', out + '/main', D + '/ghc/Main.hs'], check=True)
    r = subprocess.run([H + '/on', out + '/main'], capture_output=True, text=True); said = [(l + ' ').split(' ', 1) for l in r.stdout.splitlines()]
    if r.returncode or [n for n, _ in said] != linked: sys.exit(f"STOP: GHC's program at {o} ended with {r.returncode} behind {said[-1][0] if said else 'nothing'}: {r.stderr.strip()[:200]}")
    return dict(said)
want, also = ({n: v.strip() for n, v in ghc(o).items()} for o in ('-O0', '-O1'))
def parts(t, n):
    """The first n elements of the list t, each as an expression, and an
    expression that has a value if the list ends there.
    """
    out = []; e = top('z`' + t)
    for _ in range(n): out.append(f'(case {e} (alt 1 (var 1) no_alt))'); e = f'(case {e} (alt 1 (var 0) no_alt))'
    return out + [f'(case {e} (alt 0 (con 0) no_alt))']
def number(v): return 'endless' if v is None else v if isinstance(v, str) else str(v[1][0])
# `given_up` counts runs that reach the step limit: of a list by name, which is
# compared with nothing, and of an element, which passes only if GHC gave it up
# too
program = D + '/antt/src/Program.antt'; elements = 0; most = 0; bad = set(); given_up = 0
single = [t for t in linked if t[:5] in ('each_', 'none_')]; whole = [t for t in linked if t not in single]
for need in (False, True):
    how = 'need' if need else 'name'
    for t, (v, n) in zip(whole, run(program, [top('z`' + t) for t in whole], need, 20_000_000 if need else 1_000_000)):
        most = max(most, n)
        given_up += v is None
        if v not in ('raise', 'stuck', None): v = '[' + ','.join(str(x[1][0]) for x in aslist(v)) + ']'
        if v != want[t] and not (v is None and not need): bad.add(t); print('DIFFERENT', t, how, str(v)[:160], '| GHC', want[t][:160])
    ys = {t: want[t].split() for t in single}; asked = [(t, e) for t in single for e in parts(t, len(ys[t]))]; got = {t: [] for t in single}
    for (t, _), (v, n) in zip(asked, run(program, [e for _, e in asked], need, 1_000_000)): got[t].append((v, n))
    for t in single:
        *vs, (end, _) = got[t]; xs = [number(v) for v, _ in vs]; most = max([most] + [n for v, n in vs if v is not None]); elements += len(xs); given_up += sum(v is None for v, _ in vs)
        wrong = [i for i, (x, y) in enumerate(zip(xs, ys[t])) if x != y]
        if wrong: bad.add(t); print('DIFFERENT', t, how, len(wrong), 'of', len(xs), 'elements:', *[f'{i}: {xs[i]} | GHC {ys[t][i]}' for i in wrong[:4]])
        if end != (0, []): bad.add(t); print('DIFFERENT', t, how, 'the length of the list is not the', len(xs), 'of GHC')
same = len(linked) - len(bad)
for t in linked:
    if also[t] != want[t]: print('GHC AT -O1 OTHERWISE', t, *[f'{i}: {x} | -O0 {y}' for i, (x, y) in enumerate(zip(also[t].split(), want[t].split())) if x != y][:4])
print(f"{M}: {len(names)} tests, {same} the same, {len(names) - len(linked)} refused, {given_up} given up, {elements // 2} elements one by one; {sum(l.startswith('program ') for l in open(program))} definitions, at most {most} steps")
