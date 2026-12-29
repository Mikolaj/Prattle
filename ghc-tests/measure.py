"""usage: measure.py COMMAND [WORD..]

  prepare      makes the library with the console in it, once before the
               other commands
  rows WORD..  runs the tests that make.sh asks for and prints a line for
               each; on one CPU, beside other runs of this kind, by TAKEN
  look WORD..  runs tests one after another and prints all that is known of
               each as JSON; what was made of them stays in WORK/out
  report       says what stops how many tests, from WORK/results.jsonl,
               where `rows` puts a line for each test; the last line of a
               test counts

A WORD is a test of list.tsv up to the first dot of its name, or a folder
with a / after it; `console` is the comparison of the console with GHC, on
IOTests.hs.

Needs GHC_TREE, and MADE of a finished make.sh. WORK is by default
MADE/ghc-tests. SOURCES has the tests of GHC; it is by default WORK/src,
which `make.sh fetch` fills. STEPS is the limit for a run on the machine. See
README.md.
"""
import collections, json, os, re, shlex, shutil, signal, subprocess, sys, time
H = os.path.dirname(os.path.abspath(__file__)); KIT = os.path.dirname(H); MADE = os.path.abspath(os.environ['MADE']); W = os.environ.get('WORK') or MADE + '/ghc-tests'; SRC = os.environ.get('SOURCES') or W + '/src'
GHC = os.environ['GHC_TREE'] + '/_build/stage1/bin/ghc'; STEPS = int(os.environ.get('STEPS', 200_000_000)); SLOW = float(os.environ.get('SLOW') or 1); M = W + '/made'
CUTS = os.environ.get('CONSOLE_CUTS', H + '/console.cuts'); CONSOLE = os.environ.get('CONSOLE', H + '/Console.hs')
sys.path.insert(0, KIT + '/checked'); from ask import value

CHILD = []
# called when a time limit from outside is reached: the processes that are
# running then are killed too
def stopped(*_):
    for p in CHILD: os.killpg(p.pid, signal.SIGKILL)
    sys.exit(124)
def run(args, seconds, cwd=None, text=None):
    """the exit status and both outputs; 124 when the time is over, and then
    everything that it started is killed
    """
    p = subprocess.Popen([KIT + '/checked/on', *args], cwd=cwd, stdin=subprocess.PIPE if text is not None else subprocess.DEVNULL, stdout=subprocess.PIPE, stderr=subprocess.PIPE, start_new_session=True); CHILD.append(p)
    try: a, b = p.communicate(text.encode() if text is not None else None, seconds * SLOW)
    except subprocess.TimeoutExpired: os.killpg(p.pid, signal.SIGKILL); a, b = p.communicate(); return 124, a.decode(errors='replace'), b.decode(errors='replace')
    finally: CHILD.remove(p)
    return p.returncode, a.decode(errors='replace'), b.decode(errors='replace')
def printed(out, cwd, file, flags, seconds=90):
    """prints the Core of a program with the kit's plugin, using the flags of
    the test except those for optimisation
    """
    shutil.rmtree(out, ignore_errors=True); os.makedirs(out + '/build')
    return run([GHC, '-package-env', '-', *flags, '-O0', '-w', '-dynamic', '-no-link', '-fforce-recomp', '-fdiagnostics-color=never', f'-fplugin-library={M}/plugin/print-core.so;print-core;PrintCore;["{out}/build"]', '-outputdir', out + '/o', file], seconds, cwd)
def prepare():
    """makes a MADE like that of the kit, with the console as one more module of
    the library, and with the cuts for it after those of the kit
    """
    shutil.rmtree(M, ignore_errors=True); os.makedirs(M + '/library'); os.makedirs(M + '/cuts')
    for f in os.listdir(MADE + '/library'):
        if f.endswith('.core') or f == 'wired-in': os.symlink(f'{MADE}/library/{f}', f'{M}/library/{f}')
    for f in ('plugin', 'tools', 'primitives.core'): os.symlink(f'{MADE}/{f}', f'{M}/{f}')
    code, _, err = printed(W + '/console', os.path.dirname(CONSOLE), CONSOLE, ['-XGHC2024'])
    if code: sys.exit('STOP: GHC refuses the console: ' + err)
    shutil.copy(W + '/console/build/Console.core', M + '/library/Console.core'); shutil.copy(KIT + '/trusted/moved.modules', M + '/cuts/')
    more = open(CUTS).read(); mine = {l.split(' ', 1)[0] for l in more.splitlines() if l[:1] == '`'}
    open(M + '/cuts/cuts.core', 'w').write(''.join(l for l in open(KIT + '/trusted/cuts.core') if l.split(' ', 1)[0] not in mine) + more)
def linked(out, module, names, cuts=M + '/cuts'):
    """the names without a meaning, each with the reason; if there are none,
    Program.antt is written
    """
    code, said, err = run([M + '/tools/link', cuts, M, '--all', '--quiet', out, module, *names], 120)
    if code not in (0, 1) or code == 1 and not said: return None, f'the linker ended with {code}: {err[:200]}'
    return [l.split('; called by ')[0][:300] for l in said.splitlines()], ''
STUCK = '(app (lit 0) (lit 0))'
def forgiven(out, stops):
    """The same program, but each name without a meaning gets the meaning
    `stuck`, so that it matters only if a run reaches it. Returns a folder
    with cuts for linked(), or None.
    """
    moved = dict(l.split() for l in open(KIT + '/trusted/moved.modules') if l[:2] != '--' and l.strip()); ours = {f[:-5] for f in os.listdir(out + '/build') if f.endswith('.core')}; lines, mine = [], {}
    for s in stops:
        m, _, rest = s.partition(':'); n = rest.split(': ', 1)[0]
        if '(' in n or 'has the same name in AnTT' in s or 'the program has a module of this name' in s: return None
        if m in ours: mine.setdefault(m, set()).add(n)
        else: lines.append(f'`{moved.get(m, m)}:{n} = {STUCK}')
    for m, names in mine.items():
        old = [l for l in open(f'{out}/build/{m}.core', encoding='utf8') if l.split(' ', 1)[0][1:] not in names]
        open(f'{out}/build/{m}.core', 'w', encoding='utf8').write(''.join(old) + ''.join(f'`{n} = {STUCK}\n' for n in names))
    new = {l.split(' ', 1)[0] for l in lines}; os.makedirs(out + '/cuts', exist_ok=True); shutil.copy(KIT + '/trusted/moved.modules', out + '/cuts/')
    open(out + '/cuts/cuts.core', 'w').write(''.join(l for l in open(M + '/cuts/cuts.core') if l.split(' ', 1)[0] not in new) + '\n'.join(sorted(set(lines))) + '\n')
    return out + '/cuts'
def machine(out, exprs):
    code, said, err = run([M + '/tools/machine', '--shared', '--limit', str(STEPS), out + '/antt/src/Program.antt'], 400, text=''.join(e + '\n' for e in exprs)); lines = [l.split() for l in said.splitlines()]
    return [(value(w), int(n)) for n, _, *w in lines] + [('died', 0)] * (len(exprs) - len(lines))
def text(s):
    e = '(con 0)'
    for c in reversed(s): e = f'(app (app (con 1) (app (con 0) (lit {ord(c)}))) {e})'
    return e
def written(world):
    """both outputs, from the text so far, whose last character comes first"""
    out = {1: [], 2: []}
    while world[0] != 0: out[world[0]].append(chr(world[1][0][1][0])); world = world[1][1]
    return ''.join(reversed(out[1])), ''.join(reversed(out[2]))
def performed(out, main, want, throws):
    """Runs `main` on the machine. If it should terminate, this returns what it
    wrote. If it should throw, this returns whether it wrote what GHC writes
    before that. For this, two runs compare the text with GHC's: with all of
    it the machine has to throw, and without its last character it has to go
    wrong, since that character still comes.
    """
    if not throws:
        (v, n), = machine(out, [f'(case (app (top z`{main}) (con 0)) (alt 0 (var 1) no_alt))'])
        return ('beyond' if v is None else v if isinstance(v, str) else 'ends', written(v) if isinstance(v, tuple) else None, n)
    runs = machine(out, [f'(case (app (top z`{main}) (app (con 3) {text(t)})) (alt 0 (con 0) no_alt))' for t in [want] + ([want[:-1]] if want else [])]); n = max(n for _, n in runs)
    said = [v if isinstance(v, str) else 'beyond' if v is None else 'ends' for v, _ in runs]
    return ('throws' if said[0] == 'raise' and said[1:] in ([], ['stuck']) else {'raise': 'throws too early', 'stuck': 'writes something else', 'ends': 'ends'}.get(said[0], said[0]), None, n)

def console(row):
    """compares this way of running `main` with GHC's run of the same programs"""
    out = W + '/IOTests'; shutil.rmtree(out, ignore_errors=True); os.makedirs(out + '/o'); names = sorted(set(re.findall(r'\bio_\w+', open(H + '/IOTests.hs').read())))
    code, _, err = printed(out, H, 'IOTests.hs', ['-XGHC2024']); assert code == 0, err
    open(out + '/Main.hs', 'w').write('import IOTests\nimport System.Environment\nimport GHC.IO.Encoding\nmain = do { setLocaleEncoding utf8; [n] <- getArgs; case n of {' + '; '.join(f'"{n}" -> {n}' for n in names) + '} }\n')
    code, _, err = run([GHC, '-package-env', '-', '-XGHC2024', '-O0', '-w', f'-i{H}', '-outputdir', out + '/ghc', '-o', out + '/main', out + '/Main.hs'], 120); assert code == 0, err
    stops, why = linked(out, 'IOTests', names); assert stops == [], (stops, why)
    for n in names:
        code, a, b = run([out + '/main', n], 10); how, both, _ = performed(out, n, a, code != 0); right = how == 'throws' if code else how == 'ends' and both == (a, b)
        # compared with a text that is not GHC's, the same run has to report
        # this
        if code and a:
            for wrong, says in ((a[:-1] + chr(ord(a[-1]) + 1), 'writes something else'), (a + 'x', 'throws too early')):
                other = performed(out, n, wrong, True)[0]
                if right and other != says: right, how = False, f'{other} against a wrong text'
        row('console/' + n, 'passed' if right else 'failed', '' if right else f'different: {how}, {both!r:.150}, GHC: {code}, {(a, b)!r:.150}')
    os.remove(out + '/main')  # the next run starts by deleting this folder

# what GHC's test driver removes from both sides, as far as it can occur here
def normal(s):
    s = re.sub(r', called at (.+):[\d]+:[\d]+ in [<>\w\-\.]+:', r', called at \1:<line>:<column> in <package-id>:', s).replace('from ImplicitParams', 'from HasCallStack'); s = '\n'.join(s.splitlines()); return s + '\n' if s and s[-1] != '\n' else s
def one(t):
    r = dict(name=t['name']); d = SRC + ('/' if t['name'].startswith('libraries/') else '/testsuite/tests/') + os.path.dirname(t['name']); out = f"{W}/out/{t['name'].replace('/', '_')}"; flags = [] if t['flags'] == '-' else shlex.split(t['flags']); began = time.time()
    if t['remark'] not in ('-', 'ignored'): return dict(r, verdict='not tried', why='a command before the compiler: ' + t['remark'])
    main = flags[flags.index('-main-is') + 1] if '-main-is' in flags else 'main'; module, _, name = main.rpartition('.')
    if name[:1].isupper(): module, name = main, 'main'
    code, said, err = printed(out, d, t['file'], [f for f in flags if not re.fullmatch(r'-O\d?', f)]); r['compile'] = round(time.time() - began, 1)
    if code:
        why = ' '.join((err or said).split()); plugin = '<no location info>: error: PrintCore: '; return dict(r, verdict='GHC takes too long' if code == 124 else 'the plugin refuses' if why.startswith(plugin) else 'GHC refuses', why='' if code == 124 else why.removeprefix(plugin)[:300])
    stops, why = linked(out, module or 'Main', [name]); r['link'] = round(time.time() - began - r['compile'], 1)
    if stops is None: return dict(r, verdict='the linker fails', why=why)
    if stops:
        r['stops'] = stops; cuts = forgiven(out, stops)
        if cuts is None: return dict(r, verdict='refused', lazily='not tried')
        again, why = linked(out, module or 'Main', [name], cuts)
        if again != []: return dict(r, verdict='refused', lazily='not tried', why=str(again or why)[:300])
        x = judged(t, d, out, name); return dict(r, verdict='refused', lazily=x.pop('verdict'), **x)
    return dict(r, **judged(t, d, out, name))
def judged(t, d, out, name):
    """compares the run of a linked program with GHC's files"""
    names = json.load(open(out + '/build/linked.json'))['found'].values(); r = {'exits': any(n == ['GHC.Internal.System.Exit', 'exitWith'] for n in names)}
    want = {s: open(f'{d}/{t[s]}', encoding='utf8', errors='replace').read() if t[s] != '-' else '' for s in ('stdout', 'stderr')}; began = time.time(); how, both, r['steps'] = performed(out, name, want['stdout'], t['exit'] != '0'); r['run'] = round(time.time() - began, 1); r['how'] = how
    if how in ('beyond', 'died'): return dict(r, verdict='no end', why='steps' if how == 'beyond' else 'time or memory')
    if how == 'stuck': return dict(r, verdict='reaches something without a meaning')
    if t['exit'] != '0':
        return dict(r, verdict='reaches something without a meaning, or writes something else' if how == 'writes something else' else 'right' if how == 'throws' and t['exit'] == '1' and not r['exits'] else 'status unknown' if how == 'throws' else 'different', why=f"exit {t['exit']}, {how}")
    if how != 'ends': return dict(r, verdict='exits, status unknown' if how == 'raise' and r['exits'] else 'throws where GHC does not', why=how)
    a, b = both; same = normal(a) == normal(want['stdout']); also = normal(b).split() == normal(want['stderr']).split()
    if t['remark'] == 'ignored': same = True
    if not same: at = next((i for i, (x, y) in enumerate(zip(a, want['stdout'])) if x != y), min(len(a), len(want['stdout']))); r['at'] = [a[max(0, at - 40):at + 60], want['stdout'][max(0, at - 40):at + 60]]
    return dict(r, verdict='right') if same and also else dict(r, verdict='different', why='stdout, here and in GHC: ' + repr(r['at']) if not same else 'stderr, here and in GHC: ' + repr((b, want['stderr']))[:300])

# the causes of a stop, by what the linker says about a name. The first rule
# that matches counts, so the order matters where a name matches two
CAUSES = [
  ('Double and Float', r'#?#?Double|Float|literal -?[\d.e]+##?|\*\*##|##|Numeric:show(E|F|G|H)|GHC\.Internal\.Float|fabs|sqrt|expm1'),
  ('a package that is not printed', r'@(?!base\b)'),
  ('a module of base outside ghc-internal', r'@base'),
  ('exceptions caught, masks', r'catch#|catchRetry|askExceptions|maskAsync|unmaskAsync|getMaskingState|maskUninterruptible|raiseUnderflow|raiseOverflow|raiseDivZero'),
  ('threads, MVar, STM', r'fork#|forkOn|MVar#|TVar#|atomically|retry#|killThread|ThreadId|threadStatus|yield#|delay#|listThreads|labelThread|threadLabel|ThreadId#|waitRead|waitWrite|noDuplicate|spark|par#|numSparks|PromptTag|control0|prompt#'),
  ('call stacks of the runtime, info tables', r'whereFrom|cloneMyStack|decodeStack|StackSnapshot|getCCSOf|getCurrentCCS|getSpark|InfoProv|ClosureInfo|unpackClosure|closureSize|clearCCS|traceEvent|traceMarker|setThreadAllocation'),
  ('arrays', r'Array#|Array\b|SmallArray|ByteArray'),
  ('IORef, ST', r'MutVar|runRW#|realWorld#'),
  ('weak pointers, stable names, compact', r'Weak#|StableName|StablePtr|compact|touch#|keepAlive#|mkWeak|finalize'),
  ('C and raw memory', r'foreign call|Addr#|FunPtr|nullAddr|Ptr|BCO|errno'),
  ('built into GHC, not yet read', r'built into GHC'),
  ('the plugin: a pattern or a literal', r'no form for the (pattern|literal)'),
  ('the plugin: another form', r'refused by the plugin'),
  ('names: two alike, or a bracket', r'has the same name in AnTT|a name with a bracket|module of this name'),
  ('a name that the module does not have', r'the module does not have it|not in primops'),
  ('another primitive operation', r'a primitive operation without a meaning')]
def cause(stop): return next((c for c, r in CAUSES if re.search(r, stop)), 'other')
def reason(t, r):
    """what the test program is told: passed, failed or none, and why"""
    v, why, late = r['verdict'], r.get('why', ''), r.get('lazily')
    if v == 'right':
        return 'passed', 'CONDITIONAL: only that it throws is checked, and not what GHC then writes on stderr' if t['exit'] != '0' else 'CONDITIONAL: what it writes on stdout is not compared, nor is it in GHC\'s testsuite' if t['remark'] == 'ignored' else ''
    # a text other than GHC's is a fault, whatever else in the program has no
    # meaning
    if 'different' in (v, late): return 'failed', 'different: ' + why
    if v == 'throws where GHC does not': return 'failed', 'different: ' + v
    if v == 'refused':
        but = {'right': ', though no run reaches it', 'reaches something without a meaning': '', 'reaches something without a meaning, or writes something else': '', 'not tried': ''}.get(late, f', and where that is left open: {late}')
        return 'failed', f'refused{but}: ' + '; '.join(c for c, _ in CAUSES + [('other', '')] if c in map(cause, r['stops']))
    return 'none' if v in ('no end', 'GHC takes too long') else 'failed', f'{v}: {why}' if why else v

def listed():
    keys = ['name', 'in', 'file', 'flags', 'exit', 'stdout', 'stderr', 'remark']; return [t for t in (dict(zip(keys, l.rstrip('\n').split('\t'))) for l in open(H + '/list.tsv', encoding='utf8') if l[:1] != '#') if t['in'] == 'in']
def asked(words, tests): return [t for t in tests if not words or any(t['name'].startswith(w) if w[-1:] == '/' else t['name'].split('.')[0] == w.split('.')[0] for w in words)]
def safely(t):
    try: return one(t)
    except Exception as e: return dict(name=t['name'], verdict='the script fails', why=f'{type(e).__name__}: {e}'[:300])
def rows(words):
    known = {n: (has, why) for n, has, why in (l.rstrip('\n').split('\t') for l in open(H + '/known.tsv') if l[:1] != '#')}
    def row(n, verdict, why):
        has, excuse = known.get(n, ('', '')); print('ghc-tests', n, verdict, ' '.join(why.split()), *['expected: ' + excuse] * (verdict != 'passed' and has != '' and has in why), sep='\t', flush=True)
    def mine(n):
        try: os.mkdir(os.environ['TAKEN'] + '/' + n.replace('/', '_')); return True
        except FileExistsError: return False
    if (not words or any(w.split('/')[0] == 'console' for w in words)) and mine('console'): console(row)
    for t in asked(words, listed()):
        if not mine(t['name']): continue
        if 'MISSING' in os.environ: print('ghc-tests', t['name'], 'failed', 'not run', 'expected: ' + os.environ['MISSING'], sep='\t', flush=True); continue
        r = safely(t); shutil.rmtree(f"{W}/out/{t['name'].replace('/', '_')}", ignore_errors=True); row(t['name'], *reason(t, r))
        with open(W + '/results.jsonl', 'a') as h: h.write(json.dumps(r) + '\n')
def report():
    got = {r['name']: r for r in map(json.loads, open(W + '/results.jsonl'))}; tests = listed(); got = [got[t['name']] for t in tests if t['name'] in got]; n = collections.Counter(r['verdict'] for r in got)
    print(f"{n['right']} of {len(tests)} tests are right" + (f', with {len(tests) - len(got)} not tried yet' if len(got) < len(tests) else ''), '\n'); [print(f'{k:6}  {v}') for v, k in n.most_common()]
    refused = [r for r in got if r['verdict'] == 'refused']; print('\nthe refused ones, run with every missing name as a run without a meaning:'); [print(f'{k:6}  {v}') for v, k in collections.Counter(r['lazily'] for r in refused).most_common()]
    sets = [frozenset(map(cause, r['stops'])) for r in refused]; by = collections.Counter(c for s in sets for c in s)
    print('\nwhat stops them: tests that have the cause, tests that have no other cause'); [print(f'{k:6} {sum(s == {c} for s in sets):5}  {c}') for c, k in by.most_common()]
    print('\nthe order of the causes that adds the most tests at each step:'); have = set()
    while rest := [c for c in by if c not in have]:
        c = max(rest, key=lambda c: (sum(s <= have | {c} for s in sets), by[c])); have.add(c); print(f'{sum(s <= have for s in sets):6}  + {c}')
    names = collections.Counter((cause(x), x.split(': ')[0]) for r in refused for x in set(r['stops'])); print('\nthe names of each cause that stop most:')
    for c, _ in by.most_common(): print('  ', c + ':', ', '.join(f'{x} {k}' for (d, x), k in names.most_common() if d == c)[:330])
    print('\nthe others, one by one:'); [print('  ', r['verdict'], '|', r['name'], '|', r.get('why', '')[:240]) for r in got if r['verdict'] not in ('right', 'refused')]

if __name__ == '__main__':
    signal.signal(signal.SIGTERM, stopped); what, *words = sys.argv[1:] or ['']
    if what == 'prepare': prepare()
    elif what == 'rows': rows(words)
    elif what == 'look': [print(json.dumps(safely(t))) for t in asked(words, listed())]
    elif what == 'report': report()
    else: sys.exit(__doc__)
