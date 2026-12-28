"""usage: checked/run.py ROW FILE

The step `run` of the matrix of tests: compares the machine with GHC on calls
of each function of a module, or of all modules of nofib/PROGRAM, and on its
constants.

The calls. Some are drawn by the types (properties/harness/Cases.hs): 20
of small values, 10 with the edges of numbers and 5 with something
undefined. The others are handwritten, in inputs/ROW.FUNCTION, with a dot for
each slash in ROW: the arguments of one call on each line, `haskell NAME =
..` for a function among them, and `= VALUE` on the line after a call whose
value is known from another source than GHC.

GHC runs the calls compiled at -O0 and at -O1. A handwritten call that has no
value at -O1 fails, and so does a function without any value there. Any other
call without a value at -O1 is counted in the verdict, since it can exceed a
limit of time at that level only.

Then a module `Runs` with the same calls goes through the printer and the
linker, and the machine runs it with sharing and by name. Both sides print a
value by its constructors and numbers. A list without arguments is compared
by its elements, 200 at most.

A pass has the number of the values that GHC and the machine with sharing
both reached, with `all` before it if the types have no more. A cell fails in
these cases:

- at any call one side has another value than the other, or only one side
throws;
- the machine with sharing gives up a call for which GHC has a value;
- -O1 has another value than -O0;
- both sides throw at every call, so that no value is compared;
- a call throws only since a cut leaves out GHC's table of Unicode; the
verdict says so, and the call is stuck where the cut is stuck instead of
throwing.

There is only one case in which a difference does not count: an argument is
undefined, and GHC throws at one level and not at the other. Then nothing is
compared.

The results of GHC stay in MADE/matrix/ROW/pool.json until something that
they depend on changes, so that after a change of the printer, the linker, a
cut or the machine only these run again. The calls are drawn again if SLOW,
the factor for each limit of time, is larger than it was then. A drawn call
that takes GHC more than 20 ms for its arguments or 5 ms for its value is
left out, so a busy computer can lose some: the verdict has the number of
those that only one of the two levels has in time. For a function inside a
value only the fact that it is a function is compared, and the verdict has
the number of such values.

MADE/matrix/ROW/run/ has all calls with the results of each side in
calls.tsv, those that differ in `different`, the names of the programs in
`linked`, and the files with the results of GHC in `pools`, if the run got
that far.
"""
import fcntl, glob, hashlib, json, os, re, shutil, subprocess, sys, time
from ask import *
from codes import marks
from lay import lay, module_of
row, file = sys.argv[1:]; D = f'{MADE}/matrix/{row}'; W = f'{D}/run'; GHC_TREE = os.environ.get('GHC_TREE') or H + '/../../ghc'; GHC = f'{GHC_TREE}/_build/stage1/bin/ghc'
# the step limits: with sharing, by name, and with sharing at the second try
SHARED, NAMED, MOST_STEPS = 20_000_000, 1_000_000, 600_000_000
SLOW = float(os.environ.get('SLOW') or 1)
P = '-package QuickCheck -package template-haskell -package containers -package transformers -package ghc-internal'.split()
OPTIONS = ['-XGHC2024', '-XBlockArguments', '-XMultiWayIf', '-package-env', '-', '-clear-package-db', '-global-package-db', '-fno-omit-yields', '-w', '-v0']
def sh(*a, t=300, **k): return subprocess.run([H + '/on', '-T', str(t), *a], capture_output=True, text=True, errors='replace', **k)
def end(verdicts):
    # The seconds are printed before the verdicts: the test program has both
    # outputs in one file, where they would otherwise be inside a verdict or
    # after the line `end`, which has to be the last one.
    done('verdicts'); print('seconds: ' + ', '.join(f'{k} {v:.0f}' for k, v in took.items()), file=sys.stderr, flush=True)
    for n, ok, why in verdicts: print('run', f'{row}.{n}', 'passed' if ok else 'failed', ' '.join(why.split()), sep='\t')
    print('end', 'run', row, len(verdicts), sep='\t'); sys.exit()
took, since = {}, [time.time()]
# the seconds for each part go to stderr
def done(what): now = time.time(); took[what] = took.get(what, 0) + now - since[0]; since[0] = now
def first(text): return ' '.join(re.sub(r'(?s).*?error:', '', text, count=1).split())[:260]

if not os.path.exists(f'{D}/names'): subprocess.run([sys.executable, f'{H}/../loop/survey.py', 'row', row, file], stdout=subprocess.DEVNULL)
# `take` writes into the same folder
lock = open(f'{D}/lock', 'w') if os.path.isdir(D) else None; lock and fcntl.flock(lock, fcntl.LOCK_EX)
names = [n for n, k in (l.split('\t') for l in open(f'{D}/names').read().splitlines()) if k != 'io'] if os.path.exists(f'{D}/names') else []
# before anything can end this run: `ok` and the check `reached` read the files
# here
shutil.rmtree(W, ignore_errors=True)
if not names: end([])

# ---- the modules: all their functions and constructors can be called from
# outside; a program of nofib has the options of the survey
nofib = row.startswith('nofib/'); FLAGS = ['-XHaskell2010', '-XNPlusKPatterns', '-XFlexibleContexts'] if nofib else []; of = {}; S = f'{W}/src'
if nofib:
    m = open(f'{D}/main').read(); shutil.copytree(f'{D}/src', S)
    for n in names: of.setdefault(n.split(':', 1)[0], []).append(n.split(':', 1)[1])
    if os.path.exists(k := f'{GHC_TREE}/nofib/{file}/Makefile') and '-cpp' in open(k).read(): FLAGS.append('-XCPP')
else: os.makedirs(S); m = module_of(file); lay(file, S, True)
signs = lambda n: n if re.match(r"[\w']+$", n) else f'({n})'; sources = {f: open(f).read() for f in glob.glob(f'{S}/**/*.hs', recursive=True)}; more = {}
# nested brackets, as in `T ((:=))`
HEAD = r'(?ms)^(module\s+[\w.]+\s*\((?:[^()]|\((?:[^()]|\([^()]*\))*\))*?),?\s*(\)\s*where\b)'
for f, s in sources.items():
    if not (h := re.search(HEAD, s)): continue
    said = re.sub(r'\{-(?s:.*?)-\}|--.*', '', h[1]); there = lambda n: re.search(rf"(?<![\w'.]){re.escape(n)}(?![\w'])", said)
    ts = [t for t in re.findall(r'(?m)^(?:data|newtype)\s+(?:[^\n=]*=>\s*)?([A-Z]\w*)', s)]; fs = [n for n in of.get(os.path.relpath(f, S)[:-3].replace('/', '.'), []) ]
    # For a type that is exported without its constructors: the constructors
    # and fields. A constructor with the name of its type is excluded, since
    # `hiding` would hide the type too.
    inner = [c for t in ts if there(t) and not re.search(rf'\b{t}\s*\(', said) for d in re.findall(rf'(?ms)^(?:data|newtype)\s+(?:[^\n=]*=>\s*)?{t}\b.*?(?=^\S|\Z)', re.sub(r'--.*', '', s))
             for c in re.findall(r"[=|]\s*(?:forall[^.]*\.\s*)?([A-Z][\w']*)", d) + re.findall(r"[{,]\s*([a-z_][\w']*)\s*::", d) if c not in ts]
    more[module_of(f)] = [t for t in ts if not there(t)] + inner + [signs(n) for n in fs if not there(n)]; sources[f] = s[:h.start()] + h[1] + ''.join(f', {t}' for t in [f'{t} (..)' for t in ts] + [signs(n) for n in fs]) + h[2] + s[h.end():]
for f, s in sources.items():
    # a module that imports it gets no additional names
    for x, ts in more.items():
        if ts: s = re.sub(rf'(?m)^(import\s+{re.escape(x)})(?:[ \t]+hiding[ \t]*\(|(?=[ \t]*(?:$|--)))', lambda k: f'{k[1]} hiding ({", ".join(ts)}' + (', ' if 'hiding' in k[0] else ')'), s)
    open(f, 'w').write(s)
if (was := m) == 'Main':  # no module can import one of this name
    s = open(f'{S}/Main.hs').read(); os.remove(f'{S}/Main.hs'); m = 'TheProgram'
    open(f'{S}/{m}.hs', 'w').write(re.sub(r'(?m)^module\s+Main\b(\s*\((?:[^()]|\([^()]*\))*\))?', f'module {m}', s, count=1) if re.search(r'(?m)^module\s+Main\b', s) else f'module {m} where\n{s}')
def called(n, signs=signs): a, b = n.split(':', 1) if nofib else (m, n); a = m if a == was else a; return f'{a}.{b}' if signs(b) == b else f'({a}.{b})'
in_text = lambda l: '"' + l.replace('\\', '\\\\').replace('"', '\\"') + '"'; quoted = lambda n: in_text(called(n, str))
theirs = ''.join(f'import qualified {x}\n' for x in sorted({m if a == was else a for a in of} | {m}))

# ---- the handwritten calls
given, defs = {}, []
for f in sorted(glob.glob(f'{H}/inputs/{row.replace("/", ".")}.*') if not nofib else ()):
    n = os.path.basename(f)[len(row) + 1:]; ls = [l.rstrip('\n') for l in open(f) if l.strip() and not l.startswith(('--', 'antt '))]
    if n not in names: sys.exit(f'STOP: {f}: {row} has no function {n}')
    defs += [l[8:] for l in ls if l.startswith('haskell ') and l[8:] not in defs]; ls = [l for l in ls if not l.startswith('haskell ')]
    given[n] = [(l, known[2:] if known.startswith('= ') else '') for l, known in zip(ls, ls[1:] + ['']) if not l.startswith('= ')]
qualified = lambda t: sorted({x[:-1] for x in re.findall(r"(?<![\w.'])((?:[A-Z][\w']*\.)+)(?=[\w(:_])", t)} - {'Prelude'})
beside = f'import {m}\n' if given else ''
def main_of(names):
    lines = ', '.join(map(quoted, names)); imported = qualified('\n'.join(defs + [f'{l} {k}' for ls in given.values() for l, k in ls]))
    drawn = [f'$(drawn [({in_text(n)}, {quoted(n)})])' for n in names] + [f'[Written {in_text(n)} $(textOf {quoted(n)}) [' + ', '.join(f'({in_text(l)}, {f"told ({k}) " if k else "cell "}($(callOf {quoted(n)}) {l}))' for l, k in given[n]) + ']]' for n in names if n in given]
    return '{-# LANGUAGE GHC2024, TemplateHaskell, BlockArguments, UndecidableInstances #-}\nmodule Main (main) where\n' + theirs + beside + ('import qualified Say\n' if os.path.exists(f'{S}/Say.hs') else '') \
        + ''.join(f'import qualified {x}\n' for x in imported) + 'import Cases\n\n' + f'instances [{lines}]\n\n' + ''.join(d + '\n' for d in defs) + f'\nmain :: IO ()\nmain = cases 20 ({" ++ ".join(drawn) or "[]"})\n'
db = subprocess.run([f'{H}/properties/db.sh', GHC], capture_output=True, text=True).stdout.strip()

compiler = sh(GHC, '--info').stdout; texts = [(os.path.relpath(f, S), open(f).read()) for f in sorted(glob.glob(f'{S}/**/*.hs', recursive=True))] + [open(f'{H}/properties/harness/{f}.hs').read() for f in ('Cases', 'Some')]

done('laid out')
def harness(o):
    "the generator, compiled once for all rows"
    d = f'{MADE}/matrix/cases{o}'; os.makedirs(d, exist_ok=True)
    with open(f'{d}/lock', 'w') as l:
        fcntl.flock(l, fcntl.LOCK_EX); r = sh(GHC, *OPTIONS, '-package-db', db, *P, o, f'-i{H}/properties/harness', '-outputdir', d, f'{H}/properties/harness/Cases.hs', '-no-link')
        if r.returncode: sys.exit(f'STOP: the generator: {first(r.stdout + r.stderr)}')
    return d
def calls_of(names, part):
    """The verdicts for these names. W/Main.hs draws and runs their calls in
    GHC, S/Runs.hs has the same calls for the machine.
    """
    main = main_of(names); open(f'{W}/Main.hs', 'w').write(main)

    def pool(o):
        """The results of GHC at this level: (name, source, text, arguments) ->
        value; and other notes about a name.
        """
        h, out = harness(o), f'{W}/{o[1:]}'
        if not os.path.exists(out): shutil.copytree(h, out)
        r = sh(GHC, *OPTIONS, '-package-db', db, *P, o, '-rtsopts', '-with-rtsopts=-M1200m', *FLAGS, f'-i{S}:{H}/properties/harness', '-outputdir', out, '-o', f'{out}/pool', f'{W}/Main.hs')
        if r.returncode: return None, first(r.stdout + r.stderr)
        skip, small = [], []
        # a call can use up the memory, or run forever where GHC cannot
        # interrupt it: then try once more without edges, and then without this
        # name
        for _ in range(12):
            r = sh(f'{out}/pool', t=200, env={**os.environ, 'SKIP': ' '.join(skip), 'SMALL': ' '.join(small)}); ls = [l.split('\t') for l in r.stdout.split('\n')[:-1]]
            if any(len(l) != 5 for l in ls): sys.exit(f'STOP: a line without five fields: {[l for l in ls if len(l) != 5][0]}')
            if ls and ls[-1][1] == 'done': break
            at = ([l[0] for l in ls if l[1] == 'begun'] or [''])[-1]; (skip if at in small else small).append(at)
        else: return None, f'the program that draws the calls does not finish: {at}'
        calls, notes = {}, {n: 'GHC cannot be stopped in one of its calls' for n in skip}
        for n, w, text, args, v in ls:
            if w == 'none': notes[n] = text
            elif w in ('all', 'end', 'open'): notes[n, w] = (args, v)
            # the entry of a handwritten call has more information than the same
            # call drawn
            elif w not in ('begun', 'done') and (w == 'written' or (n, args) not in calls): calls[n, args] = (w, text, v)
        for n in small: notes[n, 'small'] = ('', '')
        return calls, notes
    key = hashlib.sha256(repr([main, compiler, OPTIONS, P, FLAGS, texts]).encode()).hexdigest()
    try: kept = json.load(open(f'{D}/pool{part}.json'))
    except (OSError, ValueError): kept = {}
    lists = any(isinstance(k, list) and k[1] in ('end', 'open') for k, _ in kept.get('notes', ()))
    if kept.get('key') != key or kept.get('slow', 1) < SLOW or lists and 'ends' not in kept:
        calls, notes = pool('-O0')
        # one name can make all of them fail
        if calls is None: return calls_of(names[:len(names) // 2], f'{part}a') + calls_of(names[len(names) // 2:], f'{part}b') if len(names) > 1 else [(names[0], False, f'GHC: {notes}')]
        done('GHC at -O0'); also, why = pool('-O1'); done('GHC at -O1')
        if also is None: return [(n, False, f'GHC at -O1: {why}') for n in names]
        kept = {'key': key, 'slow': SLOW, 'ends': {k[0]: [k[1], *v] for k, v in why.items() if isinstance(k, tuple) and k[1] in ('end', 'open')}, 'calls': [(*k, *v) for k, v in calls.items()], 'notes': [(k, v) for k, v in notes.items()], 'also': [(*k, *v) for k, v in also.items()]}
        json.dump(kept, open(f'{D}/pool.new', 'w')); os.replace(f'{D}/pool.new', f'{D}/pool{part}.json'); kept = json.load(open(f'{D}/pool{part}.json'))
    open(f'{W}/pools', 'a').write(f'pool{part}.json\n'); ends = kept.get('ends', {})
    tupled = lambda x: tuple(x) if isinstance(x, list) else x
    calls_, also = ({(n, a): (w, t, v) for n, a, w, t, v in kept[x]} for x in ('calls', 'also')); notes = {tupled(k): tupled(v) for k, v in kept['notes']}

    # the same calls on the machine
    mine = {n: [(a, *c) for (x, a), c in calls_.items() if x == n] for n in names}; asked = [n for n in names if mine[n] or (n, 'end') in notes]; at = {n: f'calls_{i}' for i, n in enumerate(names)}
    def text(n):
        cs = mine[n]; what = notes[n, 'text'] if (n, 'text') in notes else cs[0][2] if cs else called(n)
        return f'{at[n]} = ' + (what if (n, 'end') in notes or (n, 'open') in notes else '[' + '\n  , '.join(f'{t} {a}' for a, _, t, _ in cs) + ']')
    body = '\n'.join(map(text, asked))
    open(f'{S}/Runs.hs', 'w').write(f'module Runs where\nimport qualified Prelude\nimport Prelude\n{theirs}{beside}' + ''.join(f'import qualified {x}\n' for x in qualified('\n'.join(defs + [body]))) + '\n'.join(defs) + '\n' + body + '\n')
    r = subprocess.run([f'{H}/core.sh', f'{W}/kit', f'{S}/Runs.hs'], capture_output=True, text=True, env={**os.environ, 'FLAGS': ' '.join(FLAGS + '-XBlockArguments -package ghc-internal -package containers -package transformers'.split())})
    if r.returncode: return [(n, False, f'GHC refuses the calls: {first(r.stdout)}') for n in names]
    refused = {}; done('printed')
    def linked(ns):
        """The names that the linker accepts, linked all at once if possible."""
        if not ns: return []
        r = subprocess.run([f'{H}/../trusted/link.sh', '--quiet', f'{W}/kit', 'Runs', *[at[n] for n in ns]], capture_output=True, text=True)
        if not r.returncode: return ns
        # the first thing that is missing
        if len(ns) == 1: refused[ns[0]] = ' '.join((r.stdout + r.stderr).split()).split('; called by')[0][:200]; return []
        return linked(ns[:len(ns) // 2]) + linked(ns[len(ns) // 2:])
    good = linked(asked)
    if good and refused: subprocess.run([f'{H}/../trusted/link.sh', '--quiet', f'{W}/kit', 'Runs', *[at[n] for n in good]], check=True, capture_output=True)
    # for reached.py
    if good: open(f'{W}/linked', 'a').write(''.join(l.split()[1] + '\n' for l in open(f'{W}/kit/antt/src/Program.antt') if l.startswith('program ')))
    done('linked')
    def parts(n, k):
        """Each of the first K elements, and an expression that has a value if
        the list ends there.
        """
        out, e = [], top('z`' + at[n])
        for _ in range(k): out.append(f'(case {e} (alt 1 (var 1) no_alt))'); e = f'(case {e} (alt 1 (var 0) no_alt))'
        return out + [f'(case {e} (alt 0 (con 0) no_alt))']
    asks = [(n, i, e) for n in good for i, e in enumerate(parts(n, len(mine[n])))]
    def machine(shared, asks, limit, program=f'{W}/kit/antt/src/Program.antt'):
        out, todo = {}, asks
        # a call that uses up the memory ends the machine: it is recorded, and
        # the machine continues after it
        while todo:
            r = subprocess.run([H + '/on', MADE + '/tools/machine'] + ['--shared'] * shared + ['--limit', str(limit), program], input=''.join(e + '\n' for _, _, e in todo), capture_output=True, text=True, env={**os.environ, 'MEMORY': '1500000'}, timeout=900 * SLOW)
            ls = [l.split(' ', 2) for l in r.stdout.splitlines()]; out.update({(n, i): v for (n, i, _), (_, _, v) in zip(todo, ls)}); todo = todo[len(ls):]
            if todo and not re.search('emory|eap|overflow', r.stderr): sys.exit(f'STOP: the machine ended with {r.returncode} at {todo[0][:2]}: {r.stderr[:300]}')
            if todo: out[todo[0][:2]] = 'no memory'; todo = todo[1:]
        return out
    need, name = machine(True, asks, SHARED), machine(False, asks, NAMED)
    given_up, ends_here = set(), lambda n, i: (n, 'end') in notes if i == len(mine[n]) else mine[n][i][3] != 'endless'
    # GHC has a value in 5 ms, and how many steps that is depends on the
    # computer: so a call with a value gets more steps, until one call of its
    # function does not finish with these either
    for q in asks:
        if need[q[:2]] == 'beyond' and ends_here(*q[:2]) and q[0] not in given_up: need.update(machine(True, [q], MOST_STEPS)); given_up |= {q[0]} if need[q[:2]] == 'beyond' else set()
    done('machine')
    # the verdicts
    linked = json.load(open(f'{W}/kit/build/linked.json')) if good else {'core': {}}
    out = []
    for n in names:
        if n in refused: out.append((n, False, f'the linker: {refused[n]}')); continue
        if n not in good: out.append((n, False, f'no call: {notes.get(n, "GHC has no value within its time")}')); continue
        bad, same, raised, by_name, left, weaker, loose, calls, late1 = [], 0, 0, 0, 0, [], 0, set(), []
        for i, (args, w, t, v) in enumerate(mine[n]):
            s, x, o = need[n, i], name[n, i], also.get((n, args), (0, 0, 'missing'))[2]; call = f'{t} {args}'[:150]; table.append((n, w, t, args, v, o, s, x)); before = len(bad)
            if v == 'endless': left += 1; continue
            if v.startswith('otherwise ') or v == 'raise' and dict(given.get(n, [])).get(args): bad.append(f'different from what is written after the call: {call}: GHC has {v}')
            if o in ('missing', 'endless') and w != 'undefined': late1.append((o, w, call))
            elif o != v and o not in ('missing', 'endless') and (w != 'undefined' or 'raise' not in (o, v)): bad.append(f'GHC at -O1 differs: {call}: {o[:60]} | -O0 {v[:60]}')
            for how, got in ('with sharing', s), ('by name', x):
                if got == v or how == 'by name' and got in ('beyond', 'no memory'): continue
                if got in ('beyond', 'no memory'): bad.append(f'no end, {"within the steps" if got == "beyond" else "or no memory"}: {call}: GHC {v[:60]}')
                elif w == 'undefined' and o not in (v, 'missing', 'endless'): loose += 1
                elif w == 'undefined' and got == 'raise': weaker.append(call + ('' if how == 'with sharing' else ', by name alone')) if how == 'with sharing' or s != 'raise' else None
                else: bad.append(f'{"weaker, it throws where GHC has a value" if got == "raise" else "different"} {how}: {call}: GHC {v[:60]} | the machine {got[:60]}')
            same += s == v != 'raise'; raised += s == v == 'raise'; by_name += x == v != 'raise'
            odd.extend((n, w, b) for b in bad[before:]); calls |= {i} if bad[before:] else set()
        if (n, 'end') in notes:
            k, v = notes[n, 'end']; s = need[n, len(mine[n])]
            if s in ('beyond', 'no memory'): bad.append(f'no end, {"within the steps" if s == "beyond" else "or no memory"}: the end of {called(n)}, which has {k} elements in GHC')
            elif s != ('raise' if v else '0/0'): bad.append(f'different: the list of the machine does not end after {k} elements, and that of GHC does')
            # for an empty list there is only its end to compare
            elif k == '0': same += not v; raised += bool(v)
        elif (n, 'open') in notes and notes[n, 'open'][0] == MOST and need[n, len(mine[n])] == '0/0': bad.append(f'different: the list of the machine ends after {MOST} elements, and that of GHC does not')
        # at -O1 the list can end elsewhere; if it only does not end in time
        # there, that is no difference
        if (n, 'end') in notes or (n, 'open') in notes:
            (k, v), here = (notes[n, 'end'], True) if (n, 'end') in notes else (notes[n, 'open'], False); how, k1, v1 = ends.get(n, ('open', '0', ''))
            if how == 'end' and ((k1, v1) != (k, v) if here else int(k1) < int(k) or k1 == k == MOST) or how == 'open' and here and int(k1) > int(k):
                bad.append(f'GHC at -O1 differs: the list {"ends" if how == "end" else "goes on"} after {k1} elements{" by a throw" if v1 else ""}, and at -O0 it {"ends" if here else "goes on"} after {k}{" by a throw" if v else ""}')
            elif how == 'open' and here: late1.append((how, 'element', f'the end of {called(n)}'))
        # The generator leaves out a call that exceeds its limit of time, which
        # can happen at one level only: that is reported. A handwritten call
        # without a result at -O1 fails, and so does a name without any value
        # there; for a list without elements its end counts as the value.
        values = sum(c[1] != 'undefined' for c in mine[n]) - left; none1 = sum(o != 'open' for o, *_ in late1) == values and (values or any(o == 'open' for o, *_ in late1))
        lost = [c for o, w, c in late1 if (o, w) == ('missing', 'written')] or ([c for *_, c in late1] if none1 else [])
        if lost: bad.append(f'nothing from GHC at -O1, where -O0 has a value: at {len(lost)} calls, as {lost[0]}')
        if weaker: bad.append(f'weaker: it throws where GHC has a value, at {len(weaker)} calls with something undefined: {weaker[0]}')
        whole = ((n, 'all') in notes or (n, 'end') in notes) and not left; ws = sum(c[1] == 'written' for c in mine[n])
        only1 = sum(x == n and (x, a) not in calls_ for x, a in also) if (n, 'end') not in notes else 0; inside = sum('closure' in c[3].split() for c in mine[n])
        said = f'{"all " if whole else ""}{same} values the same, {by_name} of them by name too; {raised} calls throw on both sides' + (f'; {ws} written' if ws else '') + (f'; {left} without an end in GHC' if left else '') + (f'; {loose} where GHC says one thing at -O0 and another at -O1' if loose else '') + (f'; {len(late1)} without a value at -O1 in time' if late1 else '') + (f'; {only1} with a value in time at -O1 alone' if only1 else '') + (f'; {inside} with a function inside, of which only the presence is compared' if inside else '') + ('; no edge cases of numbers, since the call at one of them does not finish' if (n, 'small') in notes else '')
        # the first of each kind
        bad.sort(key=lambda b: 2 if b.startswith('GHC at -O1') else not b.startswith('different')); kinds = list({re.split('[:,]| from ', b)[0]: b for b in reversed(bad)}.values())[::-1]
        # if a theorem about this function would hold only under a condition on
        # GHC, a different value is what the condition is about; expected.tsv
        # has to name the function all the same
        if bad and bad[0].startswith('different') and (under := marks(linked, [x for x in linked['core'] if x == f'{m}`{n}'])):
            kinds = [f'GHC need not give the value of the machine, {"; ".join(under)}: {k}' if k.startswith('different') and not k.startswith('different from') else k for k in kinds]
        # both sides throw, and nothing else is known about it
        if not bad and raised and not same: bad = kinds = [f'no value is compared: {said}']
        out.append((n, not bad, '; and '.join(kinds) + (f' (at {len(calls)} of {len(mine[n])} calls)' if calls else '') if bad else said))
    return out

# the number of elements of a list that Cases.hs checks at most; a list that is
# `open` after that many has another one
MOST = '200'
PART = 60  # the number of names that are processed at once
table, odd, out = [], [], []
for i in range(0, max(1, len(names)), PART): out += calls_of(names[i:i + PART], i // PART or '')
open(f'{W}/calls.tsv', 'w').write(''.join('\t'.join(r) + '\n' for r in table)); open(f'{W}/different', 'w').write(''.join('\t'.join(r) + '\n' for r in odd))
for x in () if os.environ.get('KEEP') else ('O0', 'O1', 'kit/build'): shutil.rmtree(f'{W}/{x}', ignore_errors=True)
end(out)
