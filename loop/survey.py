#!/usr/bin/env python3
"""How much of ordinary Haskell the kit supports, and what prevents more: the
functions of nofib, each as far as the steps of the kit support it.

usage: loop/survey.py [WORD..]
       loop/survey.py function PROGRAM NAME
       loop/survey.py sample N SEED

The first form covers all programs, or those whose name has one of the words;
the tables go to MADE/survey/tables.md and to the terminal. `function` prints
all that is known about one function. `sample` prints N functions drawn at
random, with what the survey says about them.

The steps are those of the kit: checked/core.sh, trusted/link.sh for all
functions of a program at once, the codes of codes.py, and the checks of
`skeleton.py plan`. What a function needs follows from the call graph. A
dictionary counts by the methods that are used, except for the linker, which
stops at any name. Programs are printed again when their text or the plugin
has changed. Survey.hs does the counting from MADE/survey/facts, which has
one line for each function.
"""
import functools, hashlib, json, os, random, re, shutil, subprocess, sys, time
here = os.path.dirname(os.path.abspath(__file__)); kit = os.path.dirname(here); sys.path.insert(0, f'{kit}/checked'); sys.setrecursionlimit(100000)
import codes
from codes import Refused, Types, variables
# cached, since each program comes with the same lines of the library
codes.parse = functools.lru_cache(None)(codes.parse)
MADE = os.path.abspath(os.environ.get('MADE') or f'{kit}/made'); GHC_TREE = os.path.abspath(os.environ.get('GHC_TREE') or f'{kit}/../ghc')
OUT, NOFIB, ON = f'{MADE}/survey', f'{GHC_TREE}/nofib', f'{kit}/checked/on'
# left out, each with the reason
LEFT_OUT = {'spectral/hartel': 'translated by a program from another language', 'spectral/secretary': "not in nofib's list"}
HARNESS = 'NofibUtils'
# the linker puts the names of the first module under the second one
MOVED = dict(l.split()[:2] for l in open(f'{kit}/trusted/moved.modules') if l.strip() and l[:2] != '--')

def run(*cmd, **k): return subprocess.run(cmd, capture_output=True, text=True, errors='replace', **k)

# ---- the programs, printed and linked

def programs():
    out = []
    for part in ('imaginary', 'spectral', 'real'):
        text = re.sub(r'\\\n', ' ', open(f'{NOFIB}/{part}/Makefile').read())
        out += [f'{part}/{d}' for d in sorted(re.search(r'(?m)^SUBDIRS\s*=\s*(.*)', text)[1].split())]
    out = [p for p in out if p not in LEFT_OUT]
    # `real/eff` is several programs
    inner = lambda p: [f'{p}/{d}' for d in sorted(os.listdir(f'{NOFIB}/{p}')) if os.path.exists(f'{NOFIB}/{p}/{d}/Main.hs')]
    return [q for p in out for q in (inner(p) if not any(os.path.exists(f'{NOFIB}/{p}/Main.{e}') for e in ('hs', 'lhs')) else []) or [p]]

def text_of(path):
    raw = open(path, 'rb').read()
    try: return raw.decode()
    except UnicodeDecodeError: return raw.decode('latin-1')

def printed(p):
    """prints the Core of a program into OUT/p/build if something has changed;
    returns None, or why there is no Core
    """
    d, src = f'{OUT}/{p.replace("/", "_")}', f'{NOFIB}/{p}'
    files = sorted(f'{r}/{f}' for r, _, fs in os.walk(src) for f in fs if f.endswith(('.hs', '.lhs', '.h')))
    # this file is included, since it has the flags
    h = hashlib.sha256(b''.join(open(f, 'rb').read() for f in (f'{MADE}/plugin/print-core.so', f'{kit}/checked/core.sh', __file__, *files))).hexdigest()
    if not os.path.exists(f'{d}/stamp') or open(f'{d}/stamp').read() != h:
        shutil.rmtree(d, ignore_errors=True); os.makedirs(f'{d}/src')
        for f in files:  # GHC reads UTF-8, and core.sh a .hs file: so convert
            to = f'{d}/src/{os.path.relpath(f, src)}'; os.makedirs(os.path.dirname(to), exist_ok=True)
            open(to, 'w').write(text_of(f))
            if f.endswith('.lhs'): subprocess.run([f'{GHC_TREE}/_build/stage1/bin/unlit', to, to[:-3] + 'hs'], capture_output=True); os.remove(to)
        shutil.copy(f'{NOFIB}/nofib-common/{HARNESS}.hs', f'{d}/src')
        for f in os.listdir(os.path.dirname(src)) if p.count('/') > 1 else []:
            if f.endswith('.hs'): shutil.copy(f'{os.path.dirname(src)}/{f}', f'{d}/src')
        make = open(f'{src}/Makefile').read() if os.path.exists(f'{src}/Makefile') else ''; main = f'{d}/src/Main.hs'
        if not os.path.exists(main):
            with_main = [f for f in os.listdir(f'{d}/src') if f.endswith('.hs') and re.search(r'(?m)^main\b', open(f'{d}/src/{f}').read())]
            if len(with_main) != 1: return 'no single file with `main`'
            main = f'{d}/src/{with_main[0]}'
        # the flags of the interpreter: with them GHC keeps the functions that a
        # module does not export
        flags = '-XHaskell2010 -XNPlusKPatterns -XFlexibleContexts -fbyte-code' + (' -XCPP' if '-cpp' in make else '')
        r = run(f'{kit}/checked/core.sh', d, main, env={**os.environ, 'FLAGS': flags})
        if r.returncode:
            return ' '.join(re.sub(r'(?s).*?error:', '', r.stdout, count=1).split())[:110]
        open(f'{d}/main', 'w').write(os.path.basename(main)[:-3]); open(f'{d}/stamp', 'w').write(h)

class Library:
    """the types of the library's names, read from its .types files when they
    are needed
    """
    sigs = {}
    def sig(self, module, name):
        if module not in self.sigs:
            path = f'{MADE}/library/{module}.types'; self.sigs[module] = {}
            for l in open(path) if os.path.exists(path) else []:
                if l.startswith('(sig '): self.sigs[module][l.split(' ', 2)[1][1:]] = l
        l = self.sigs[module].get(name)
        return l and codes.parse(l)[2]
library = Library()

def stateful(t):
    """whether a type is one of `IO` or `ST`, that is, whether one of its
    arguments is a state
    """
    while t and t[0] in ('all', '=>', '->'):
        if t[0] == '->' and t[1][:2] == ['c', 'GHC.Internal.Prim:State#']: return True
        t = t[2]
    return False

# like `nameIn` in Link.hs
def split(m, w): return tuple(w.split(':', 1)) if re.match(r'[A-Z][^:]*:.', w) else (m, w)

def linked(p):
    """Links the program from all its functions, like link.sh, except those
    whose type is `IO` or `ST`. These would bring in everything that
    `IO` needs, and the reason for refusing them is known. They are
    replaced by the names of the library in their text that are not `IO`
    themselves. Returns what the program defines, (module, name) -> (text,
    type).
    """
    d = f'{OUT}/{p.replace("/", "_")}'; main = open(f'{d}/main').read(); defs, roots = {}, {}
    for f in sorted(os.listdir(f'{d}/build')):
        m = f[:-6]
        if not f.endswith('.types') or m == HARNESS: continue
        sigs = {l.split(' ', 2)[1][1:]: codes.parse(l)[2] for l in open(f'{d}/build/{f}') if l.startswith('(sig `')}
        for l in open(f'{d}/build/{m}.core'):
            n, _, text = l.rstrip('\n').partition(' = '); defs[m, n[1:]] = (text, sigs.get(n[1:]))
    for (m, n), (text, t) in defs.items():
        if n.startswith('$') or t is None: continue
        if not stateful(t): roots['' if m == main else m + ':', n] = 0; continue
        for a, b in sorted({split(m, w) for w in re.findall(r'`([^\s()]+)', text)}):
            if (a, b) in defs or a == HARNESS or b.startswith('$') and re.search('IO|ST', b): continue
            if not stateful(library.sig(a, b)): roots[a + ':', b] = 0
    if os.path.exists(f'{d}/build/linked.json'): os.remove(f'{d}/build/linked.json')
    r = run(f'{kit}/trusted/link.sh', '--all', '--quiet', d, main, *[a + b for a, b in roots])
    if not os.path.exists(f'{d}/build/linked.json') or r.returncode != (1 if r.stdout else 0): sys.exit(f'STOP: {p}: {r.stdout[-300:]}{r.stderr[-300:]}')
    open(f'{d}/link.out', 'w').write(r.stdout)
    return defs

# ---- what a text uses: names with the dictionaries that are passed to them,
# and methods by their place in a known dictionary

texts = {}
def parsed(text):
    """like `core_of`, but a method keeps its name, which the printer puts into
    a remark after its place
    """
    if text not in texts: texts[text] = codes.parse(re.sub(r'\{-.*?-\}', '', re.sub(r'\{- ([^\s"]+) -\}', r'"\1"', text)))
    return texts[text]
# a variable from outside a pattern: the text does not say how many fields the
# pattern binds, so the number of the variable does not say which one it is
Hidden = 'hidden'
dictionary = lambda n: re.search(r'`\$(f|d)[A-Z]', n) and '_$c' not in n

class Uses:
    """`of(n, ds)`: the names, each with its known dictionaries, that the text
    of `n` uses if its first arguments are the dictionaries `ds`. A value
    is (NAME, (value or None, ..)) for a name at known dictionaries, or
    None. For the dictionaries around a pattern, the class determines which
    one is meant.

    `wants(n)`: the classes of the dictionaries that `n` takes.
    """
    def __init__(self, core, wants): self.core, self.wants, self.memo = core, wants, {}
    def of(self, n, ds):
        if (n, ds) not in self.memo:
            self.memo[n, ds] = out = set()
            if n in self.core and not dictionary(n): e, env = self.enter(n, ds); self.walk(e, env, out)
        return self.memo[n, ds]
    def enter(self, n, ds):
        e, env = parsed(self.core[n]), ()
        for d in ds:
            if e[0] != 'lam': break
            e, env = e[1], (d, env)
        return e, env
    def var(self, env, i):
        for _ in range(int(i) + 1):
            if not env: return None
            v, env = env
            if v == Hidden: return Hidden
        return v
    def of_class(self, env, c):
        while env:
            v, env = env
            if v and v != Hidden and dictionary(v[0]) and v[0].split('`$f')[-1].startswith(c): return v
    def with_method(self, env, k, m):
        if x := re.match(r'"\$p\d+(\w+)', m): return self.of_class(env, x[1])
        while env:
            v, env = env
            if v and v != Hidden and dictionary(v[0]) and (f := self.field(v, k)) and re.fullmatch(r'\$(c|dm)?' + re.escape(m[1:-1]) + r'(_\d+)?', f[0].split('`', 1)[1].replace('dot', '.')): return v
    def val(self, e, env):
        if e[0] == 'var': return self.var(env, e[1])
        if e[0] == 'top': return (e[1], ())
        if e[0] == 'app':
            if e[1][0] == 'field':
                d = self.val(e[2], env)
                return self.field(self.with_method(env, int(e[1][1]), e[1][2]) if d == Hidden and len(e[1]) > 2 else d, int(e[1][1]))
            if e[1] == ['lam', ['var', '0']]: return self.val(e[2], env)
            f = self.val(e[1], env); a = self.val(e[2], env)
            if f == Hidden: return None
            if a == Hidden: a = self.of_class(env, c[len(f[1])]) if f and len(c := self.wants(f[0])) > len(f[1]) else None
            if f and self.depth(a) < 4: return (f[0], f[1] + (a if a and dictionary(a[0]) else None,))
        return None
    def depth(self, v): return 0 if not v or v == Hidden else 1 + max([0] + [self.depth(a) for a in v[1]])
    def field(self, d, k):
        if not d or d == Hidden or not dictionary(d[0]) or d[0] not in self.core: return None
        e, env = self.enter(*d)
        while e[0] in ('bind', 'letrec'):
            if e[0] == 'bind': e, env = e[2], (self.val(e[1], env), env)
            else: 
                n = 0; x = e[1]
                while x[0] == 'def': n += 1; x = x[2]
                e = e[2]
                # the dictionary itself, under the name that its fields use for
                # it
                for _ in range(n): env = (d, env)
        fields = []
        while e[0] == 'app': fields.append(e[2]); e = e[1]
        return self.val(fields[k], env) if k < len(fields) else self.val(e, env) if e[0] == 'top' else None
    def walk(self, e, env, out):
        todo = [(e, env)]
        while todo:
            e, env = todo.pop()
            if not isinstance(e, list): continue
            if e[0] in ('app', 'top', 'var'):
                v, x = self.val(e, env), e
                if v and v != Hidden:
                    while v[1] and v[1][-1] is None: v = (v[0], v[1][:-1])
                    out.add(v)
                while x[0] == 'app':
                    if (a := self.val(x[2], env)) == Hidden: pass
                    elif not a or not dictionary(a[0]) or not v: todo.append((x[2], env))
                    x = x[1]
                if x[0] not in ('top', 'var', 'field') and x != ['lam', ['var', '0']]: todo.append((x, env))
            elif e[0] == 'lam': todo.append((e[1], (None, env)))
            elif e[0] == 'bind': todo += [(e[1], env), (e[2], (self.val(e[1], env), env))]
            elif e[0] == 'letrec':
                ds, x = [], e[1]
                while x[0] == 'def': ds.append(x[1]); x = x[2]
                for _ in ds: env = (None, env)
                todo += [(d, env) for d in ds] + [(e[2], env)]
            elif e[0] == 'case':
                todo.append((e[1], env)); env = (None, env); a = e[2]
                while a[0] in ('alt', 'alt_lit', 'other'):
                    if a[0] == 'other': todo.append((a[1], env)); a = a[2]
                    else: todo.append((a[2], (Hidden, env))); a = a[3]
            else: todo += [(a, env) for a in e[1:] if isinstance(a, list)]

# ---- one function after another

class OfProgram(Types):
    """the types of the program, and of those names of the library that need a
    file
    """
    def reach(self, it):
        try: hash(it)
        # codes.py stops with a Python error here
        except TypeError: raise Refused(f'{it[1]} at a type of functions')
        super().reach(it)
    # a function that is used at one closed type keeps its constraint, since the
    # Core has the dictionary as an argument
    def instances(self, uses): self.inst = {}

CONSTRUCTOR_CLASSES = set('Functor Applicative Monad MonadPlus Alternative Foldable Traversable MonadFail MonadIO MonadFix'.split())
ENDLESS = {'List`iterate', 'List`repeat', 'List`cycle', "List`iterate'", 'Enum`enumDeltaInteger', 'Enum`enumDeltaNatural'}
BY_HAND = {open(f'{kit}/checked/library/{f}').readline().split()[3] for f in os.listdir(f'{kit}/checked/library')}

def loops(e):
    """the local loops in a text: for each `letrec` how many definitions it has,
    and these definitions
    """
    out, todo = [], [(e,)]
    # whether a variable of lo..hi, counted from here, occurs in the text; under
    # a pattern the numbers only grow
    def free(e, lo, hi):
        if not isinstance(e, list): return False
        if e[0] == 'var': return int(e[1]) >= lo
        n = 1 if e[0] == 'lam' else 0
        return any(free(a, lo + n, hi) for a in e[1:])
    while todo:
        e, = todo.pop()
        if not isinstance(e, list): continue
        if e[0] == 'letrec':
            ds, x = [], e[1]
            while x[0] == 'def': ds.append(x[1]); x = x[2]
            out.append((len(ds), ds))
        todo += [(a,) for a in e[1:]]
    return out

def tops(e):
    if not isinstance(e, list): return set()
    if e[0] == 'top': return {e[1]}
    return set().union(*map(tops, e[1:])) if len(e) > 1 else set()

def fails(e):
    """whether a branch ends in an exception, also through a match without a
    fitting alternative, or through `error`
    """
    while isinstance(e, list) and e[0] == 'app': e = e[1]
    return e in ('raise', ['raise']) or isinstance(e, list) and (e[0] == 'case' and fails(e[1]) or e[0] == 'top' and e[1] in ('Err`error', 'Err`errorWithoutStackTrace', 'Err`undefined'))

def always(e, call, args=True):
    """whether each path through the text that does not fail reaches a call:
    then the function does not terminate.

    CALL is a name; or the number that a variable has here, whose value is
    the call; or None, if only a call of a local loop that does not terminate
    counts. Under a pattern a number becomes None, since the text does not
    say how many variables the pattern binds.

    ARGS says whether a call in any argument counts, as for a constant,
    `powers = 1 : map (2 *) powers`; but `f x = x == 0 || f (x - 1)`
    terminates. For a local loop a call in a field of the result counts, but
    not where the loop is only taken apart, since `take 5 (from 1)` and `case
    from 1 of x : _ -> x` terminate.
    """
    if not isinstance(e, list): return False
    if e[0] in ('top', 'var'): return e[1] == (call if e[0] == 'top' else str(call))
    up = lambda n: call + n if isinstance(call, int) else call
    if e[0] == 'lam': return always(e[1], up(1), args)
    if e[0] == 'bind': return always(e[2], up(1), args) or always(e[1], call, args) and always(e[2], 0, args)
    if e[0] == 'letrec':
        ds, x = [], e[1]
        while x[0] == 'def': ds.append(x[1]); x = x[2]
        return always(e[2], up(len(ds)), args) or len(ds) == 1 and always(e[2], 0, args) and (always(ds[0], up(1), args) or not args and always(ds[0], 0, False))
    if e[0] == 'case':
        if (args or isinstance(call, str)) and always(e[1], call, args): return True
        a, ends = e[2], []
        while a[0] in ('alt', 'alt_lit', 'other'):
            x = a[1] if a[0] == 'other' else a[2]
            if not fails(x): ends.append(always(x, None if a[0] == 'alt' and isinstance(call, int) else up(1), args))
            a = a[-1]
        return bool(ends) and all(ends)
    if e[0] == 'app' and not args:
        x, fields = e, []
        while x[0] == 'app': fields.append(x[2]); x = x[1]
        return always(x, call, args) or x[0] == 'con' and any(always(a, call, args) for a in fields)
    return any(always(a, call, args) for a in e[1:])

def group_of(name, why):
    "the part of the kit that a name without a meaning belongs to"
    m = name.split('`')[0].split('@')[0]; t = (re.search(r'type (.*?)(; called by|$)', why) or ['', ''])[1]
    if re.search(r'no form for the literal -?\d+\.\d+|Double#|Float#', why) or m in ('Float', 'Float_RealFracMethods') or re.search('Double|Float', name): return 'Double and Float'
    if re.search(r'Text_Printf|Text_Read|^Read|ReadP|ReadPrec|Lex$', m): return '`read`: modules of base'
    if 'PtrEquality' in name: return 'whether two values are one object'
    if 'the module' in why and 'not printed' in why:
        if m.startswith(('Data_Array',)): return 'arrays'
        return 'another package or module of base: ' + m
    if re.search('Array#', t) or re.search('Array', name) or m == 'Arr': return 'arrays'
    if re.match('IO|Foreign|System|Conc|Event|MVar|STRef|IORef|Weak|Stable|TopHandler|GC|Stack|Exception|Control_Exception', m) or 'State#' in t: return 'IO and state'
    if 'foreign call' in why: return 'foreign call'
    if re.search(r'for the pattern -', why): return 'pattern of a number below 0'
    if m == 'Prim' or 'bit' in why or m.startswith('Bignum'): return 'operations on bits and words'
    return 'other: ' + name

# the functions that GHC made beside one of the same name, which are not counted
LEFT = set()
OWNERS = [(r'^(Float(_RealFracMethods)?|Data_Fixed)`', 'Double and Float'), (r'^Arr`', 'arrays'), (r'^(Read|Text_Read_Lex|Text_ParserCombinators_\w+)`', '`read`: modules of base'),
          (r'^(IO|Foreign|System|Conc|Event|MVar|STRef|IORef|Weak|Stable|TopHandler|GC|ST|Stack|InfoProv)(_\w+)?`', 'IO and state')]

def analysed(p):
    """for each function of a program: (its name, whether it has arguments, its
    own reasons, those of the functions of the program below it, what it
    reaches)
    """
    defs = linked(p); d = f'{OUT}/{p.replace("/", "_")}'; J = json.load(open(f'{d}/build/linked.json')); core, calls = J['core'], J['calls']
    main = J['main']; spell = lambda m, n: ('z' if m == main else re.sub(r'^GHC\.Internal\.', '', MOVED.get(m, m)).replace('.', '_')) + '`' + n.replace('.', 'dot')
    # functions of `IO` were not given to the linker, so their own text is used
    io, home = set(), {k: tuple(v) for k, v in J['found'].items()}; ours = {}
    for (m, n), (text, t) in defs.items():
        s = spell(m, n); ours[s] = (m, n, t); home[s] = (m, n)
        if s not in core:
            core[s] = re.sub(r'`([^\s()]+)', lambda x: f'(top {spell(*split(m, x[1]))})', text.partition(' (')[0] and text)
            calls[s] = sorted(set(re.findall(r'\(top ([^\s()]+)\)', core[s])))
            if t is not None and stateful(t) or n.startswith('$') or text.startswith('refused '): io.add(s)
    # with the kit's names: `==` on lists is `$c==_20` here
    hand = {n for b in BY_HAND if b.split('.')[0] in core for n in codes.named(core, calls, b)}
    # what stops, by its name in AnTT
    named = {}
    for l in open(f'{d}/link.out'):
        for x in re.finditer(r': ', l):
            m, _, n = l[:x.start()].partition(':'); why = l[x.end():].strip()
            if re.match(r'(not in primops|the module |refused by|a primitive op|built into|the program has|a name with|\S+ has the same name|its text)', why): named[spell(m, n)] = why; break
    sig = lambda n: ours[n][2] if n in ours else library.sig(*home[n]) if n in home else None
    def constant(n):
        t = sig(n)
        while t[0] in ('all', '=>'): t = t[2]
        return t[0] != '->'
    def wants(n, memo={}):
        out, t = [], sig(n)
        while t and t[0] in ('all', '=>'): out += [re.sub(r'^\W*', '', t[1][1]).split()[0].split('.')[-1] if t[1][0] == 'no' else t[1][1].split(':')[-1]] if t[0] == '=>' else []; t = t[2]
        return out
    # A second binding with the name of a function is made by GHC and has a
    # number after the name; a name in the source may have a number too.
    def source(m): f = f'{d}/src/{m.replace(".", "/")}.hs'; return open(f if os.path.exists(f) else f'{d}/src/{main_file}.hs').read()
    main_file = open(f'{d}/main').read(); named_so = {s for s, (m, n, t) in ours.items() if not n.startswith('$') and t is not None}
    made = {s for s in named_so for m, n, _ in [ours[s]] if (x := re.fullmatch(r'(.+)_\d+', n)) and (m, x[1]) in defs and not re.search(rf"(?m)^{re.escape(n)}(?![\w'])", source(m))}
    U = Uses(core, wants); user = named_so - made; LEFT.update(f'{p} {":".join(ours[s][:2])}' for s in made)

    # what is below a function: the names of the library and the methods of the
    # program that it reaches, up to the functions of the program; and these
    # functions
    def below(n):
        lib, own, todo = {}, {}, [k for k in U.of(n, ())]; owner = {}
        for g, _ in todo: owner[g] = None
        while todo:
            k = todo.pop()
            if k[0] in user:
                own[k[0]] = 1
                continue
            if k in lib: continue
            lib[k] = 1; todo += U.of(*k)
        return lib, own
    # every name counts for the linker, also the methods of a dictionary that
    # are not used
    def stopped(n):
        out, seen, todo = {}, {n}, [n]
        while todo:
            nxt = []
            for a in todo:
                if a in named and a not in ours or a == n and a in named:
                    out.setdefault(group_of(a, named[a]), a); continue
                g = next((g for r, g in OWNERS if a not in ours and re.search(r, a)), None)
                if g:
                    if stops_below(a): out.setdefault(g, a)
                    continue
                for c in calls.get(a, ()):
                    if c not in seen and c not in user: seen.add(c); nxt.append(c)
            todo = nxt
        return out
    memo = {}
    def stops_below(a):
        if a not in memo:
            seen, todo, memo[a] = {a}, [a], False
            while todo:
                x = todo.pop()
                if x in named: memo[a] = True; break
                for c in calls.get(x, ()):
                    if c not in seen: seen.add(c); todo.append(c)
        return memo[a]

    # the loops of the library that are used; the types need them
    down = {n: below(n) for n in user}; libs = {k for l, _ in down.values() for k in l}
    # whether a name of the library, with its dictionaries, reaches itself again
    def circle(k):
        seen, todo = set(), list(U.of(*k))
        while todo:
            x = todo.pop()
            if x[0] == k[0]: return True
            if x in seen or x[0] in user: continue
            seen.add(x); todo += U.of(*x)
        return False
    # names with their dictionaries
    loop = {k for k in libs if k[0] in core and not dictionary(k[0]) and not k[0].startswith('Prim`') and (loops(parsed(core[k[0]])) or circle(k))}
    need = {k[0] for k in loop}
    small = f'{d}/small'; os.makedirs(f'{small}/build', exist_ok=True); keep = set(user) | need | {n for n in core if '`$f' in n} | {n for n in hand if n in core}
    for f in os.listdir(f'{d}/build'):
        if f.endswith('.types'): shutil.copy(f'{d}/build/{f}', f'{small}/build')
    json.dump({**J, 'core': {n: core[n] for n in keep}, 'calls': {n: calls[n] for n in keep}, 'raw': {**J['raw'], **{f'{s.split("`")[0]} {w}': spell(*split(ours[s][0], w)) for s in ours if s in io for w in re.findall(r'`([^\s()]+)', defs[ours[s][:2]][0])}},
               'modules': {**{home[n][0]: n.split('`')[0] for n in keep if n in home}}, 'roots': sorted(user)}, open(f'{small}/build/linked.json', 'w'))
    T = OfProgram(small)
    def of_class(c):
        c = re.split('[.:]', re.sub(r'^\W+', '', c).split()[0])[-1].strip('")'); return ('type', 'call stack as an argument', '') if c in ('HasCallStack', 'IP') else ('type', 'class over a type constructor' if c in CONSTRUCTOR_CLASSES else 'class', c)
    def refusal(e):
        w = str(e)
        if w.startswith('class constraint'):
            c = re.sub(r'^"', '', w.split(None, 2)[2].split(': write')[0]); return of_class('HasCallStack' if c.startswith('?') or '::' in c else c)
        if x := re.search(r'a dictionary without a name.*?: \W*([\w.:]+)', w): return of_class(x[1])
        if w.startswith('no code for the type "forall'): return ('type', 'class over a type constructor', (re.findall(r'(\w+) \w+ =>|\((\w+) \w+[,)]', w) or [('', '')])[0][0] or 'no class')
        if w.startswith('no code for the type'):
            t = re.sub(r'^"?\W*', '', w[21:]).split()[0].split(':')[-1].rstrip('"')
            return ('type', 'Double and Float' if t in ('Double', 'Float', 'Double#', 'Float#') else 'arrays' if 'Array' in t else 'IO and state' if 'State#' in t or t == 'RealWorld' else f'no code: {t}', t)
        if 'at a type of functions' in w: return ('type', 'data type with functions at its type variable', w.split()[0].split(':')[-1])
        if 'at other arguments' in w: return ('type', 'data type in itself at other arguments', w.split()[3] if w.startswith('the data type') else w.split()[0])
        if 'existential' in w: return ('type', 'existential type or GADT', w.split()[-6] if len(w.split()) > 6 else '')
        return ('type', 'another refusal of a type', w[:60])
    def typed(n):
        """the reasons in the types of a function that has a file: in its own
        type, and in those of its local loops and of the functions that it
        passes as arguments
        """
        out = []
        def ask(f):
            try: f()
            except Refused as e: out.append(refusal(e))
            except (ValueError, IndexError) as e: out.append(('type', 'another refusal of a type', type(e).__name__))
        if n not in T.sigs: return [('type', 'method that is a loop: no type is printed', n)]
        ask(lambda: T.signature(n)); T.now = n; env = variables(T.sigs[n], [])
        def free(x): 
            if x[0] == 'dict': T.free_dictionary(n, x[2], env)
            if x[0] == 'typed': T.code(x[3], env)
        for i, l in enumerate(T.loops.get(n, [])):
            if i in T.once.get(n, ()): continue
            def loop():
                if not T.fun(l[2], env)[0]: raise Refused('a local value that contains itself')
                for x in l[3]: free(x)
            ask(loop)
        for text, t, fr, mark in T.args.get(n, []): ask(lambda: (T.fun(t, env), [free(x) for x in fr]))
        return [('end', 'has no end', 'a local value that contains itself') if 'a local value' in r[2] else r for r in out]

    # rings: the strongly connected parts of the call graph, where a dictionary
    # counts with all its names, as in the kit
    part = components({n: [c for c in calls.get(n, ()) if c in ours] for n in ours})
    def rings(n):
        out = []; others = sorted(m for m in part[n] if m != n and m in user)
        if others: out.append(('ring', 'functions in a ring', str(len(others) + 1)))
        elif len(part[n]) > 1: out.append(('ring', 'function in a ring with a method of its instance', ''))
        ls = loops(parsed(core[n]))
        if any(k > 1 for k, _ in ls): out.append(('ring', 'local loops in a ring', str(max(k for k, _ in ls))))
        if any(n in tops(e) for _, ds in ls for e in ds): out.append(('ring', 'local loop that calls the function around it', ''))
        elif n in calls[n] and any(f'(top {n})' in re.sub(r'`([^\s()]+)', lambda x: f'(top {spell(*split(ours[n][0], x[1]))})', a[0]) or a[0].strip() == f'(top {n})' for a in T.args.get(n, [])): out.append(('ring', 'function passed on that calls the function around it', ''))
        return out
    def file_needed(n): return len(part[n]) > 1 or n in calls[n] or any(i not in T.once.get(n, ()) for i in range(len(T.loops.get(n, [])))) or any(k > 1 for k, _ in loops(parsed(core[n])))
    own, entered, reach = {}, {}, {}
    for n in user:
        lib, _ = down[n]; first = []
        if n in named and 'refused by the plugin' in named[n] or n in io and core[n].startswith('refused'): first = [('plugin', group_of(n, named.get(n, core[n])), re.sub(r'.*no form for the |".*', '', named.get(n, core[n]))[:40])]
        if stateful(sig(n)): first.append(('linker', 'IO and state', 'its type'))
        for g, a in stopped(n).items() if n not in named else ():
            if g not in [x[1] for x in first]: first.append(('linker', g, a))
        ts = [r for r in typed(n) if not (stateful(sig(n)) and r[1] == 'IO and state')]; rs = rings(n); later = []
        for l in sorted({k[0] for k in lib if k in loop} - hand):
            if any(re.search(r, l) for r, _ in OWNERS): continue
            later += [r for r in (typed(l) if l not in ours and '$' not in l else [('type', 'method that is a loop: no type is printed', l)] if '$' in l else [('type', 'loop that GHC made of a function', '')]) if r[1].startswith(('class', 'call stack')) or 'method' in r[1]]
            later.append(('library', 'library loop without a hand file', l))
        for m in sorted(hand & {k[0] for k in lib}):
            try:
                if None in T.used_at(n, m, tuple(('var', i) for i in range(9))): later.append(('library', 'library loop at a type that has no code', m))
            except Exception: pass
        ends = [('end', 'has no end', x) for x in sorted({k[0] for k in lib} & ENDLESS)]
        if always(parsed(core[n]), n, constant(n)) or always(parsed(core[n]), None, False): ends.append(('end', 'has no end', 'each path that does not fail calls it again or enters a local loop that does not end'))
        own[n] = list(dict.fromkeys(first + ts + rs + later + ends))
        entered[n] = own[n] if file_needed(n) else [r for r in own[n] if r not in ts or r in later]
        reach[n] = {('loop', k[0]) for k in lib if k in loop} | {('class', r[2]) for r in own[n] if r[1] == 'class'}
    out = []
    for n in sorted(user):
        seen, todo = {n}, list(down[n][1])
        while todo:
            c = todo.pop()
            if c not in seen: seen.add(c); todo += down[c][1]
        seen.discard(n); under = {r for c in seen for r in entered[c]}
        out.append((f'{ours[n][0]}:{ours[n][1]}', 'constant' if constant(n) else 'function', own[n], sorted(under), sorted(reach[n].union(*[reach[c] for c in seen]))))
    return out

def components(graph):
    """for each name, the names that it reaches and that also reach it,
    including itself; Tarjan's algorithm, without recursion
    """
    index, low, stack, on, out = {}, {}, [], set(), {}
    for root in graph:
        if root in index: continue
        work = [(root, iter(graph[root]))]; index[root] = low[root] = len(index); stack.append(root); on.add(root)
        while work:
            n, it = work[-1]
            for c in it:
                if c not in index: index[c] = low[c] = len(index); stack.append(c); on.add(c); work.append((c, iter(graph[c]))); break
                if c in on: low[n] = min(low[n], index[c])
            else:
                work.pop()
                if work: low[work[-1][0]] = min(low[work[-1][0]], low[n])
                if low[n] == index[n]:
                    group = set()
                    while True:
                        x = stack.pop(); on.discard(x); group.add(x)
                        if x == n: break
                    for x in group: out[x] = group
    return out

def tables():
    tool = f'{MADE}/survey/tool'
    if not os.path.exists(tool) or os.path.getmtime(tool) < os.path.getmtime(f'{here}/Survey.hs'):
        r = run(ON, f'{GHC_TREE}/_build/stage1/bin/ghc', '-XGHC2024', '-package-env', '-', '-Wall', '-O1', '-v0', '-outputdir', f'{OUT}/tool.o', '-o', tool, f'{here}/Survey.hs')
        if r.returncode: sys.exit(r.stderr)
    r = run(tool, input=open(f'{OUT}/facts').read()); absent = [l.split('\t') for l in open(f'{OUT}/absent')]
    text = r.stdout + (f'\nNot printed: ' + '; '.join(f'`{a}` ({b.strip()})' for a, b in absent) + '.\n' if absent else '')
    open(f'{OUT}/tables.md', 'w').write(text); return text

if __name__ == '__main__':
    os.makedirs(OUT, exist_ok=True); what = sys.argv[1:]; facts = f'{OUT}/facts'
    if what[:1] in (['function'], ['sample']):
        rows = [l.rstrip('\n').split('\t') for l in open(facts)]
        if what[0] == 'function': rows = [r for r in rows if what[1] in r[0] and r[1].split(':', 1)[1] == what[2]]
        else: random.seed(int(what[2])); rows = random.sample(rows, int(what[1]))
        for r in rows: print(f'{r[0]} {r[1]} ({r[2]})\n   itself: {r[3] or "nothing"}\n   below: {r[4] or "nothing"}')
        sys.exit()
    os.path.exists(facts) and shutil.copy(facts, facts + '.before')
    t0 = time.time(); show = lambda rs: '; '.join('|'.join(r) for r in rs); files = facts, f'{OUT}/absent'; f, absent = (open(x + '.part', 'w') for x in files)
    for p in programs():
        if what and not any(w in p for w in what): continue
        t = time.time(); why = printed(p); t1 = time.time()
        # a separate test: if a program is missing, all its functions are
        # missing too
        print('nofib', f'{p}.printed', 'failed' if why else 'passed', why or '', sep='\t', flush=True)
        if why: absent.write(f'{p}\t{why}\n'); continue
        for n, kind, own, under, reach in analysed(p): f.write('\t'.join([p, n, kind, show(own), show(under), show(reach)]) + '\n')
        f.flush(); print(p, f'{t1 - t:.1f} {time.time() - t1:.1f}', file=sys.stderr, flush=True)
    # so that a run that is stopped leaves the files of the previous one, also
    # for clauses.py
    f.close(); absent.close(); [os.replace(x + '.part', x) for x in files]; print(tables()); us = os.times()
    open(f'{OUT}/made', 'w').write(''.join(f'{x}\n' for x in sorted(LEFT))); print(f'{len(LEFT)} functions that GHC made beside one of the same name are not counted; they are in MADE/survey/made')
    print(f'{time.time() - t0:.0f} s, of which on the CPU {us.user + us.system + us.children_user + us.children_system:.0f} s')
