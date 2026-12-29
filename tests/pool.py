"""usage: tests/pool.py [WORD..] ; checks that the steps `take`, `run`, `ok`,
`proof` and `allowed` report a gap in what they rest on. This is the kept
answers of GHC (MADE/matrix/ROW/pool.json), the answers of the machine, a
handwritten value after a call, a printed module, or a handwritten statement.

Each gap is made in a separate folder, MADE/plants/pool, one at a time,
and the verdict has to contain the words for it. Without a gap the row
passes. With WORDS only the gaps are made that have one of them in their
names.
"""
import fcntl, json, os, re, shutil, subprocess, sys
kit = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); MADE = os.path.realpath(os.environ.get('MADE') or f'{kit}/made'); d = f'{MADE}/plants/pool'; bad = asked = 0
# what GHC gives for four rows over the unchanged texts. It is not in MADE
# itself: there `run` would remove for a while what `ok` and the check `reached`
# read, and these may run at the same time
KEPT = f'{MADE}/plants/answers'
LIFT, LISTS = ('Lift', 'checked/programs/Lift.hs'), ('tests/Literals', 'checked/tests/Literals.hs'); PY = sys.executable
def links(to):
    """makes a MADE of links to what the steps need, by name, since other
    commands put files beside these. The generator is copied, since it is
    compiled again where a gap has another kit
    """
    shutil.rmtree(to, ignore_errors=True); os.makedirs(f'{to}/matrix')
    for x in 'check.out', 'harness', 'hi', 'library', 'library.list', 'plugin', 'primitives.core', 'programs', 'stamps', 'tools', 'trees', 'zlib': os.symlink(f'{MADE}/{x}', f'{to}/{x}')
    for o in 'cases-O0', 'cases-O1':
        have = f'{MADE if to == KEPT else KEPT}/matrix/{o}'; os.makedirs(have, exist_ok=True)
        with open(f'{have}/lock', 'w') as l: fcntl.flock(l, fcntl.LOCK_EX); shutil.copytree(have, f'{to}/matrix/{o}')
links(KEPT)
# answers that MADE has are copied; `run` draws those of older texts again, and
# would do so in a gap too, which would then disappear
for r, f in LIFT, LISTS, ('Lists', 'checked/programs/Lists.hs'), ('Steps', 'checked/programs/Steps.hs'):
    os.makedirs(f'{KEPT}/matrix/{r}')
    if os.path.exists(f'{MADE}/matrix/{r}/pool.json'): shutil.copy(f'{MADE}/matrix/{r}/pool.json', f'{KEPT}/matrix/{r}')
    subprocess.run([PY, f'{kit}/checked/run.py', r, f], stdout=subprocess.DEVNULL, cwd=kit, env={**os.environ, 'MADE': KEPT})

def fresh(r=None, change=None):
    """makes a MADE of links, with what GHC gave for the row R after this change"""
    links(d)
    if r:
        os.makedirs(f'{d}/matrix/{r}'); shutil.copy(f'{KEPT}/matrix/{r}/names', f'{d}/matrix/{r}'); p = json.load(open(f'{KEPT}/matrix/{r}/pool.json')); change(p); json.dump(p, open(f'{d}/matrix/{r}/pool.json', 'w'))
def copied(change):
    """makes a copy of the kit without what is generated, for a change of its
    texts
    """
    k = f'{d}/kit'; os.makedirs(k)
    for x in os.listdir(kit):
        if x == 'checked': shutil.copytree(f'{kit}/{x}', f'{k}/{x}', ignore=shutil.ignore_patterns('__pycache__'))
        elif x not in ('made', 'dist-newstyle'): os.symlink(f'{kit}/{x}', f'{k}/{x}')
    change(k); return k
def answers(lines):
    """replaces the machine by one with other answers: (`shared` or `named`,
    number of the question) -> words. What is `beyond` with sharing is so at
    the second try too, which leaves a file `again`; what is `short` is not
    """
    os.remove(f'{d}/tools'); os.makedirs(f'{d}/tools')
    for x in os.listdir(f'{MADE}/tools'):
        if x != 'machine': os.symlink(f'{MADE}/tools/{x}', f'{d}/tools/{x}')
    rules = lambda how: ' '.join(f'NR == {n} {{print $1, $2, "{w}"; next}}' for (h, n), w in lines.items() if h == how)
    again = '{print $1, $2, "beyond"; next}' if ('shared', 'beyond') in {(h, w) for (h, _), w in lines.items()} else ''
    of = lambda rules: f"'{MADE}/tools/machine' \"$@\" | awk '{rules} {{print}}'"
    open(f'{d}/tools/machine', 'w').write(f"#!/bin/sh\ncase \"$1 $3\" in '--shared 20000000') {of(rules('shared') + ' ' + rules('short'))} ;; --shared*) echo >> '{d}/again'; {of(again)} ;; *) {of(rules('named'))} ;; esac\n"); os.chmod(f'{d}/tools/machine', 0o755)
def said(script, *args, k=kit, **env):
    x = subprocess.run([PY, f'{k}/{script}', *args], capture_output=True, text=True, cwd=k, env={**os.environ, 'MADE': d, **env}); return x.stdout + x.stderr[-500:]
def gap(what, want, text):
    global bad, asked
    if sys.argv[1:] and not any(w in what for w in sys.argv[1:]): return
    out = text(); good = want in out.split('\nend\t')[0]; asked += 1; bad += not good; print(f'{what}: ' + ('told' if good else f'NOT AS IT SHOULD BE: {out[:600]}'), flush=True)
def run(row, change, machine=None, **env):
    def text():
        fresh(row[0], change)
        if machine: answers(machine)
        return said('checked/run.py', *row, **env)
    return text

# ---- what GHC gave, for the function `ride`
def drop(p): p['also'] = p['also'][1:]
def written(p): t = next(c for c in p['calls'] if c[2] == 'written'); p['also'] = [c for c in p['also'] if c[:2] != t[:2]]
def none(p): p['also'] = []
def late(p): p['also'][0][4] = 'endless'
def never(p): p['also'] = [[*c[:4], 'endless'] for c in p['also']]
def other(p): p['also'][0][4] = '0/1 7'
def short(p): p['calls'] = [[*c[:4], 'endless'] for c in p['calls']]; p['notes'].append([['ride', 'all'], ['', '']])
def alone(p): p['also'].append(['ride', '77 []', 'drawn', 'Lift.ride', '0/1 0'])
def small(p): p['notes'].append([['ride', 'small'], ['', '']])
def false(p): p['calls'][0][4] = p['also'][0][4] = '0/1 7'
def partly(p): p['calls'][0][2] = 'undefined'
def inside(p): p['calls'][0][4] = p['also'][0][4] = '1/1 closure'
same = lambda p: 0
for what, change, want in [('nothing is changed', same, 'passed'), ('a call that -O1 does not have', drop, '1 without a value at -O1 in time'), ('a written call that -O1 does not have', written, 'nothing from GHC at -O1'),
        ('a name that -O1 does not have', none, 'nothing from GHC at -O1'), ('a call that does not finish at -O1', late, '1 without a value at -O1 in time'), ('no call with a value at -O1', never, 'nothing from GHC at -O1'),
        ('another value at -O1', other, 'GHC at -O1 differs'), ('all calls without a value in GHC', short, 'passed\t0 values'), ('a call that only -O1 has', alone, '1 with a value in time at -O1 alone'),
        ('a function without the edges of numbers', small, 'no edge cases of numbers'), ('another value of GHC', false, 'different with sharing')]: gap(what, want, run(LIFT, change))
gap('what GHC gave under a shorter limit of time', 'passed', run(LIFT, false, SLOW='2'))

# ---- the machine
gap('a throw of the machine only by name', 'weaker: it throws where GHC has a value, at 1 calls with something undefined: Lift.ride', run(LIFT, partly, {('named', 1): 'raise'}))
gap('a function inside a value', '1 with a function inside', run(LIFT, inside, {('shared', 1): '1/1 closure', ('named', 1): '1/1 closure'}))
def alone0(p): partly(p); drop(p)
gap('another value of the machine, at an undefined argument that -O1 has no value for', 'different with sharing', run(LIFT, alone0, {('shared', 1): '0/1 7', ('named', 1): '0/1 7'}))
# `ride` is the first name of its row
def drawn(): cs = [c[2] for c in json.load(open(f'{KEPT}/matrix/Lift/pool.json'))['calls'] if c[0] == 'ride']; return cs.index('drawn') + 1
gap('a drawn call that needs more steps of the machine than it gets at first, as when GHC has a value in time only on a fast computer', 'Lift.ride\tpassed', lambda: run(LIFT, same, {('short', drawn()): 'beyond'})())
def twice(p): p['calls'][0][4] = p['also'][0][4] = 'endless'
gap('a call without a value in GHC, which the machine runs only once', 'not again', lambda: (run(LIFT, twice, {('shared', 1): 'beyond'})(), 'again' if os.path.exists(f'{d}/again') else 'not again')[1])
def two(p): p['also'][1][4] = '0/1 7'
for want in 'no end, within the steps', 'and GHC at -O1 differs': gap(f'two kinds of trouble, {want}', want, run(LIFT, two, {('shared', 1): 'beyond', ('named', 1): 'beyond'}))

# ---- the end of a list, for the constant `each_char`
def shorter(p): k = int(p['ends']['each_char'][1]) - 1; p['ends']['each_char'][1] = str(k); p['also'] = [c for c in p['also'] if c[:2] != ['each_char', str(k)]]
def thrown(p): p['ends']['each_char'][2] = 'raise'
def going(p): p['ends']['each_char'] = ['open', '1', '']
def older(p): del p['ends']; next(c for c in p['calls'] if c[0] == 'each_char')[4] = '0/1 7'
def silent(p): del p['ends']['each_char']; p['also'] = [c for c in p['also'] if c[0] != 'each_char']
def first(p): p['ends']['each_char'] = ['open', '1', '']; p['also'] = [c for c in p['also'] if c[:2] in (['each_char', '0'],) or c[0] != 'each_char']
def bare(p): p['calls'], p['also'] = ([c for c in p[x] if c[0] != 'each_char'] for x in ('calls', 'also')); del p['ends']['each_char']; next(k for k in p['notes'] if k[0] == ['each_char', 'end'])[1][0] = '0'
for what, change, want in [('a list for which -O1 gives nothing', silent, 'each_char\tfailed\tnothing from GHC at -O1'), ('a list without elements for which -O1 gives nothing', bare, 'nothing from GHC at -O1, where -O0 has a value: at 1 calls, as the end of Literals.each_char'),
        ('a list of which -O1 has only the first element', first, 'each_char\tpassed\t'), ('a list that is shorter at -O1', shorter, 'each_char\tfailed\tGHC at -O1 differs: the list ends after'), ('a list that throws at its end at -O1', thrown, 'each_char\tfailed\tGHC at -O1 differs: the list ends after'),
        ('a list whose end -O1 does not reach in time', going, 'each_char\tpassed\t'), ('what GHC gave, without the ends of the lists at -O1', older, 'each_char\tpassed\t')]:
    gap(what, want, run(LISTS, change))

# ---- a list that goes on after the last element that is compared
def program(text, more=lambda k: 0):
    """makes a copy of the kit with a program Small, which `take` has read"""
    fresh(); k = copied(lambda k: (open(f'{k}/checked/programs/Small.hs', 'w').write('module Small where\n' + text), more(k))); said('loop/survey.py', 'row', 'Small', 'checked/programs/Small.hs', k=k); return k
def longer(change=None, machine=None):
    def text():
        k = program('xs :: [Int]\nxs = go 201 where { go :: Int -> [Int]; go 0 = []; go n = n : go (n - 1) }\n'); go = lambda: said('checked/run.py', 'Small', 'checked/programs/Small.hs', k=k); out = go()
        if 'Small.xs\tpassed\t200 values' not in out: return f'NO CASE: {out}'
        if change: at = f'{d}/matrix/Small/pool.json'; p = json.load(open(at)); change(p); json.dump(p, open(at, 'w'))
        if machine: answers(machine)
        return go()
    return text
def question(n):
    """the number of the question about the end of this list, in the row LISTS"""
    at = f'{KEPT}/matrix/{LISTS[0]}'; calls = [c[0] for c in json.load(open(f'{at}/pool.json'))['calls']]; names = [l.split('\t')[0] for l in open(f'{at}/names')]; return sum(calls.count(x) + 1 for x in names[:names.index(n) + 1])
def ended(p): p['ends']['xs'] = ['end', '200', '']
gap('a list that ends at the last compared element, only at -O1', 'GHC at -O1 differs: the list ends after 200', longer(ended)); gap('a list that ends there, only on the machine', 'different: the list of the machine ends after 200', longer(None, {('shared', 201): '0/0', ('named', 201): '0/0'}))
gap('a list whose end the machine does not reach', 'no end, within the steps: the end of Literals.each_char', lambda: run(LISTS, same, {('shared', question('each_char')): 'beyond'})())

# ---- a value written after a call that is not the value of GHC, where the same
# call is also drawn
def value():
    k = program('f :: Bool -> Int\nf b = if b then 4 else 5\n', lambda k: open(f'{k}/checked/inputs/Small.f', 'w').write('True\n= 7\n')); return said('checked/run.py', 'Small', 'checked/programs/Small.hs', k=k)
gap('another value than the one written after the call', 'different from what is written after the call: Small.f True', value)

# ---- a row whose verdicts are more than Python writes at once
def wide():
    """both outputs in one file, as the test program writes them: the line with
    the seconds of each part must be neither inside a verdict nor after the
    last line
    """
    k = program(''.join(f'f{i} :: Bool -> Int\nf{i} b = if b then {i} else 5\n' for i in range(120))); f = f'{d}/both'
    with open(f, 'w') as h: subprocess.run([PY, f'{k}/checked/run.py', 'Small', 'checked/programs/Small.hs'], stdout=h, stderr=h, cwd=k, env={**os.environ, 'MADE': d})
    s = open(f).read(); return f"more than 8192 bytes: {len(s) > 8192}, the last line: {s.splitlines()[-1].split()}: " + next((l for l in s.split('\n') if 'seconds: ' in l), 'no seconds')
gap('the seconds of a row with many verdicts', "more than 8192 bytes: True, the last line: ['end', 'run', 'Small', '120']: seconds: ", wide)

# ---- a module that GHC refuses once, and then accepts again
def again():
    fresh(); f, good = f'{d}/Small.hs', 'module Small where\nf :: Bool -> Int\nf b = if b then 4 else 5\n'; out = []
    for s in good, good + 'g = nothing\n', good: os.makedirs(f'{d}/matrix/Small/wrong/One', exist_ok=True); open(f, 'w').write(s); out.append(said('loop/survey.py', 'row', 'Small', f).split('\nend')[0])
    return out[2] + f'\nthe folder of another step is there: {os.path.exists(f"{d}/matrix/Small/wrong/One")}' if 'f\tpassed' in out[0] and 'printed\tfailed\tGHC: ' in out[1] else 'NO CASE: ' + repr(out)
gap('a module that GHC takes again', 'take\tSmall.f\tpassed', again)
gap('the folder in which another step of the row is at work, while `take` prints the module', 'the folder of another step is there: True', again)
def kept():
    p = 'nofib/imaginary/wheel-sieve1'; fresh(); at = f'{d}/matrix/{p}'; os.makedirs(at); open(f'{at}/pool.json', 'w').write('{}'); open(f'{at}/stamp', 'w').write('older'); out = said('loop/survey.py', 'row', p, p[6:])
    return out + f'\npool.json is there: {os.path.exists(f"{at}/pool.json")}, and the old folder: {os.path.exists(f"{at}/old")}'
gap('what GHC gave for a program of nofib that is printed again', '.printed\tpassed', lambda: (lambda s: s if 'pool.json is there: True' in s else 'NO POOL ANY MORE')(kept()))

# ---- a program that has no allowed version: the step has nothing to say about
# it, which is not a fault
def none_allowed(): fresh(); return said('checked/spec.py', 'allowed', 'Letters', 'checked/programs/Letters.hs')
gap('a program without allowed versions', 'end\tallowed\tLetters\t0', none_allowed)

# ---- two rows with theorems in one tree, at the same time, as in a run on
# several CPUs; in MADE itself, since prove.sh does not accept a tree that is a
# link
def both():
    rows = [('tools/Int64', 'checked/machine/Int64.hs'), ('tools/Machine', 'checked/machine/Machine.hs')]
    ps = [subprocess.Popen([PY, f'{kit}/checked/theorems.py', 'proof', *r], stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, text=True, cwd=kit) for r in rows]; outs = [p.communicate()[0] for p in ps]
    return f'{[(o.count("passed") > 8, o.count("failed")) for o in outs]}'
gap('two rows whose theorems are in one tree', '[(True, 0), (True, 0)]', both)

# ---- the condition of a theorem
def stale(): fresh('Lists', same); return said('checked/theorems.py', 'ok', 'Lists', 'checked/programs/Lists.hs')
gap('calls that are not from the last `run`', 'Lists.butLast\tnone\t`run` left no calls', stale)
def older():
    fresh(LIFT[0], lambda p: None); r = f'{d}/matrix/Lift'; open(f'{r}/names', 'w').close(); os.makedirs(f'{r}/run'); open(f'{r}/run/linked', 'w').write('Prim`coerce\n'); out = said('checked/run.py', *LIFT); return f'linked is there: {os.path.exists(f"{r}/run/linked")}, {out}'
gap('what an older run has left of a row in which `take` no longer finds a name', 'linked is there: False, end\trun\tLift\t0', older)
def by_hand(change):
    def text():
        def there(k): f = f'{k}/checked/statements.record'; s = open(f).read(); t = change(s); assert change == same or t != s; open(f, 'w').write(t or s)
        fresh(); return said('checked/theorems.py', 'ok', 'Zlib', 'checked/programs/Zlib.hs', k=copied(there))
    return text
last = '(λ literals distances out s. gives (loop'
gap('a statement by hand', 'Zlib.symbols\tpassed\tall calls', by_hand(same))
gap('a statement by hand with a condition', 'Zlib.symbols\tfailed', by_hand(lambda s: s.replace(last, '(if_ type (λ xs. leb 1 xs.0) ' + last)))
gap('a statement by hand whose plain function can throw', 'Zlib.symbols\tfailed', by_hand(lambda s: s.replace(last, '(λ literals distances out s. on (loop')))
gap('a statement by hand that says `gives` only inside', 'Zlib.symbols\tfailed', by_hand(lambda s: s.replace(last + ' (next_symbol literals distances) out s)', '(λ literals distances out s. on (loop (next_symbol literals distances) out s) (λ r. gives r)')))
def clauses():
    """a condition that is true only in its first clause; AnTT does not accept
    the module in this form, which is no pass either
    """
    fresh(); t = f'{d}/trees'; os.remove(t); os.makedirs(t)
    for x in os.listdir(f'{MADE}/trees'): os.symlink(f'{MADE}/trees/{x}', f'{t}/{x}') if x != 'letters' else shutil.copytree(f'{MADE}/trees/{x}', f'{t}/{x}', symlinks=True, ignore=shutil.ignore_patterns('try'))
    f = f'{t}/letters/antt/src/EqShift.antt'; s = open(f).read(); at = next(l for l in s.split('\n') if l.startswith('shift_ok ') and ' = ' in l); open(f, 'w').write(s.replace(at, 'shift_ok (0, _) = true\nshift_ok (c, _) = leb c 90'))
    os.makedirs(f'{d}/matrix/Letters'); return said('checked/theorems.py', 'ok', 'Letters', 'checked/programs/Letters.hs')
gap('a condition that is `true` only in its first clause', 'Letters.shift\tnone\t`run` left no calls', clauses)
def unsaid(k, name):
    """a prove.sh like that over a tree under claims, which says nothing about
    the names of the tree
    """
    open(f'{k}/checked/prove.sh', 'w').write('#!/bin/sh\necho "symbols: exit 0; nothing is assumed; CONDITIONAL: only under the claims"\n'); f = f'{k}/checked/proofs.list'; s = open(f).read(); old = 'symbols Zlib symbols # '; assert s.count(old) == 1; open(f, 'w').write(s.replace(old, f'symbols Zlib symbols {name}# '))
for what, name, want in ('a name under claims, whose statement is by hand', '', 'Zlib.symbols\tpassed\t1 theorem, by hand'), ('a name beside it that has no statement', 'decode ', 'Zlib.decode\tfailed\tno theorem about it'):
    gap(what, want, lambda: (fresh(), said('checked/theorems.py', 'proof', 'Zlib', 'checked/programs/Zlib.hs', k=copied(lambda k: unsaid(k, name))))[1])
def others(line):
    """the calls that a theorem leaves out, with another line for them in the
    list; `run` is run first
    """
    def text():
        # without the tables, which every run writes
        def change(k): f = f'{k}/tests/outside.tsv'; s = open(f).read(); os.remove(f'{k}/tests'); shutil.copytree(f'{kit}/tests', f'{k}/tests', ignore=shutil.ignore_patterns('[0-9]*')); open(f, 'w').write(line(s))
        fresh('Steps', same); k = copied(change); said('checked/run.py', 'Steps', 'checked/programs/Steps.hs', k=k); return said('checked/theorems.py', 'ok', 'Steps', 'checked/programs/Steps.hs', k=k)
    return text
gap('the calls that the list says', 'Steps.all_\tpassed', others(lambda s: s)); gap('as many other calls', 'Steps.all_\tfailed\tthe condition leaves out 1:', others(lambda s: re.sub(r'(Steps\.all_\t1:)\w+', r'\1ffff', s)))
print(f'pools: {asked} gaps, {bad} not told'); sys.exit(bad > 0)
