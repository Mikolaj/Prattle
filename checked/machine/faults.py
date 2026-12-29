"""usage: faults.py [NUMBER..]

Plants faults in Machine.hs and Int64.hs, one at a time, and prints which of
them the comparison of states.sh notices. Run states.sh first; it has to find
no difference without a fault. NUMBER: only these faults.

There is one fault for each clause that returns `Broken`, which then returns
a number, and there are the handwritten ones below, at least one for each
function.
"""
import os, re, subprocess, sys, collections
H = os.path.dirname(os.path.abspath(__file__)); W = (os.environ.get('MADE') or H + '/../../made') + '/machine'; src = {f: open(f'{H}/{f}.hs').read() for f in ('Core', 'Machine', 'Int64')}
faults = []
at = ''
for l in src['Machine'].split('run ::')[0].splitlines():
    if re.match(r'\w+ ::', l): at = l.split()[0]
    if l.endswith(' = Broken'): faults.append((at, 'Machine', l, l[:-6] + 'Ready (Number 0)'))
M = lambda at, a, b: faults.append((at, 'Machine', a, b)); I = lambda at, a, b: faults.append((at, 'Int64', a, b))
M('find', 'find No_def i = Beyond i', 'find No_def i = Beyond (i + 1)'); M('find', '0 = Here e', '0 = Beyond 0'); M('find', 'find defs (i - 1)', 'find defs i')
M('look', 'look (_ :> t) 0 = t', 'look (_ :> _) 0 = Broken'); M('look', 'look env (i - 1)', 'look env i'); M('look', 'Here e -> Delayed (Knot env defs) e', 'Here e -> Delayed env e')
M('look', 'Beyond j -> look env j', 'Beyond _ -> look env i')
M('append', 'append env Empty = env', 'append _ Empty = Empty'); M('append', 'append env fields :> t', 'append env fields'); M('append', 'append env (Knot fields _) = append env fields', 'append env (Knot fields ds) = Knot (append env fields) ds')
M('apply', 'Delayed (env :> t) body', 'Delayed env body'); M('apply', '(Built k (fields :> t))', '(Built k (Empty :> t))')
M('choose', 'choose env _ (Other e _) = Delayed env e', 'choose _ _ (Other e _) = Delayed Empty e'); M('choose', 'if k == j', 'if k >= j'); M('choose', 'Delayed (append env fields) e', 'Delayed env e')
M('choose', 'if n == m then', 'if n >= m then'); M('choose', 'z == toInteger m', 'abs z == toInteger m'); M('choose', 'else choose env (Built k fields) alts', 'else Broken')
M('truth', 'truth False = Built 0', 'truth False = Built 1'); M('truth', 'truth True = Built 1', 'truth True = Built 0')
M('calculate', 'calculate Add m n = Ready (Number (m + n))', 'calculate Add m n = Ready (Number ((m + n) `rem` 18446744073709551616))'); M('calculate', 'if m < n then Broken', 'if m <= n then Broken')
M('calculate', '(Number (m * n))', '(Number (m + n))'); M('calculate', 'Number (m `quot` n)', 'Number (m `rem` n)'); M('calculate', 'calculate Rem m n = if n == 0', 'calculate Rem m n = if n <= 1'); M('calculate', 'truth (m == n)', 'truth (m <= n)'); M('calculate', 'truth (m < n)', 'truth (m <= n)')
M('calculate_int', 'wrap_int (x + y)', '(x + y)'); M('calculate_int', 'wrap_int (x - y)', '(x - y)'); M('calculate_int', 'wrap_int (x * y)', '(x * y)')
M('calculate_int', 'calculate_int Eq x y = Ready (truth (x == y))', 'calculate_int Eq x y = Ready (truth (abs x == abs y))'); M('calculate_int', 'calculate_int Lt x y = Ready (truth (x < y))', 'calculate_int Lt x y = Ready (truth (y < x))')
M('calculate_whole', 'Exact (x + y)', 'Exact (wrap_int (x + y))'); M('calculate_whole', 'Exact (x - y)', 'Exact (y - x)'); M('calculate_whole', 'Exact (x * y)', 'Exact (wrap_int (x * y))'); M('calculate_whole', 'x `quot` y', 'x `div` y'); M('calculate_whole', 'x `rem` y', 'x `mod` y')
M('calculate_whole', 'floor_quot x y', 'x `quot` y'); M('calculate_whole', 'floor_rem x y', 'x `rem` y'); M('calculate_whole', 'calculate_whole Eq x y = Ready (truth (x == y))', 'calculate_whole Eq x y = Ready (truth (wrap_int x == wrap_int y))'); M('calculate_whole', 'calculate_whole Lt x y = Ready (truth (x < y))', 'calculate_whole Lt x y = Ready (truth (x <= y))')
M('compute', 'compute o (Number m) (Number n) = calculate o m n', 'compute o (Number m) (Number n) = calculate o n m'); M('compute', 'Number (word_of z)', 'Number (magnitude z)'); M('compute', '(wrap_int (toInteger n))', '(toInteger n)')
M('compute', 'compute o (Integer x) (Integer y) = calculate_int o x y', 'compute o (Integer x) (Integer y) = calculate_whole o x y'); M('compute', 'if z < 0 then Broken', 'if z <= 0 then Broken'); M('compute', 'compute Add (Integer _) (Exact z) = Ready (Integer (wrap_int z))', 'compute Add (Integer _) (Exact z) = Ready (Integer z)')
M('compute', 'compute Add (Exact _) (Number n) = Ready (Exact (toInteger n))', 'compute Add (Exact _) (Number n) = Ready (Exact (wrap_int (toInteger n)))'); M('compute', 'compute Add (Exact _) (Integer z) = Ready (Exact z)', 'compute Add (Exact x) (Integer z) = Ready (Exact (x + z))'); M('compute', 'compute o (Exact x) (Exact y) = calculate_whole o x y', 'compute o (Exact x) (Exact y) = calculate_whole o y x')
for w, x, y in (('Band', 'bit_and m n', 'bit_or m n'), ('Bor', 'bit_or m n', 'bit_xor m n'), ('Bxor', 'bit_xor m n', 'bit_or m n'), ('Power', 'to_the m n', 'to_the n m')): M('calculate', f'calculate {w} m n = Ready (Number ({x}))', f'calculate {w} m n = Ready (Number ({y}))')
I('bit_and', '(m `rem` 2) * (n `rem` 2)', 'm `rem` 2'); I('bit_or', 'then n `rem` 2 else 1', 'then n `rem` 2 else 0'); I('bit_xor', '(m `rem` 2 + n `rem` 2) `rem` 2', 'm `rem` 2 + n `rem` 2'); I('to_the', 'then 1 else', 'then m else')
M('give', 'apply v t `At` rest', 'apply v t `At` Argument t rest'); M('give', 'choose (env :> Ready v) v alts', 'choose env v alts'); M('give', 'Delayed env e `At` Operate o v rest', 'Delayed Empty e `At` Operate o v rest'); M('give', 'compute o u v', 'compute o v u'); M('give', 'give v Halt = Ready v `At` Halt', 'give _ Halt = Broken `At` Halt')
M('enter', 'look env i `At` rest', 'look env (i + 1) `At` rest'); M('enter', 'Delayed Empty (program name)', 'Delayed env (program name)'); faults[-1] = ('enter', 'Machine', 'enter program _ (Top name) rest = Delayed Empty', 'enter program env (Top name) rest = Delayed env')
M('enter', 'Ready (Number n) `At` rest', 'Ready (Integer (toInteger n)) `At` rest'); M('enter', 'enter _ _ (Lit_int z) rest = Ready (Integer z)', 'enter _ _ (Lit_int z) rest = Ready (Exact z)'); M('enter', 'enter _ _ (Lit_whole z) rest = Ready (Exact z)', 'enter _ _ (Lit_whole z) rest = Ready (Integer z)')
M('enter', 'Ready (Built k Empty)', 'Ready (Built (k + 1) Empty)'); M('enter', 'enter _ env (Lam e) rest = Ready (Closure env e)', 'enter _ _ (Lam e) rest = Ready (Closure Empty e)'); M('enter', 'Argument (Delayed env a) rest', 'Argument (Delayed Empty a) rest')
M('enter', 'Delayed (env :> Delayed env a) e', 'Delayed (env :> Delayed Empty a) e'); M('enter', 'Delayed (Knot env defs) e `At` rest', 'Delayed (Knot Empty defs) e `At` rest'); M('enter', 'Select env alts rest\nenter', 'Select Empty alts rest\nenter'); M('enter', 'Operand o env b rest', 'Operand o Empty b rest'); M('enter', 'enter _ _ Raise rest = Broken `At` rest', 'enter _ _ Raise _ = Broken `At` Halt')
M('step', 'step _ (Broken `At` rest) = Broken `At` rest', 'step _ (Broken `At` _) = Broken `At` Halt'); M('steps', 'steps _ 0 s = s', 'steps program 0 s = step program s')
I('wrap_int', 'bits < 9223372036854775808', 'bits <= 9223372036854775808'); I('wrap_int', 'toInteger bits - 18446744073709551616', 'toInteger bits - 18446744073709551615'); I('word_of', 'word_of z = modulo z 18446744073709551616', 'word_of z = magnitude z')
I('floor_quot', 'else floor_div (negate x) (magnitude y)', 'else floor_div x (magnitude y)'); I('floor_rem', 'else negate (toInteger (modulo (negate x) (magnitude y)))', 'else toInteger (modulo (negate x) (magnitude y))'); I('floor_div', 'z `div` toInteger n', 'z `quot` toInteger n'); I('modulo', 'z `mod` toInteger n', '(z + 1) `mod` toInteger n'); I('magnitude', 'fromInteger (abs z)', 'fromInteger (abs z + 1)')
os.makedirs(W + '/faulty', exist_ok=True); seen = collections.Counter(); all_ = collections.Counter()
if 'the same' not in subprocess.run([H + '/states.sh', 'agree'], capture_output=True, text=True).stdout: sys.exit('STOP: without a fault the states are not the same, or there are none: run states.sh first')
def said(f, a, b):
    """The outcome for a machine with this change. The fault is noticed only if
    a state differs, or if the run exceeds the memory that is enough without
    the change; a run that ends in another way has shown nothing.
    """
    assert src[f].count(a) == 1, (a, src[f].count(a))
    for g, s in src.items(): open(f'{W}/faulty/{g}.hs', 'w').write(s.replace(a, b) if g == f else s)
    r = subprocess.run([H + '/states.sh', 'agree'], env=os.environ | {'MACHINE': W + '/faulty'}, capture_output=True, text=True); r = r.stdout + r.stderr
    for words, what in ('does not compile', 'DOES NOT COMPILE'), ('the same', 'NOT NOTICED'), (' differ: |EOF on ', ''), ('out of memory|[Hh]eap (overflow|exhausted)|[Ss]tack overflow', 'stopped by the memory limit'):
        if re.search(words, r): return what
    return 'NOT NOTICED, the run ends before a state differs'
if not sys.argv[1:] and not said('Machine', 'find defs (i - 1)', 'error "planted"').startswith('NOT NOTICED, '): print('a run that dies: TAKEN FOR NOTICED'); all_['a run that dies'] = 1
for i, (at, f, a, b) in enumerate(faults):
    if sys.argv[1:] and str(i) not in sys.argv[1:]: continue
    what = said(f, a, b); all_[at] += 1; seen[at] += what in ('', 'stopped by the memory limit')
    if what: print(i, at, f'{what}:', b, flush=True)
# the program of the last fault
if os.path.exists(o := f'{W}/faulty.states'): os.remove(o)
print(sum(seen.values()), 'of', sum(all_.values()), 'noticed:', ', '.join(f'{k} {seen[k]}/{n}' for k, n in all_.items()))
sys.exit(seen != all_)
