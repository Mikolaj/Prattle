#!/usr/bin/env python3
"""Converts examples of Liquid Haskell from the clones into plain modules with
properties in the form that Prattle uses, and tests these with QuickCheck on
GHC. Called by make.sh; use `python3 -I`.

usage: MADE=.. GHC_TREE=.. QUICKCHECK_DB=.. python3 -I convert.py WORD..

A WORD is a body of list.tsv, REPOSITORY/FILE up to its first dot, or a part
of REPOSITORY/FILE:NAME; `all` stands for all.

These variables divide the work or change it:

  DONE         a file with lines of earlier runs, whose modules are skipped
  FOR_SECONDS  after this time no further module begins
  TAKEN        a folder where several runs, one on each CPU, record what
               each of them has taken, so that no other one takes it too
  SLOW         the factor for each time limit
  PROGRAMS=no  leaves out the machine of Prattle

For each example there are two lines on standard output: `liquid-property`,
its name, passed or failed, and why; then `liquid-program`, see programs.py.

The files for module N of the list are under MADE/liquid/N: the program
without annotations, NAMEProps.hs with a property for each example and with
the measures that only annotations define, and Main.hs. No converted file is
kept in the repository.
"""
import contextlib, glob, hashlib, io, os, re, shutil, subprocess, sys, time
here = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, here); kit = os.path.dirname(here)
import lh
from gather import DATA, IMPORT, folder, gather, imports, memo, module, planted, records, source, under, waived
import programs
MADE = os.environ['MADE']; GHC = os.environ['GHC_TREE'] + '/_build/stage1/bin/ghc'; OUT = f'{MADE}/liquid'; STORE = os.environ['QUICKCHECK_DB']
# this linker takes half the time
MACHINE = os.environ.get('PROGRAMS') != 'no'; GOLD = ['-optl-fuse-ld=gold'] * bool(shutil.which('ld.gold'))
SLOW = float(os.environ.get('SLOW') or 1)
# where GHC looks for the modules that the tests import, as in make.sh
HARNESS = f'{here}/noting:{here}:{kit}/checked/properties/harness:{kit}/checked/properties'
say = lambda *a: print(*a, file=sys.stderr, flush=True)
def mine(what):
    """whether this run takes a module or a case, which it does if no other run
    has taken it
    """
    if 'TAKEN' not in os.environ: return True
    try: os.mkdir(os.path.join(os.environ['TAKEN'], re.sub(r'\W', '_', str(what)))); return True
    except FileExistsError: return False
def one_of(name):
    """selects one unit of a package that the database may have several times,
    which GHC would call ambiguous
    """
    units = sorted(glob.glob(f'{STORE}/{name}-[0-9]*.conf'), key=lambda f: [int(x) for x in re.findall(r'\d+', os.path.basename(f)[len(name):].rsplit('-', 1)[0])]); return ['-hide-package', name, '-package-id', os.path.basename(units[-1])[:-len('.conf')]] if units else []
ONE = [x for n in ('vector', 'primitive', 'hashable', 'unordered-containers', 'random') for x in one_of(n)]

def ghc(*args):
    t = time.time(); c = os.times(); line = [f'{kit}/checked/on', GHC, '-package-env', '-', '-package-db', STORE, '-v0', '-O0', '-fno-omit-yields', '-package', 'containers', *GOLD, *ONE, *args]
    try: r = subprocess.run(line, capture_output=True, text=True, errors='replace', timeout=900 * SLOW)
    except subprocess.TimeoutExpired: r = subprocess.CompletedProcess(line, 1, '', 'error: GHC did not finish within 900 s')
    if 'TIMES' in os.environ: e = os.times(); say(f'  ghc {os.path.basename(args[-1])}: {time.time() - t:.1f} s, of the CPU {e[2] - c[2] + e[3] - c[3]:.1f} s')
    return r
# Without `-fno-omit-yields` a loop that allocates no memory cannot be
# interrupted, and each time limit of a test would then be that of its process.
#
# GHC recompiles a module if a folder of include files is a different one, and
# `-outputdir` sets one: the harness in `ready` would be compiled for each
# program
def cleaned(d):
    """keeps the source files of a module, for a later look, and deletes the
    rest
    """
    shutil.rmtree(f'{d}/o', ignore_errors=True)
    for f in glob.glob(f'{d}/Main*'):
        if not f.endswith('.hs'): os.remove(f)
def included(d): return [f'-I{d}/include'] * os.path.isdir(f'{d}/include')
def into(d): return [x for k in ('-odir', '-hidir', '-dumpdir') for x in (k, f'{d}/o')]
def first_error(text): return ' '.join(re.sub(r'(?s).*?error:', '', text, count=1).split())[:200] or 'no message'

# ---- the program

def compiled(d, name, mods):
    """compiles the program, in the older or the newer dialect; returns a reason
    if GHC refuses it
    """
    for language in ('Haskell2010, NPlusKPatterns, FlexibleContexts, UndecidableInstances', 'GHC2021, FlexibleContexts, UndecidableInstances'):
        for n, _ in mods:
            f = under(d, n); s = re.sub(r'\A\{-# LANGUAGE [^#]* #-\}\n', '', open(f).read())
            open(f, 'w').write('{-# LANGUAGE ' + ', '.join(x for x in [language, open(f + '.asked').read()] if x) + ' #-}\n' + s)
        r = ghc('-w', '-ddump-types', '-ddump-to-file', f'-i{d}', *included(d), *into(d), '-no-link', under(d, name))
        if not r.returncode:
            for n, f in mods:
                M = module(f); t = next((open(g).read() for g in glob.glob(f'{d}/**/*.dump-types', recursive=True) if g[len(d) + 1:-len('.dump-types')].replace('/', '.') == n), '')
                for m in re.finditer(r"(?m)^  ([a-z_][\w']*|\([^\w\s]+\)) ::((?:.*\n)(?:   .*\n)*)", t.partition('TYPE SIGNATURES')[2]):
                    if m[1].strip('()') not in M.hsig: M.found[m[1].strip('()')] = re.sub(r'^forall [^.]*\. ?', '', ' '.join(m[2].split()))
            return None
    return first_error(r.stderr)

def preprocessed(d, mods):
    """the imports of the program that apply to this GHC, for the module of the
    properties: each module without the lines for the preprocessor
    """
    for n, _ in mods:
        f = under(d, n)
        if re.search(r'(?m)^#', open(f).read()):
            r = ghc('-E', '-cpp', *included(d), '-o', f'{f}.pp', f)
            if not r.returncode: s = re.sub(r'(?m)^(#|\{-# LINE).*\n', '', open(f'{f}.pp').read()); open(f, 'w').write(s)

# ---- the properties

WORDS = {'+': 'plus', '-': 'minus', '*': 'times', '/': 'slash', '<': 'less', '>': 'more', '=': 'is', '.': 'dot', '&': 'and', '|': 'or', '!': 'at', '?': 'ask', '^': 'power', '%': 'percent', ':': 'colon', '$': 'dollar', '#': 'hash', '@': 'whole', '\\': 'without', '~': 'like'}
def called(name): return 'p_' + (name if re.match(r"[\w']+$", name) else '_'.join(WORDS.get(c, c if c.isalnum() else 'x') for c in name))

def translated(rows, sigs, eta, more=(), modes={}):
    given = rows + list(more) + [f'sig\t{i}\t{n}\t{called(n)}\t{eta.get(i, 0)}\t{modes.get(i, "exact")}\t' + re.sub(r'\s*\n\s*', '\1', t.strip().replace('\t', ' ')) for i, (n, t) in sigs.items()]
    r = subprocess.run([f'{kit}/checked/on', f'{OUT}/translate'], input='\n'.join(given) + '\n', capture_output=True, text=True, timeout=600 * SLOW)
    if r.returncode: raise RuntimeError('Translate: ' + r.stderr[:300])
    return [l.split('\t') for l in r.stdout.split('\n') if l]

@memo
def exported(f): return {w for l in re.findall(r"(?m)^([a-z][\w', ]*) ::", open(f'{here}/{f}.hs').read()) for w in l.split(', ')} | (set(CLASSES) if f == 'Liquid' else set())
# classes, by their methods
CLASSES = {'Given_': 'Given_', 'over': 'Divided', 'comes': 'Comes', 'same': 'Same', 'exact_': 'Exact'}
# measures of Liquid Haskell for types of the library
MEASURES = {'isJust': 'Data.Maybe', 'fromJust': 'Data.Maybe', 'isNothing': 'Data.Maybe', 'isLeft': 'Data.Either', 'isRight': 'Data.Either'}

PROGRAM = []  # the modules of the program that was converted last
WORD = re.compile(r"[a-z_][\w']*|[-!#$%&*+./<=>?@\\^|~:]+")
def binds(text):
    """the names that are bound by patterns in the equations of a function,
    anywhere in it: there none of them is a function of another module. A
    name that is a function elsewhere in the same text is lost too
    """
    out, last = set(), 0
    # each of them ends a pattern, or a guard
    for m in re.finditer(r"->|<-|(?<![-!#$%&*+./<=>?@\\^|~:])=(?![-!#$%&*+./<=>?@\\^|~:])", text):
        left = text[last:m.start()]; last = m.end(); cut = list(re.finditer(r"\n|;|\\|\||\{|(?<![\w'])(?:of|let|where|do)(?![\w'])", left))
        if cut: left = left[cut[-1].end():]
        if cut and cut[-1][0] == '|' and m[0] != '<-': continue
        if m[0] == '<-':
            depth = 0
            for i in range(len(left) - 1, -1, -1):
                depth += (left[i] in ')]') - (left[i] in '([')
                if depth < 0 or depth == 0 and left[i] == ',': left = left[i + 1:]; break
        out |= {w for w in WORD.findall(left) if w[0].isalpha()}
    return out
def reflected(M): return {lh.bare(m[1]): lh.bare(m[2]) for k, _, t in M.notes if k == 'assume' and (m := re.match(r'reflect\s+(\S+)\s+as\s+(\S+)', t.strip()))}
def leans(M, name, said=''):
    """what the claim rests on that Liquid Haskell takes on trust. This is about
    the functions of the program that this one calls, directly or through
    others, or that the statement of a theorem names: that a `lazy` function
    terminates, that a function with an assumed signature meets it, and that
    a function equals the other one of an `assume reflect`
    """
    seen, todo, out = {(M, name)}, [(M, WORD.findall(said))] if said else [(M, name)], []
    while todo:
        N, f = todo.pop(); words = f if isinstance(f, list) else [w for w in WORD.findall(N.body.get(f, '')) if w == f or w not in binds(N.body[f])]
        for g in dict.fromkeys(words):
            if (P := next((P for P in [N] + PROGRAM if g in reflected(P)), None)) and not (N is P and f == reflected(P)[g]): out.append(f'it relies on what is assumed of `{g}`, that it is `{reflected(P)[g]}`')
            O = next((O for O in [N] + PROGRAM if g in O.body), None)
            if O and (O, g) not in seen:
                seen.add((O, g)); todo.append((O, g))
                if any(k == 'lazy' and g in ns for k, ns, _ in O.notes): out.append('that it ends')
                if any(k == 'assume' and g in ns for k, ns, _ in O.notes): out.append(f'it relies on the signature that is assumed for `{g}`')
    return list(dict.fromkeys(out))
def ours(M, name, text):
    """what the property claims about this program and the signature does not,
    if the property runs the program, and what it rests on that is assumed
    about others. For a theorem: that Liquid Haskell checks it at all, and
    that the functions in its statement terminate where their modules do not
    claim it
    """
    said = text.replace('\1', '\n').partition('=')[2]
    if re.search(rf"(?<![\w'.]){re.escape(name)}(?![\w'])", said): return waived(M, name) + [w for w in leans(M, name) if w not in waived(M, name)]
    words = set(WORD.findall(said)); return [w for w in waived(M, name) if w.startswith('that its program')] + ['that it ends'] * any('that it ends' in waived(N, f) for N in [M] + PROGRAM for f in words & set(N.body)) + [w for w in leans(M, name, said) if 'what is assumed of' in w]
def as_said(w): return w if w.startswith('it relies') else f'ours: {w}'

def shown_property(M, r, sig, given):
    """a property as Translate.hs printed it, with the context and the types
    that GHC found for its wildcards
    """
    t = r[2].replace('\1', '\n')
    if given:
        ctx, wild = given; first, _, rest = t.partition('\n'); first = re.sub(r':: \(.*?_\) => ', lambda m: ':: ' + ctx, first, count=1)
        for w in wild: first = re.sub(r'(?<=[ (])_(?=[ )])', lambda m: w, first, count=1)
        t = first + '\n' + rest
    return '-- ' + sig[0] + ' :: ' + ' '.join(sig[1].split()) + '\n' + ''.join(f'-- {w}\n' if w.startswith('it relies') else f'-- ours, and not in the signature: {w}\n' for w in ours(M, sig[0], r[2])) + ''.join(f'-- not as in the signature: {w}\n' for w in NOTES.get(r[1], [])) + t

# for the module that was converted last: {example: what its property says
# differently from the signature}
NOTES = {}
PLAIN = 'sums, differences and products are computed with the numbers of GHC'
def props(name, code, mods, said, sigs, dropped, equal, without, given):
    """the text of the module of properties, and for each of its lines what it
    belongs to
    """
    texts, foreign = {}, []; values = {n for _, f in mods for n in module(f).body}; marked = {n for _, f in mods for k, ns, _ in module(f).notes if k in ('measure', 'reflect', 'inline', 'axiomatize', 'define') for n in ns}
    for r in said:
        if r[0] == 'helper' and r[1] not in dropped: texts.setdefault(r[2], r[3])
        if r[0] == 'foreign' and r[1] not in dropped and r[2] not in foreign and r[2] not in KNOWN: foreign.append(r[2])
    blocks = [(('eq', t), f'deriving stock instance _ => Eq {t}') for t in equal] + [(('foreign', t), f'type Of_{re.sub(chr(92) + "W", "_", t)} = {t}') for t in foreign] + [(('helper', n), t.replace('\1', '\n')) for n, t in texts.items()]
    blocks += [(('instance', (r[1], r[2])), r[3].replace('\1', '\n')) for r in said if r[0] == 'instance' and (r[1], r[2]) not in without] + [(('property', r[1]), shown_property(module(mods[0][1]), r, sigs[r[1]], given.get(r[1]))) for r in said if r[0] == 'property' and r[1] not in dropped]
    if fixed := [(('given', r[1]), r[2].replace('\1', '\n')) for r in said if r[0] == 'given' and r[1] not in dropped and ('given', r[1]) not in without]: blocks += [(('', ''), '-- How the tests are drawn where a premise fixes an argument by an equation: it gets this value.')] + fixed
    words = set(re.findall(r"[A-Za-z_][\w']*", '\n'.join(re.sub(r'(?m)^--.*', '', b) for _, b in blocks)))
    sets = 'LiquidSets' if any('Data.Set' in imports(module(f).code) for _, f in mods) else 'LiquidElements'
    # the logic has names of its own. Where the program has the same name, the
    # one of the program is hidden, but `len` is the one of the program if an
    # annotation says so
    logic = {f: sorted(exported(f) & words - ({'len'} & values & marked)) for f in ('Liquid', sets)}; hidden = ', '.join(['is', 'each', '(==>)', '(/\\)'] + ['fplen'] * ('fplen' in values) + [h if re.match(r'\w', h) else f'({h})' for h in sorted(HIDDEN)] + [w for ws in logic.values() for w in ws]); local = [n for n, _ in mods]
    def apart(i):
        m = IMPORT.match(i)
        if not m or m[2] not in local: return i
        if m[5]: return i[:i.rindex(')')] + f', {hidden})'
        return i + f' hiding ({hidden})' if not m[6].strip() else re.sub(r'\((==>|/\\\\)\)\s*,|,\s*\((==>|/\\\\)\)', '', i)
    head = ['{-# LANGUAGE GHC2024, PartialTypeSignatures, LiberalTypeSynonyms, UndecidableInstances, MagicHash #-}', f'module {name.replace(".", "_")}Props where', '', *[apart(m[0].rstrip()) for m in IMPORT.finditer(code)], apart(f'import {name}'), *[f'import qualified {n}' for n in local], 'import Say (Say, is, each, (/\\))', 'import Stops ((==>))']
    if any(re.match(r'Foreign\b|GHC\.(Foreign)?Ptr|Data\.ByteString', i) for _, f in mods for i in imports(module(f).code)): head.append('import LiquidBuffers')
    # for its instances
    if any(re.match(r'Data\.(Map|Set)\b', i) for _, f in mods for i in imports(module(f).code)): head.append('import LiquidSets ()')
    head += [f'import {f} ({", ".join(CLASSES[w] + " (..)" if w in CLASSES else w for w in ws)})' for f, ws in logic.items() if ws] + [f'import {m} ({w})' for w, m in MEASURES.items() if w in words - values]
    # the program may hide the operators with which the conditions are written
    if any(m[2] == 'Prelude' for m in IMPORT.finditer(code)):
        own = values | {n for _, f in mods for c in module(f).decls for n in re.findall(r'\(([^\w\s()]+)\)\s*::', c)}
        head.append('import Prelude (' + ', '.join(['Bool (..)', 'Eq', 'Ord', 'Int', 'Integer'] + [f'({o})' for o in '== /= < <= > >= + - * && ||'.split() if o not in own] + ['not'] * ('not' not in own)) + ')')
    # the names that the program defines are meant, not those of the Prelude
    elif own := sorted(n for n in module(mods[0][1]).body if n in words or not re.match(r"[\w']+$", n) and any(n in b for _, b in blocks)):
        head.append('import Prelude hiding (' + ', '.join(n if re.match(r"[\w']+$", n) else f'({n})' for n in own) + ')')
    if 'Natural' in words: head.append('import Numeric.Natural (Natural)')
    head = '\n'.join(head); at = {}; n = head.count('\n') + 2; body = []
    for k, b in blocks:
        body.append('\n' + b); n += 1
        for _ in range(b.count('\n') + 1): at[n] = k; n += 1
    return head + '\n' + '\n'.join(body) + '\n', at
KNOWN = 'Int Integer Bool Char Double Float String Maybe Either Ordering IO [] ()'.split()

def messages(text, file):
    "(line, whether it is an error or a deferred one, message) for each message about this file"
    for m in re.finditer(r'(?ms)^(\S+?):(?:(\d+):\d+(?:-\d+)?|\((\d+),\d+\)-\(\d+,\d+\)): (error|warning):([^\n]*\n.*?)(?=^\S|\Z)', text):
        if m[1].endswith(file): yield int(m[2] or m[3]), m[4] == 'error' or 'deferred' in m[5] or '-Wtyped-holes' in m[5], ' '.join(re.sub(r'\n\s+\|.*', '', m[5], flags=re.S).split())

def missing_eq(mods):
    """the data types of the program without `Eq`, except those with a function
    inside
    """
    # an instance may be in another module than its type
    out = []; inst = ' '.join(c for _, f in mods for c in module(f).decls if c.startswith('instance'))
    for n, f in mods:
        if n.startswith('Language.Haskell.Liquid'): continue
        M = module(f)
        for c in M.decls:
            m = DATA.match(c)
            if m and not re.search(r'deriving[^=]*\bEq\b', c) and not re.search(rf'\bEq\b[^\n]*\b{m[2]}\b', inst) and '->' not in c.split('=', 1)[-1]:
                vs = re.findall(r"\(([a-z]\w*)\s*::|(?<![\w(])([a-z_][\w']*)", m[3]); name = m[2] if n == mods[0][0] else f'{n}.{m[2]}'; out.append('(' + ' '.join([name] + [a or b for a, b in vs]) + ')' if vs else name)
    return list(dict.fromkeys(out))

def own_helpers(said, modes):
    """gives separate names to the tests for types that an example needs when it
    does its sums in another way: such a test differs from the test of the
    same name for the other examples
    """
    out = []
    for r in said:
        if (m := modes.get(r[1])) and (ns := {q[2] for q in said if q[0] == 'helper' and q[1] == r[1] and q[2].startswith('ok')}):
            r = r[:2] + [re.sub(r"(?<![\w'.])(" + '|'.join(map(re.escape, sorted(ns, key=len, reverse=True))) + r")(?![\w'])", rf'\1_{m}', x) for x in r[2:]]
        out.append(r)
    return out

# what `guard` has defined in the program and the module of the properties also
# defines
HIDDEN = set()
# (number of the module, function): why the function has no guard in a wrong
# program
unguarded = {}
def converted(i, repo, path, sigs, hand, change=None, wrong=False):
    """writes the program and the properties of a module, or of one with
    a change (gather.planted). Returns (folder, its name, its modules,
    {example: property}, {example: why not}, {example: text of the property})
    """
    d = f'{OUT}/{i}'; shutil.rmtree(d, ignore_errors=True); os.makedirs(d); name, mods = gather(repo, path, d); none = lambda why: (d, None, [], {}, {k: why for k in sigs}, {})
    if not name: return none('GHC refuses: ' + mods)
    if os.path.isdir(f'{OUT}/ready'): shutil.copytree(f'{OUT}/ready', f'{d}/o')
    if change and (why := planted(d, *change)): return none(why)
    file = f'{name.replace(".", "_")}Props.hs'; why = compiled(d, name, mods); PROGRAM[:] = [module(f) for _, f in mods]
    if why: return none('GHC refuses: ' + why)
    rows = records(mods); eta, given, modes = {}, {}, {}; said = translated(rows, sigs, eta)
    for n, (part, reason) in hand.items(): said = [r for r in said if r[1] != n] + [['property', n, part.replace('\n', '\1')] if part else ['no', n, reason]]
    preprocessed(d, mods)
    HIDDEN.clear()
    if wrong: unguarded.update({(i, k): w for k, w in guard(d, name, mods).items()})
    code = open(under(d, name)).read(); equal, without = missing_eq(mods), set(); dropped = {r[1]: 'not converted: ' + r[2] for r in said if r[0] == 'no'}
    def drop(kind, n, why):
        """drops all examples that need this helper or this type"""
        new = [r[1] for r in said if r[0] == kind and r[2] == n and r[1] not in dropped]; dropped.update((k, 'not converted: ' + why) for k in new); return bool(new)
    empty = {n for _, f in mods for n in module(f).empty}; within = set(empty)
    while more := {c.split()[1] for _, f in mods for c in module(f).decls if re.match(r'(data|newtype|type)\s+[A-Z]', c) and within & set(re.findall(r"[A-Z][\w']*", c))} - within: within |= more
    def noted():
        NOTES.clear()
        for r in said:
            if empty and r[0] == 'property' and within & set(re.findall(r"[A-Z][\w']*", r[2])): NOTES[r[1]] = [f'the program has no value of the type {n}, and three are made here' for n in sorted(empty)]
        for r in said:
            if r[0] == 'note': NOTES.setdefault(r[1], []).append(r[2])
        for k, m in modes.items():
            if m == 'plain' and PLAIN not in NOTES.get(k, []): NOTES.setdefault(k, []).append(PLAIN)
    for turn in range(30):
        noted(); redo = set(); text, at = props(name, code, mods, said, sigs, dropped, equal, without, given); open(f'{d}/{file}', 'w').write(text)
        r = ghc('-Wpartial-type-signatures', '-fdefer-type-errors', '-Wdeferred-type-errors', '-Wdeferred-out-of-scope-variables', f'-i{d}:{HARNESS}', *included(d), *into(d), '-no-link', f'{d}/{file}')
        ms = list(messages(r.stderr, file)); hard = r.returncode; again = False; wild = {}
        for line, _, m in ms:
            if (at.get(line) or ('', ''))[0] != 'given' and (w := re.search(r'Found type wildcard \u2018_\u2019 standing for \u2018(.*?)\u2019', m)): wild.setdefault((at.get(line) or ('', ''))[1], []).append('(' + w[1] + ')' if '->' in w[1] else w[1])
        for line, isbad, m in ms:
            kind, k = at.get(line) or at.get(line + 1) or ('', '')
            if c := re.search(r'extra-constraints wildcard standing for \u2018(.*?)\u2019', m):
                cs = [x for x in re.split(r',\s*(?![^(]*\))', re.sub(r'^\((.*)\)$', r'\1', re.sub(r'\(\) :: Constraint', '', c[1]))) if x]; odd = [x for x in cs if not re.match(r"^[\w.]+ [a-z][\w']*$", x)]
                if odd and kind == 'property': isbad = True; m = 'No instance for ' + odd[0]
                elif not hard and kind == 'property' and k not in given:
                    old = re.search(r':: \((.*?)_\) => ', next(r[2] for r in said if r[0] == 'property' and r[1] == k))[1]; cs = [x for x in old.split(', ') if x] + [x for x in cs if x not in old]
                    given[k] = ((f'({", ".join(cs)})' if len(cs) > 1 else cs[0]) + ' => ' if cs else '', wild.get(k, [])); again = True
            if not isbad: continue
            # numbers of a type that has no counterpart in the logic, or of two
            # types in one comparison
            if (to := 'wide' if re.search(r'match (expected )?type .(Int|Word|Natural)\w*. with (actual type )?.(Int|Word|Natural)', m) else 'plain' if re.search(r'Exact|exact_', m) else '') and kind in ('property', 'helper'):
                these = ({k} if kind == 'property' else {r[1] for r in said if r[0] == kind and r[2] == k}) - set(dropped) - set(hand); new = {x for x in these - redo if modes.get(x) != 'plain'}
                if new: modes.update({x: 'plain' if x in modes else to for x in new}); redo |= new; again = True; [given.pop(x, None) for x in new]; continue
                # this is GHC's second message about it
                if these and these <= redo: continue
            m = re.sub(r'^\[GHC-\d+\]( \[-W[^\]]*\])?( \(deferred[^)]*\))? ', '', m)
            if kind == 'eq':
                if k in equal: equal.remove(k); again = True
            elif kind in ('instance', 'given'):
                if (x := k if kind == 'instance' else (kind, k)) not in without: without.add(x); again = True
            elif kind == 'foreign': again |= drop(kind, k, f'the program has no type {k}')
            elif kind == 'helper': again |= drop(kind, k, f'{k}: {m[:200]}')
            elif kind == 'property' and re.search(r'(No instance for|Could not deduce) .?\(?(?:Eq|Comes|Same) \(?[^\u2019]*->', m) and eta.get(k, 0) < 3 and k not in hand: eta[k] = eta.get(k, 0) + 1; redo.add(k); again = True; given.pop(k, None)
            elif kind == 'property' and k not in dropped: dropped[k] = 'not converted: ' + m[:220]; again = True
            elif not kind: say(f'  {i} {path}: {m[:200]}')
        if redo:
            said = [r for r in said if r[0] == 'instance' or r[1] not in redo] + own_helpers([r for r in translated(rows, {k: s for k, s in sigs.items() if k in redo}, eta, (), modes) if r[0] != 'instance'], modes); dropped.update((r[1], 'not converted: ' + r[2]) for r in said if r[0] == 'no' and r[1] in redo)
        if hard and not again: return none('not converted: ' + first_error(r.stderr))
        if not again: break
    ps = {k: called(k) for k in sigs if k not in dropped}; ps.update({f'{k} (corrected)': called(k) + '_corrected' for k in hand if k in ps and called(k) + '_corrected ::' in hand[k][0]})
    return d, name, mods, ps, dropped, {r[1]: r[2] for r in said if r[0] == 'property'}

# ---- the programs that Liquid Haskell refuses

def needing(M):
    """{name: type} for the functions of a module that have a signature, which
    may be only assumed, and a definition at the left margin
    """
    out = {}
    for k, ns, t in M.notes:
        if k == 'assume' and '::' in t:
            for n in ns: out.setdefault(n, t.split('::', 1)[1])
    out.update(M.sigs)
    return {n: t for n, t in out.items() if n in M.body}

def guard(d, name, mods):
    """puts a guard in front of each function whose signature has
    conditions. The guard stops where a call does not meet them: the mistake
    of a wrong program is often a call. The function itself gets another
    name. GHC may refuse a guard, for example where a condition compares
    values of any type, and the guard is then left out. Returns what has no
    guard, with the reason
    """
    without, texts, helpers, before = {}, {}, {}, {n: open(under(d, n)).read() for n, _ in mods}; values = {n for _, f in mods for n in module(f).body}
    for j, (n, f) in enumerate(mods):
        sigs = needing(module(f)); own = {g: 'own_' + (g if re.match(r"[\w']+$", g) else f'op{i}') for i, g in enumerate(sigs)}; rows = records([mods[j]] + mods[:j] + mods[j + 1:])
        for r in translated(rows, {}, {}, [f'guard\t{g}\t{own[g]}\t' + re.sub(r'\s*\n\s*', '\1', t.strip().replace('\t', ' ')) for g, t in sigs.items()]) if sigs else []:
            if r[0] == 'helper': helpers.setdefault((n, r[1]), {})[r[2]] = r[3].replace('\1', '\n')
            if r[0] == 'unguarded': without[r[1]] = r[2]
            if r[0] == 'guard': texts[n, r[1]] = (own[r[1]], r[2])
        # a helper in two modules would be ambiguous where one imports the other
        if j:
            for k in [k for k in texts if k[0] == n and helpers.get(k)]: without[k[1]] = 'a condition that uses helpers, in an imported module'; del texts[k]
    for turn in range(12):
        at = {}
        for n, f in mods:
            mine = {g: t for (m, g), t in texts.items() if m == n}; M = module(f)
            if not mine: open(under(d, n), 'w').write(before[n]); continue
            out = []
            for c in re.split(r'(?m)^(?=[^\s#])', before[n]):
                g = lh.defined(c) if c.strip() and not lh.SIG.match(c) else None; new = g in mine and lh.renamed(c, g, mine[g][0]); out.append(new or c)
                if g in mine and not new: without[g] = 'a definition of another form'; texts.pop((n, g), None); at = None; break
            if at is None: break
            tail = [(None, f'{own} :: {M.hsig[g]}') for g, (own, _) in mine.items() if g in M.hsig] + [(g, t) for g, (_, t) in mine.items()] + [(g, t) for g in mine for h, t in helpers.get((n, g), {}).items()]
            tail = list({t: (g, t) for g, t in reversed(tail)}.values()); words = set(re.findall(r"[A-Za-z_][\w']*", '\n'.join(t for _, t in tail)))
            sets = 'LiquidSets' if any('Data.Set' in imports(module(f_).code) for _, f_ in mods) else 'LiquidElements'
            use = ['import Say (is, each, (/\\))', 'import Stops ((==>))'] + [f'import {m} ({", ".join(CLASSES[w] + " (..)" if w in CLASSES else w for w in ws)})' for m in ('Liquid', sets) if (ws := sorted(exported(m) & words - values))]
            code = re.sub(r'(?ms)^(\s*module\s.*?\bwhere\b[^\n]*\n)', lambda m: m[1] + '\n'.join(use) + '\n', ''.join(out), count=1); line = code.count('\n') + 1
            for g, t in tail:
                for _ in range(t.count('\n') + 1): line += 1; at[n, line] = g
            open(under(d, n), 'w').write(code + '\n' + '\n'.join(t for _, t in tail) + '\n')
        if at is None: continue
        r = ghc('-w', f'-i{d}:{HARNESS}', *included(d), *into(d), '-no-link', under(d, name))
        if not r.returncode: HIDDEN.update(w for n, g in texts for h, t in helpers.get((n, g), {}).items() if n == name for w in [h] + re.findall(r'^class (\w+)', t)); return without
        bad = {(n, at.get((n, line + k))) for n, _ in mods for line, isbad, _ in messages(r.stderr, under(d, n)) if isbad for k in (0, 1)}; gone = [k for k in texts if k in bad]
        for k in gone: del texts[k]; without[k[1]] = 'GHC refuses it: ' + first_error(r.stderr)[:80]
        if not gone: break
    for n, t in before.items(): open(under(d, n), 'w').write(t)
    r = ghc('-w', f'-i{d}', *included(d), *into(d), '-no-link', under(d, name)); return {**without, '': 'no guard: ' + first_error(r.stderr)[:80]} if texts else without

# ---- the tests

def tested(d, name, ps, funs, waive, file=None, more='', wrong=()):
    """Returns {property: [(at, answer, what was said)]}, and small cases of
    these properties and of the functions FUNS as Cases.hs prints them.

    WAIVE maps a property to what nothing claims about it, `end` or `cases`:
    a test that does not terminate, or for which a case is missing, is then
    skipped. A property without an answer in time is tested once more,
    at small values only. FILE, in the folder MORE, is the module of the
    properties if it is another one. WRONG has those of the properties that
    should be refuted, by small values if these are enough.
    """
    file = file or name.replace('.', '_') + 'Props'; out = {}; props_ = next((f for f in (f'{d}/{file}.hs', f'{more}/{file}.hs') if os.path.exists(f)), None); made = set(re.findall(r"(?m)^given_(p_[\w']*) ::", open(props_).read())) if props_ else set(); drawn_as = lambda p: 'given_' * (p in made) + p
    quoted = ["'" + f'P.{f}' if re.match(r"[\w']+$", f) else f"'(P.{f})" for f in funs]
    def build(some, exe, fs):
        q = ', '.join("'" + p for p in some); to_test = ', '.join("'" + drawn_as(p) for p in some)
        open(f'{d}/{exe}.hs', 'w').write(f'''{{-# LANGUAGE GHC2024, TemplateHaskell, UndecidableInstances #-}}
module Main (main) where
import {file}
import qualified {name} as P
{'import Cases' * MACHINE}
import Check
import Drawn (instancesFor)
import Language.Haskell.TH (Info (..), Type (ConT), reify)
import System.Environment (getArgs, withArgs)

concat <$> sequence [mapM reify [{', '.join([q] + fs)}] >>= \\is -> instancesFor (ConT ''Bool : [t | VarI _ t _ <- is])]

main :: IO ()
-- not at `Rough`: `=` of the logic tells all values apart, `==` there does not
main = getArgs >>= \\case
{f'  ["cases"] -> cases 5 ($(claims [{q}]) ++ $(values [{", ".join(fs)}]))' * MACHINE}
  seed : count : seconds : range : wanted -> withArgs [seed, count, seconds] (checks "" [if range == "small" then One n ty small small else One n ty gen small | One n ty gen small <- $(properties [{to_test}]), ty /= "Rough", n `elem` wanted])
  _ -> pure ()
''')
        # the `bytestring` of GHC has C functions with the same names
        r = ghc('-w', f'-i{d}:{more or d}:{HARNESS}', *included(d), *into(d), '-package', 'QuickCheck', '-package', 'template-haskell', '-with-rtsopts=-M800m -Mgrace=600m', '-o', f'{d}/{exe}', f'{d}/{exe}.hs', *(sorted(glob.glob(f'{d}/cbits/*.c')) + ['-optl-Wl,--allow-multiple-definition'] * os.path.isdir(f'{d}/cbits')))
        return first_error(r.stderr) if r.returncode else None
    def drawn(exe):
        try: return subprocess.run([f'{kit}/checked/on', f'{d}/{exe}', 'cases'], capture_output=True, text=True, errors='replace', timeout=100 * SLOW).stdout
        except subprocess.TimeoutExpired: return ''
    def ran(exe, some, small=False, tame=False):
        """runs these properties; those without a result are run again, one at a
        time. TAME: `tame` for small numbers only; `near` for numbers up to
        6; `rare` for these too, with more tries for fewer tests
        """
        rare = tame == 'rare'
        try: r = subprocess.run([f'{kit}/checked/on', f'{d}/{exe}', '81', '100' if rare else '500', '1', 'small' if small else 'all', *map(drawn_as, some)], capture_output=True, stdin=subprocess.DEVNULL, text=True, errors='replace', timeout=SLOW * (30 if rare else 90 + 45 * len(some)), env={**os.environ, 'CHECKING': ' '.join(['wide alike endless shapes', *(f'waive:{w}' for w in waive.get(some[0], '').split()), *(['near', 'ratio:5000'] if rare else [tame] if tame else [])])})
        except subprocess.TimeoutExpired as e: text = (e.stdout or b'').decode(errors='replace')
        else:
            text = r.stdout
            if r.returncode not in (0, 3) and len(some) == 1 and (e := re.search(r'Uncaught exception [^\n]*\s*(.*?)\n', r.stderr)): text += f'.{some[0]}: FAILED, the test itself stopped: {e[1]}\n'
            # the exception came when the time limit had just ended the run
            if small and r.returncode == 251 and some[0] in wrong and len(some) == 1: text += f'.{some[0]}: no answer, not within the memory, so GHC ended the test\n'
        for l in text.split('\n'):
            if m := re.match(r"\.(?:given_)?(p_[\w']*)(?: at (\w+))?: (passed|FAILED|idle|silent|no answer), (.*)", l): out.setdefault(m[1], []).append((m[2] or '', 'FAILED' if m[3] == 'no answer' else m[3], (f'at small values only, {small}: ' if small and m[1] not in wrong else 'with numbers up to 6 only, for lack of time: ' if tame == 'near' else 'with numbers up to 6 only, since the others seldom meet the premise: ' if rare else '') + ('no answer, ' if m[3] == 'no answer' else '') + m[4]))
        for p in some:
            if p not in out: ran(exe, [p], small, tame) if len(some) > 1 else out.setdefault(p, [('', 'FAILED', 'no end: the test ran out of time or memory')])
        for p in [] if small or tame else some:
            late = any(NO_END.search(a[2]) for a in out[p] if a[1] == 'FAILED')
            idle = not any(a[1] == 'FAILED' for a in out[p]) and any(a[1] in ('idle', 'silent') for a in out[p])
            if p not in wrong and (late or idle):
                before = out.pop(p); first = next((a[2][:80] for a in before if NO_END.search(a[2])), ''); settled = lambda: p in out and (all(a[1] == 'passed' for a in out[p]) or any(a[1] == 'FAILED' and not NO_END.search(a[2]) for a in out[p]))
                ran(exe, [p], tame='near' if late else 'rare')
                if not settled(): out.pop(p, None); ran(exe, [p], 'for lack of time' if late else 'since the others seldom meet the premise')
                out[p] = [(at, a, t.replace('for lack of time', f'for lack of time or memory ({first})', 1)) for at, a, t in out[p]] if settled() else before
            elif p in wrong and idle:
                before = out.pop(p); ran(exe, [p], tame='rare')
                if not any(a[1] == 'FAILED' for a in out[p]): out[p] = before
            # is it false only because of the size or the rounding of numbers?
            elif p not in wrong and any(a[1] == 'FAILED' for a in out[p]):
                before = out.pop(p); ran(exe, [p], tame='tame'); held = all(b[1] == 'passed' for b in out[p]); seldom = not held and all(b[1] != 'FAILED' or NO_END.search(b[2]) for b in out[p])
                if held or seldom: out[p] = [(at, blamed(t) if a == 'FAILED' else a, '(small numbers gave no answer) ' * (a == 'FAILED' and seldom) + t) for at, a, t in before]
    why = build(ps, 'Main', quoted) if quoted else 'none'; why = why and build(ps, 'Main', []); small = ''
    for exe, some in ([(f'Main{j}', [p]) for j, p in enumerate(ps)] if why and len(ps) > 1 else [('Main', ps)]):
        if len(some) < len(ps): why = build(some, exe, [])
        if why: out[some[0]] = [('', 'not built', why)]
        else:
            if MACHINE: small += drawn(exe)
            for w in dict.fromkeys(waive.get(p, '') for p in some):
                these = [p for p in some if waive.get(p, '') == w]; early = {}
                if bad := [p for p in these if p in wrong]:
                    ran(exe, bad, True); bad = [p for p in bad if out[p][0][1] != 'FAILED' or NO_END.search(out[p][0][2])]
                    early = {p: out.pop(p) for p in bad}
                if these := [p for p in these if p not in out]: ran(exe, these)
                # a small argument at which the run does not terminate is a
                # refutation, also if the larger ones then give no result
                for p, a in early.items():
                    if any(map(refuted, a)) and any(b[1] == 'FAILED' for b in out[p]) and not any(map(refuted, out[p])): out[p] = a
    return out, small
# and not in the text in front of the words of a later run
NO_END = re.compile('(?:^|: )(?:no answer, |no end: the test)|^the test ran out of time')
REFUTED = ('FAILED', 'numbers', 'large')
# at one argument, since `tested` gives the runtime less memory than the process
# may have. This counts as non-termination, though the argument may only be
# slow. A test that died, or that had many slow arguments, says nothing about a
# wrong program
ENDLESS = re.compile(r'no answer, (?:not within (?:\d+ s|the memory)|it waits for itself)')
def false_(why): return why.startswith('false ') or why.startswith('no end') and bool(ENDLESS.search(why))
def refuted(a): return a[1] in REFUTED and 'the test itself stopped' not in a[2] and (not NO_END.search(a[2]) or bool(ENDLESS.search(a[2])))
def near_the_end(t): return re.search(r"\d{10}|\de\d|/ 0\)", re.sub(r'\.\d+', '', t))
def blamed(t):
    """the cause of a refutation that small numbers do not give, by the
    arguments in it: numbers that wrap around or are rounded; or only large
    numbers, which the logic has too, or those that a function returns, which
    are not visible; else the program
    """
    t = re.sub(r'/\S+\.l?hs\S*|after \w+ tests: ', '', t); narrow = re.search(r'(?<![\d.])(12[5-9]|25[3-6]|3276\d|6553[3-6])(?![\d.])', t); return 'numbers' if near_the_end(t) or re.search(r'\.\d{3}', t) or narrow else 'large' if re.search(r'\d{5}', t) or '<a function>' in t else 'FAILED'

# in the words of `ran`
SMALL_ONLY = ('with numbers up to 6 only', 'at small values only')
def small_only(answers):
    """what is added to a pass if no larger numbers were tried, or if these took
    too long or met the premise too seldom: the table keeps it as a condition
    """
    return next((f'; CONDITIONAL: {w}' for w in SMALL_ONLY if any(a[2].startswith(w) for a in answers)), '')
# Liquid Haskell accepts `undefined` at each type
def waiving(extra, wrong=False): return ' '.join([w for w, e in (('end', 'that it ends'), ('cases', 'that it has a case for each argument')) if e in extra] + ['unknown'] + ['undefined'] * wrong)
def verdict(right, answers, extra=()):
    """passed or failed, and why, from the answers of one property. EXTRA is
    what the property claims and the signature does not, see `waived`
    """
    short = lambda t: ' '.join(re.sub(r'(^|\) )after \w+ tests: ', r'\1', t).split()); bads = [short(a[2]) for a in answers if a[1] in REFUTED]; bad = next((b for b in bads if not NO_END.search(b)), next((b for b in bads if ENDLESS.search(b)), next(iter(bads), None))); other = next((a for a in answers if a[1] != 'passed'), None)
    if other and other[1] == 'not built': return 'failed', 'not converted: no test of it: ' + short(other[2])
    if bad and 'the test itself stopped' in bad: return 'failed', bad
    if not right:
        if bad and NO_END.search(bad): return ('failed', 'not refuted, only late: ' + bad) if 'that it ends' in extra else ('passed', 'refuted, since it does not terminate: ' + bad) if ENDLESS.search(bad) else ('failed', 'not refuted, the test died or was slow: ' + bad)
        if bad and near_the_end(bad): return 'failed', 'refuted only near the bounds of the numbers of GHC: ' + bad
        return ('passed', 'refuted: ' + bad) if bad else ('failed', 'not refuted: ' + '; '.join(a[1] for a in answers))
    beyond = 'that its program meets the signature' in extra or 'that it ends' in extra and bad and NO_END.search(bad) or 'that it has a case for each argument' in extra and bad and 'Non-exhaustive' in bad
    if bad and 'Prelude.undefined' in bad: return 'failed', 'beyond the signature, a part of the program is not defined: ' + bad
    if bad: return 'failed', ('beyond the signature: ' if beyond else 'no end: ' if NO_END.search(bad) else "false for GHC's own numbers: " if any(a[1] == 'numbers' for a in answers) else 'false at large numbers only: ' if any(a[1] == 'large' for a in answers) else 'false on GHC, or a callee is not what is assumed of it: ' if any('is assumed' in w for w in extra) else 'false on GHC: ') + bad
    return ('failed', f'{other[1]}: {short(other[2])}') if other else ('passed', short(answers[0][2])[:300] + ''.join(f', {as_said(w)}' for w in extra))

def methods(M):
    """the methods that have a signature in an annotation of a class or an
    instance: there is no rule for them
    """
    return [f'{m} of {t.split(" where", 1)[0].split("=>")[-1].strip()}' for k, _, t in M.notes if k in ('class', 'instance') and not t.strip().startswith('measure') for m in re.findall(r"(?:\bwhere\b|;|\n)\s*\(?([a-z_][\w']*|[^\w\s(){};,|]+)\)?\s*::\s", t)]

def digest(name, sig): return hashlib.sha256((name + re.sub(r'\s+', '', sig)).encode()).hexdigest()[:10]

def by_hand():
    """reads by-hand.tsv: (repository, file) -> {name: (digest, the part, the
    reason)}. A part is the text in its file after `-- of DIGEST`, up to the
    next such line
    """
    out = {}
    for l in open(f'{here}/by-hand.tsv').read().split('\n')[1:]:
        if not l: continue
        repo, path, name, h, _, part, reason = (l.split('\t') + [''] * 7)[:7]
        text = dict(re.findall(r'(?ms)^-- of (\w+)[^\n]*\n(.*?)(?=^-- of |\Z)', open(f'{here}/by-hand/{part}').read())).get(h, '').strip('\n') if part else ''
        if part and not text: sys.exit(f'by-hand/{part} has no part for {h}, {name}')
        out.setdefault((repo, path), {})[name] = (h, text, reason)
    return out

def signatures(repo, path):
    """{name: its first signature} for a module"""
    return module(source(repo, path)).sigs

def marked_right():
    """the right examples of list.tsv that are refused according to a comment in
    their module, `-- {-@ ignore F @-}` or `-- {-@ fail F @-}`
    """
    out = []
    for l in open(f'{here}/list.tsv').read().split('\n')[1:]:
        _, right, repo, path, n = (l.split('\t') + [''] * 5)[:5]
        if right == 'right' and folder(repo) and any(k in ('ignore', 'fail') and n in ns for k, ns, _ in module(source(repo, path)).marked): out.append(f'{path}:{n}')
    return out

def rows_of(repo, path, rs, i, written, change=None):
    """converts and tests the examples of one module, which are rows of
    list.tsv, and prints a line `liquid-property` for each; returns what
    programs.py needs for the machine
    """
    notes, sigs = signatures(repo, path), {}; M = module(source(repo, path))
    for r in rs:
        for n in (notes if r[4] == '*' else [r[4]]):
            if n in notes: sigs[n] = (n, notes[n])
        # its type is the claim
        if r[1] == 'wrong' and r[4] != '*' and r[4] not in notes and r[4] in M.body: sigs[r[4]] = (r[4], '_')
    wrong = any(r[1] == 'wrong' for r in rs); all_wrong = any(r[4] == '*' for r in rs); named = {r[4] for r in rs if r[1] == 'wrong'}
    # Liquid Haskell checks each definition
    plain = [n for n in M.body if n not in sigs and n != 'main'] if any(r[4] == '*' for r in rs) else []; sigs.update({n: (n, '_') for n in plain})
    parts = written.get((repo, path), {}); hand = {n: (t, why) if h == digest(n, sigs[n][1]) else ('', 'the signature is not the one that by-hand.tsv has a part for') for n, (h, t, why) in parts.items() if n in sigs}
    try: d, name, mods, ps, dropped, texts = converted(i, repo, path, sigs, hand, change, wrong)
    except (RuntimeError, subprocess.TimeoutExpired, KeyError, ValueError, TypeError, IndexError) as e: say(f'  {i} {path}: the converter stops: {e!r}'[:400]); d, name, mods, ps, dropped, texts = f'{OUT}/{i}', None, [], {}, {k: f'not converted: the converter stops: {e!r}'[:200] for k in sigs}, {}
    for n in plain:  # what Liquid Haskell infers for the arguments is not known
        if n in ps and re.match(r'\S+ \S', texts[n].split('\1')[1].split(' = ')[0]): del ps[n]; dropped[n] = 'arguments without a signature'
    funs = [n for n in ps if MACHINE and n in texts and re.search(rf"(?<![\w'.]){re.escape(n)}(?![\w'])", texts[n].split('=', 1)[-1])]
    waive = {p: waiving(ours(M, n, texts.get(n, '')), all_wrong or n in named) for n, p in ps.items()}
    answers, small = tested(d, name, sorted(set(ps.values())), funs, waive, wrong={p for n, p in ps.items() if all_wrong or n in named}) if ps else ({}, '')
    got = lambda n: answers.get(ps[n], [('', 'FAILED', 'the test ran out of time or memory')])
    for r in rs:
        show = lambda ok, why, rest='', only='': print('liquid-property', f'{repo}/{path}:{r[4]}', ok, why[:600] + ('; ' + rest)[:900] * bool(rest) + only, sep='\t', flush=True)
        if r[4] == '*':
            vs = [(n, *verdict(False, got(n), ours(M, n, texts.get(n, '')))) for n in ps]; hit = sorted((v for v in vs if v[1] == 'passed' and 'that its program meets the signature' not in waived(M, v[0])), key=lambda v: 'does not terminate' in v[2])
            rest = '; '.join([f'the signature of the method {m} left out' for m in methods(M)] + [f'{v[0]} {v[2]}' for v in vs if v not in hit[:1]] + [f'{k} left out, {w}' for k, w in dropped.items()] + [f'{k or "the module"} without a guard, {w}' for (j, k), w in unguarded.items() if j == i])
            free = [k for (j, k), _ in unguarded.items() if j == i and k]
            show(*(('passed', f'{hit[0][0]} {hit[0][2]}') if hit else ('failed', ('not refuted' if ps else 'not converted') + (', and no call is checked against the conditions of ' + ', '.join(free)) * bool(free))), rest)
        elif r[4] in ps:
            ok, why = verdict(r[1] == 'right', got(r[4]), ours(M, r[4], texts.get(r[4], '')))
            # Liquid Haskell accepts each call of it
            if r[1] == 'right' and why.startswith('false on GHC') and 'throws:' in why and 'unsafeError' in M.code and not re.search(r'throws: [^;]*(Non-exhaustive|No match|Irrefutable|divide by zero|arithmetic|Prelude\.|called where|a call of )', why): why = 'beyond the signature, the program stops by `unsafeError`:' + why.partition(':')[2]
            notes = NOTES.get(r[4], [])
            if why.startswith('false on GHC') and 'throws:' not in why and any(n.startswith('the numbers of the logic are real') for n in notes): why = "false for GHC's own numbers" + why[len('false on GHC'):]
            if why.startswith('false ') and any(n.startswith('the condition of an argument that is left open') for n in notes): why = 'beyond the signature, ' + why
            show(ok, why, '; '.join(notes + [f'{k or "the module"} without a guard, {w}' for (j, k), w in unguarded.items() if j == i and r[1] == 'wrong']), small_only(got(r[4])) if (r[1], ok) == ('right', 'passed') else '')
        else: show('failed', dropped.get(r[4], 'not converted: ' + ('relational' if r[5] == 'relational' else 'no signature')))
    for k in ps:
        if k not in sigs: ok, why = verdict(True, got(k)); print('liquid-property', f'{repo}/{path}:{k}', ok, why[:160], sep='\t', flush=True)
    return d, name, sigs, ps, dropped, texts, funs, small

def main_planted(names):
    """For each row of planted.tsv, or only for those named, this tests a wrong
    version of a program with the property that the rules make. It prints a
    line `liquid-planted`, converter.NAME, which is passed if the property is
    refuted and the property of the right program is not.

    The last column, if there is one, has words that must occur in the row of
    the example, or of its wrong version, or in its property; with a `!` in
    front, words that must not occur there.

    For a wrong module, `*`, as it is or with a change, the line is passed if
    the module is not refuted, or, where the words begin with `refuted`, if
    it is; and its row must have the words.

    `listOfWrong` is about list.tsv, `sample` about tests/tiers.list,
    `originals` about the texts and their licenses.
    """
    # nothing here is run on the machine of Prattle
    global MACHINE; MACHINE = False
    show = lambda *a: print('liquid-planted', *a, sep='\t', flush=True)
    for l in open(f'{here}/planted.tsv').read().split('\n')[1:]:
        if not l or names and l.split('\t')[0] not in names or not mine('planted.' + l.split('\t')[0]): continue
        name, repo, path, n, old, new, _, says = (l.split('\t') + [''])[:8]
        if name == 'sample': import sample; show(f'converter.{name}', *(('passed', 'tests/tiers.list has the lines of liquid/sample.py') if sample.there() == sample.sample() else ('failed', 'the sample in tests/tiers.list differs from that of `liquid/sample.py`; `write` updates it'))); continue
        if name == 'originals': import originals; bad = originals.wrong(); show(f'converter.{name}', *(('failed', '; '.join(bad)) if bad else ('passed', 'each text and each license is the one that is named'))); continue
        if name == 'listOfWrong': bad = marked_right(); show(f'converter.{name}', 'failed' if bad else 'passed', f'{len(bad)} right examples of list.tsv are called wrong in a comment of their author' + ': ' * bool(bad) + ', '.join(bad)); continue
        if not folder(repo): show(f'converter.{name}', 'none', NOT_FETCHED); continue
        has = lambda *ws: (says[1:] not in ' '.join(ws)) if says.startswith('!') else says in ' '.join(ws)
        text = lambda t: t.replace('\\n', '\n')
        if n == '*':
            out = io.StringIO()
            with contextlib.redirect_stdout(out): rows_of(repo, path, [['', 'wrong', repo, path, '*', 'module']], f'planted.{name}', {}, (text(old), text(new)) if old else None)
            # deletes the compiled tests
            for f in glob.glob(f'{OUT}/planted.{name}/Main*'): f.endswith('.hs') or os.remove(f)
            _, _, ok, why = (out.getvalue().split('\n')[0].split('\t') + [''] * 4)[:4]; show(f'converter.{name}', 'passed' if ok == ('passed' if says.startswith('refuted') else 'failed') and has(why) else 'failed', why[:400]); continue
        sigs = {n: (n, signatures(repo, path).get(n, '_'))}; said = []
        for change in (None, (text(old), text(new))) if old else (None,):
            d, prog, mods, ps, dropped, texts = converted(f'planted.{name}', repo, path, sigs, {}, change); M = module(source(repo, path)); extra = ours(M, n, texts.get(n, ''))
            said.append(verdict(True, tested(d, prog, [ps[n]], [], {ps[n]: waiving(extra)})[0].get(ps[n], [('', 'FAILED', 'the test ran out of time or memory')]), extra) if n in ps else ('failed', dropped.get(n, 'not converted')))
            said[-1] = (said[-1][0], '; '.join([said[-1][1], *NOTES.get(n, [])]), texts.get(n, '')); cleaned(d)
        # without another version of the program: its property passes for the
        # program as it is, or does what the row says
        if not old:
            hit = has(*said[0][1:]) and (false_(said[0][1]) if new == 'refuted' else said[0][0] == 'passed' or re.match('idle: [1-9]', said[0][1]) if new == 'not refuted' else said[0][0] == 'passed' or says); show(f'converter.{name}', 'passed' if hit else 'failed', said[0][1][:400]); continue
        ok, wrong = said; hit = has(*wrong[1:]) if says else wrong[0] == 'failed' and false_(wrong[1]); idle = 'the right program is idle; ' * ok[1].startswith('idle')
        if ok[0] == 'failed' and not idle: show(f'converter.{name}', 'failed', 'the right program: ' + ok[1][:160])
        else: show(f'converter.{name}', 'passed' if hit else 'failed', idle + ('' if hit else 'not refuted: ') + wrong[1][:400])

NOT_FETCHED = 'the repository states no license, and `liquid/make.sh fetch` has not fetched it into CLONES'
def main():
    if sys.argv[1:2] == ['planted']: return main_planted(sys.argv[2:])
    written = by_hand()
    rows = [l.rstrip('\n').split('\t') for l in open(f'{here}/list.tsv')][1:]; words = sys.argv[1:]
    index = {m: i for i, m in enumerate(dict.fromkeys((r[2], r[3]) for r in rows))}; todo = {}
    stem = lambda r: f'{r[2]}/{r[3]}'.split('.')[0]; stems = {stem(r) for r in rows}
    for r in rows:
        if any(w in ('all', r[0]) or (w == stem(r) if w in stems else w in f'{r[2]}/{r[3]}:{r[4]}') for w in words): todo.setdefault((r[2], r[3]), []).append(r)
    done = {tuple(l.split('\t')[:2]) for l in open(os.environ['DONE'])} if os.path.exists(os.environ.get('DONE', '')) else set(); began = time.time(); left = 0
    for (repo, path), rs in todo.items():
        if all(('liquid-property', f'{repo}/{path}:{r[4]}') in done for r in rs): continue
        if time.time() - began > float(os.environ.get('FOR_SECONDS', 'inf')): left += 1; continue
        if not mine(index[repo, path]): continue
        if not folder(repo):
            for r in rs:
                for k in ['liquid-property'] + ['liquid-program'] * (MACHINE and r[4] != '*'): print(k, f'{repo}/{path}:{r[4]}', 'none', NOT_FETCHED, sep='\t', flush=True)
            continue
        t0 = time.time(); d, name, sigs, ps, dropped, texts, funs, small = rows_of(repo, path, rs, index[repo, path], written)
        i = index[repo, path]
        if not MACHINE: say(f'{i} {path}: {len(ps)} of {len(sigs)} converted, {time.time() - t0:.0f} s'); cleaned(d); continue
        try: gone = programs.through(small, STORE, ONE, d, name, open(under(d, name)).read(), sigs, {k: v for k, v in ps.items() if k in sigs}, texts, funs) if name else {}
        # because of its first word no mark excuses it
        except Exception as e: say(f'  {i} {path}: programs.py stops: {e!r}'[:400]); gone = {k: (False, f'different: no comparison, programs.py stops: {e!r}'[:160]) for k in sigs}
        for r in rs:
            if r[4] != '*': ok, why = gone.get(r[4], (False, dropped.get(r[4], 'not converted'))); print('liquid-program', f'{repo}/{path}:{r[4]}', 'passed' if ok else 'failed', why[:160], sep='\t', flush=True)
        say(f'{i} {path}: {len(ps)} of {len(sigs)} converted, {time.time() - t0:.0f} s'); cleaned(d)
    if left: say(f'{left} modules are left')
if __name__ == '__main__': main()
