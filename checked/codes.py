"""The types that the plugin printed (DIR/build/*.types, and
MADE/library/*.types for GHC's modules), as codes of `Types.antt`. AnTT
checks the output of shapes.py and skeleton.py, which use this module. But
said.py, properties/stated.py and prove.sh use it too: `Types` and `marks`
determine what a theorem says and on which condition it holds, and only the
tests check that.

A code is a tuple:

  ('nat',) ..               a type without arguments
  ('list', a)
  ('both', a, b)            a pair
  ('later', fun)            a function or an argument that may have no value
  ('pure', a, b)            a function that has a value at each argument
  ('var', i)                the i-th type variable of a function
  ('own', NAME, (code, ..)) a data type without a separate code, at these
                            arguments

A `fun` is ([argument codes], result code).
"""
import json, os, re, sys
# also for the modules that import this one
from names import OWN, WIDE, imports, lower, word
# a string of n characters, or a list of n numbers, is n nested calls
sys.setrecursionlimit(100000)

CODES = {'GHC.Internal.Bignum.Natural:Natural': 'nat', 'GHC.Internal.Bignum.Integer:Integer': 'whole', 'GHC.Internal.Prim:Int#': 'int', 'GHC.Internal.Prim:Char#': 'char',
         'GHC.Internal.Types:Bool': 'bool', 'GHC.Internal.Tuple:Unit': 'unit'}
BOXED = {'GHC.Internal.Types:Int': 'int', 'GHC.Internal.Word:Word8': 'byte', 'GHC.Internal.Types:Char': 'char'}
CODES |= {f'GHC.Internal.Prim:Word{b}#': f'word{b}' for b in (16, 32, 64)} | {'GHC.Internal.Prim:Word#': 'word64', 'GHC.Internal.Prim:Word8#': 'byte', 'GHC.Internal.Prim:Int64#': 'int'}
BOXED |= {f'GHC.Internal.Word:Word{b}': f'word{b}' for b in (16, 32, 64)} | {'GHC.Internal.Types:Word': 'word64', 'GHC.Internal.Int:Int64': 'int'}
# the code for what a run is told nothing about: an implicit argument such as
# the call stack, and a method that has no code, such as one with an additional
# type variable
SILENT = ('later', ((), ('unit',)))
# The methods of these classes may have no value at some argument, such as `-`
# of `Natural` or `div`, so they return an outcome; those of all other classes
# are taken to have a value.
LATER = set('Num Integral Enum Real Fractional Floating RealFrac RealFloat Bits FiniteBits Ix'.split())
MADE = {'GHC.Internal.Types:List': 'list', 'GHC.Internal.Maybe:Maybe': 'maybe', 'GHC.Internal.Tuple:Tuple2': 'both'}

# lists that may be infinite, tree/Open.antt: the type of a list at the places
# where a hand file has the code `endless`
OPEN = '(kit):OpenList'  # no module of a program has this name
OPEN_NAMES = ('OpenList Cells ended cell stops said endless open-behind open-before open-silence open-seen open-kept seen-kept before-behind open-cut cut-start cut-cut cut-said cut-next firsts cells cells-none part has_cells has '
              'iterated from_by from_by-sum ahead ahead_cells map_cells map_open map-cut paired zip_cells while_cells out_cells comes_out cells_in ahead_of ahead-cut turning turning-again rounds_of rounds-cut how_many counts last-one one-less').split()
def endless_files():
    """The functions with a file in library/ for infinite lists: for each
    whether its result is one, and which of its arguments are; and the
    functions whose file has the word `ends`, since they use an infinite list
    only internally.
    """
    here = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'library'); files, ends = {}, set()
    for f in sorted(os.listdir(here)):
        first, rest = open(f'{here}/{f}').read().split('\n', 1); n, *words = first.split(':', 1)[1].split()
        if 'ends' in words: ends.add(n)
        if 'endless' in words: *args, result = [x.strip() for x in re.search(r'(?m)^\S+_type = (.*)$', rest)[1].split('⇒')]; files[n] = result == 'to endless', [i for i, a in enumerate(args) if a == 'endless']
    return files, ends

def library_file(base):
    """Writes Lib.antt, which names every module in the folder, in the order of
    their names.
    """
    src = f'{base}/antt/src'
    open(f'{src}/Lib.antt', 'w').write(''.join(f'pub mod {f[:-5]}\n' for f in sorted(os.listdir(src)) if f.endswith('.antt') and f != 'Lib.antt'))

def unfinished(clause):
    """Whether a clause has an `unfinished` other than that of a range test. In
    `cond (ltb e 256) (gives e) unfinished`, which tests that a word is
    in range, a bound in the proof rules the `unfinished` out, mostly by
    `grind`.
    """
    return re.search(r'\bunfinished\b', re.sub(r'cond (?:\{[^{}]*\} )?\(ltb (.+?) \d+\) \(gives (?:\1|\(\1\))\) unfinished', 'in_range', ' '.join(clause.split())))

def waits(clause):
    """Whether each such place is behind a test on an outcome that the run does
    not know yet, `some_value (..)` or `elim (..) [ gives x ↦ true | throws
    ↦ true | unfinished ↦ false ]`, by which the run chooses between the
    entries of a callee at two types, and one branch of the test is without
    such a place: then it may disappear once the value of the call is known.
    """
    s, test = ' '.join(clause.split()), re.compile(r'\bsome_value\b|unfinished ↦ false \]')
    def after(i):
        """the place after the argument that begins at i"""
        depth = 0
        for j in range(i, len(s) + 1):
            if j == len(s) or depth == 0 and j > i and s[j] in ' )]': return j
            depth += (s[j] in '([{') - (s[j] in ')]}')
    # from the innermost outwards
    for at in [m.end() for m in re.finditer(r'(?<![\w-])cond (?:\{[^{}]*\} )?', s)][::-1]:
        ends = [after(at)]; ends += [after(ends[0] + 1)]; ends += [after(ends[1] + 1)]
        if not test.search(s[at:ends[0]]): continue
        ways = [w for w in (s[ends[1] + 1:ends[2]], s[ends[0] + 1:ends[1]]) if not unfinished(w)]
        # otherwise it may be in the test of an enclosing one
        if ways: s = s[:s.rfind('cond', 0, at)] + ways[0] + s[ends[2]:]
    return bool(test.search(clause)) and not unfinished(s)

def instance_of(core, calls, n):
    """For a method that GHC named `$c==_20`: the instance, and the method
    without the number; otherwise None.
    """
    m = re.fullmatch(r'\$c(.+?)(?:_\d+)?', n.split('`', 1)[1])
    at = [d for d in core if m and d.split('`', 1)[1].startswith('$f') and n in calls[d]]
    return (at[0], m[1]) if at else None
def named(core, calls, name):
    """The functions of a program that a hand file calls
    NAME: `Classes`$fEqList.==` is a method of an instance.
    """
    if '.' in name and (d := name.split('.', 1))[0] in core and '`$f' in d[0]: return [n for n in calls[d[0]] if instance_of(core, calls, n) == (d[0], d[1])]
    return [n for n in core if n == name or n.split('`', 1)[1] == name]

NO_POINTER, NO_CHARACTER = 'if GHC never finds two pointers equal', 'if no number below 0 or above 0x10FFFF is made a character'
# The functions that turn a number into a character without a check of its
# size. All but the first two take the number from the bytes at an address, and
# three are in GHC.Internal.CString, which Link.hs calls `Types`.
UNSEEN = {'Prim`chr#', 'Base`unsafeChr', 'Types`unpackCStringUtf8#', 'Types`unpackAppendCStringUtf8#', 'Types`unpackFoldrCStringUtf8#', 'Encoding_UTF8`utf8DecodeCharAddr#', 'Encoding_UTF8`utf8DecodeCharPtr'}
def marks(linked, names):
    """The conditions on GHC that a theorem about one of these NAMES depends on,
    since something that is linked for it has a value on the machine that GHC
    need not return. There are two cases:

    - GHC's test whether two values are the same object in memory, for which
    the machine returns no, by a row of trusted/primitives.rows;
    - a function of the program that uses one of UNSEEN, which turn a number
    into a character without a check of its size. GHC takes a comparison of
    that character with the greatest one as decided.
    """
    core, todo, seen = linked['core'], list(names), set()
    named_in = lambda n: re.findall(r'\(top ([^\s()]+)\)', core[n])
    while todo:
        if (n := todo.pop()) not in seen and n in core: seen.add(n); todo += named_in(n)
    ours = {x for n in seen - set(linked['library']) for x in named_in(n)}
    return [NO_POINTER] * ('Prim`reallyUnsafePtrEquality#' in seen) + [NO_CHARACTER] * bool(ours & UNSEEN)

class Refused(Exception):
    pass

def parse(s):
    out = [[]]
    for t in re.findall(r'\(,+\)|"(?:[^"\\]|\\.)*"|[()]|[^\s()"]+', s):
        if t == '(': out.append([])
        elif t == ')': x = out.pop(); out[-1].append(x)
        else: out[-1].append(t)
    return out[0][0]

def variables(t, seen):
    if isinstance(t, list):
        if t and t[0] == 'v' and t[1] not in seen: seen.append(t[1])
        for x in t[1:]: variables(x, seen)
    return seen

def core_of(text):
    """the Core in a string, in the form that `parse` returns"""
    return parse(re.sub(r'\{-.*?-\}', '', text))

def passed(e):
    """The expressions that an expression passes on, in the order of `passed` in
    Kit.antt.
    """
    if not isinstance(e, list): return []
    if e[0] == 'app': return passed(e[1]) + [e[2]] + passed(e[2])
    if e[0] == 'bind': return [e[1]] + passed(e[1]) + passed(e[2])
    return [x for a in e[1:] for x in passed(a)]

def tops(e):
    """the names in an expression"""
    if not isinstance(e, list): return set()
    if e[0] == 'top': return {e[1]}
    return set().union(*map(tops, e[1:])) if len(e) > 1 else set()

def spine(e):
    """the head of a call and the number of its arguments, looking through `$`"""
    n = 0
    while isinstance(e, list) and e[0] == 'app':
        if isinstance(e[1], list) and e[1][0] == 'app' and e[1][1] == ['top', 'Base`$']: e = e[1][2]; n += 1
        elif e[1] == ['top', 'Base`$']: e = e[2]
        else: e = e[1]; n += 1
    return e, n

def calls_of(e):
    """Each call in an expression: its head and the number of its arguments; the
    calls inside a call come after it.
    """
    if not isinstance(e, list): return []
    head, n = spine(e)
    if e[0] == 'app':
        inner, x = [], e
        while isinstance(x, list) and x[0] == 'app':
            if isinstance(x[1], list) and x[1][0] == 'app' and x[1][1] == ['top', 'Base`$']: inner += calls_of(x[2]); x = x[1][2]
            elif x[1] == ['top', 'Base`$']: x = x[2]
            else: inner += calls_of(x[2]); x = x[1]
        return [(head, n)] + inner + (calls_of(head) if head[0] != 'top' else [])
    if e[0] == 'top': return [(e, 0)]
    return [c for a in e[1:] for c in calls_of(a)]

def method(core, e):
    """The definition of a method that is selected from a named instance, such
    as `foldr` from `$fFoldableList`; otherwise None.
    """
    if e[0] == 'app' and isinstance(e[1], list) and e[1][0] == 'field' and isinstance(e[2], list) and e[2][0] == 'top' and e[2][1] in core:
        xs, d = [], core_of(core[e[2][1]])
        while isinstance(d, list) and d[0] == 'app': xs.append(d[2]); d = d[1]
        if isinstance(d, list) and d[0] == 'con' and int(e[1][1]) < len(xs): return xs[int(e[1][1])]
def near(core, calls):
    """For each name, the names that its definition uses: like `calls`, except
    that where a method is selected from a named instance, only that method
    counts and not the rest of the instance.
    """
    def names(e, out):
        if not isinstance(e, list): return
        if m := method(core, e): return names(m, out)
        if e[0] == 'top': out[e[1]] = 0
        for x in e[1:]: names(x, out)
    o = {}
    for n in calls:
        if not any(core.get(n, '').count(f'(top {m})') and '`$f' in m for m in calls[n]): o[n] = calls[n]; continue
        got = {}; names(core_of(core[n]), got); o[n] = list(got)
    return o

def head_of(t):
    """the constraints of a type, and the type after the last arrow"""
    cs = []
    while t[0] in ('all', '=>', '->'): cs += [t[1]] if t[0] == '=>' else []; t = t[2]
    return cs, t

class _Texts(dict):
    """the definitions of a program, each parsed once"""
    def __init__(self, core): self.core = core
    def __contains__(self, n): return n in self.core
    def __missing__(self, n): self[n] = core_of(self.core[n]); return self[n]
class Types:
    def __init__(self, base):
        self.linked = json.load(open(f'{base}/build/linked.json')); self.near = near(self.linked['core'], self.linked['calls'])
        self.sigs, self.loops, self.data, self.args, uses, of_method = {}, {}, {}, {}, [], []; at, self.once = {}, {}
        # the names of the functions in the program's modules, also of those
        # that nothing here uses
        self.words = set()
        # DIR/partial names the functions whose function arguments may have no
        # value at some argument: `later` instead of `pure`
        self.partial = open(f'{base}/partial').read().split() if os.path.exists(f'{base}/partial') else []
        self.now = None  # the function whose type is being read
        self.whole = False
        # whether `good` needs the bound of characters: few functions calculate
        # with them
        self.chars = False
        # DIR/kinds has the types of the program that AnTT already has, with a
        # line `TYPE MODULE [CONSTRUCTOR=NAME ..]` for each, or `TYPE{PARAMETER}
        # ..` where the argument of the type is implicit in AnTT. A constructor
        # without a NAME has its Haskell name with a small first letter.
        lines = [l.split() for l in open(f'{base}/kinds')] if os.path.exists(f'{base}/kinds') else []
        self.given = {l[0].split('{')[0]: (l[1], dict(x.rsplit('=', 1) for x in l[2:])) for l in lines if l}
        self.implicit = {n: p[:-1] for l in lines if l and '{' in l[0] for n, p in [l[0].split('{')]}
        library = (os.environ.get('MADE') or os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'made')) + '/library'
        types_in = lambda d: {f[:-6] for f in os.listdir(d) if f.endswith('.types')} if os.path.isdir(d) else set()
        # the linker stops at a function of such a module, but types do not
        # occur in Core
        self.both = types_in(f'{base}/build') & types_in(library)
        paths = [(p, mark) for module, mark in self.linked['modules'].items() for p in [f'{library}/{module}.types', f'{base}/build/{module}.types'] if os.path.exists(p)]
        # the modules of the library first, so that where two modules have the
        # same mark the `sig` of the program is the one that stays
        for path, mark in sorted(paths, key=lambda p: not p[0].startswith(library)):
            for line in open(path):
                # Nearly all lines of a library module are about names that
                # the program does not use. Such a line is recognised by its
                # beginning, since parsing it takes long. In a module of the
                # program each `sig` counts, see `words`.
                if path.startswith(library) and (m := re.match(r'\((?!data )[^\s()"]+ `([^\s()"]+)', line)) and mark + '`' + m[1].replace('.', 'dot') not in self.linked['core']: continue
                it = parse(line)
                if it[0] == 'data' and [c[0] for c in it[3:]] != [c[0] for c in self.data.get(it[1], it[2:])[1:]]: sys.exit(f'STOP: two modules have different constructors for the type {it[1]}')
                if it[0] == 'data': self.data[it[1]] = it[2:]; continue
                name = mark + '`' + it[1][1:].replace('.', 'dot')
                if it[0] == 'sig' and not path.startswith(library): self.words.add(lower(word(it[1][1:].replace('.', 'dot'))))
                if name not in self.linked['core']: continue
                if it[0] == 'sig': self.sigs[name] = it[2]
                elif it[0] == 'arg': self.args.setdefault(name, []).append([it[2][1:-1].replace('\\"', '"').replace('\\\\', '\\')] + it[3:] + [mark])
                elif it[0] == 'at': at.setdefault((name, int(it[2])), []).append(it[3])
                elif it[0] == 'once': self.once.setdefault(name, set()).add(int(it[2]))
                elif it[0] == 'method':
                    xs, d = [], self.linked['raw'].get(mark + ' ' + it[3][1:])
                    e = core_of(self.linked['core'][d]) if d in self.linked['core'] else None
                    while isinstance(e, list) and e[0] == 'app': xs.append(e[2]); e = e[1]
                    if int(it[2]) < len(xs) and xs[int(it[2])][0] == 'top': of_method.append((name, xs[int(it[2])][1], it[4], d, int(it[2])))
                # a method has no name in the program: `.foldr`
                elif it[0] == 'use': uses.append((name, self.linked['raw'].get(mark + ' ' + it[2][1:]) or '.' + it[2][1:].split(':')[-1], it[3]))
                else: self.loops.setdefault(name, []).append(it[2:] + [mark])
        uses += [(by, g, self.reordered(g, ts, d, k)) for by, g, ts, d, k in of_method]
        self.generalised(at); self.uses = uses
        self.instances(uses)
        # the types in `own` that contain themselves, directly or through
        # others: each with its group, whose members are neighbours in `own`
        self.recursive = {}
        self.why = {}  # why a type was refused
        # the instances of the data types, each after the types in its fields
        self.own = []
        # for `reach`: the path to here, the types that have no place in `own`
        # yet, and for each the first of `open` that it leads back to
        self.stack, self.open, self.low = [], [], {}
        for name in self.linked['core']:
            if name in self.linked['library'] or name not in self.sigs: continue
            env = variables(self.sigs[name], [])
            self.now = name
            for t in [self.sigs[name]] + [t for l in self.loops.get(name, []) + self.args.get(name, []) for t in ([l[2]] + [x[3] for x in l[3] if x[0] == 'typed'] if len(l) == 6 else [l[1]] + [x[3] for x in l[2] if x[0] == 'typed'])]:
                try: self.fun(t, env)
                except Refused: pass
        self.files, self.ends = endless_files(); self.known_never = {}
        # `own` is complete: shapes.py has printed it, and the codes of type
        # variables are numbered from its end
        self.dictionaries(); self.open_lists(); self.whole = True

    def reordered(self, g, ts, d, k):
        """The types at which a method is used, the K-th from the end of the
        instance D, in the order of the type variables of G, the function
        that the instance has for it. For `foldl'` the order differs between
        the method and the function on lists.
        """
        def binders(t):
            vs = []
            while t[0] in ('all', '=>'): vs += [t[1]] if t[0] == 'all' else []; t = t[2]
            return vs, t
        c = head_of(self.sigs[d])[1] if d in self.sigs else ['no']
        if c[0] != 'c' or c[1] not in self.data or g not in self.sigs: return ts
        fields = self.data[c[1]][1][2]
        if k >= len(fields): return ts
        (vs, t), (ws, u), of = binders(fields[-1 - k]), binders(self.sigs[g]), {}
        def along(t, u):
            if t[0] == 'v' and u[0] == 'v': of.setdefault(u[1], t[1])
            elif t[0] == u[0] == '->' or t[0] == u[0] == 'c' and t[1] == u[1]: [along(x, y) for x, y in zip(t[1:], u[1:]) if isinstance(x, list) and isinstance(y, list)]
        along(t, u)
        return [ts[vs.index(of[w])] for w in ws] if len(ts) == len(vs) == len(ws) and all(of.get(w) in vs for w in ws) else ts

    def is_class(self, name): return name in self.data and any(c[1] in ('class', 'unary') for c in self.data[name][1:])

    def dictionary_of(self, name):
        """Whether a name is a dictionary, or makes one from others, of a class
        whose dictionaries are data of the program (`own`).
        """
        if name not in self.sigs or not re.match(r'\$[fd]', name.split('`', 1)[1]): return False
        t = head_of(self.sigs[name])[1]
        if t[0] != 'c' or not self.is_class(t[1]) or t[1] not in [x[1] for x in self.own]: return False
        try: return bool(self.signature(name))
        except Refused: return False

    def constrained(self, name):
        "whether a function is given a dictionary of a class that has a code"
        own, rec = list(self.own), dict(self.recursive)
        try: return name in self.sigs and any(c[0] == 'c' and self.is_class(c[1]) for c in head_of(self.sigs[name])[0]) and bool(self.signature(name))
        except Refused: return False
        # a query does not count as a use
        finally: self.own[:] = own; self.recursive = rec

    def dictionaries(self):
        """Puts the types of the dictionaries into `own`. They are taken from
        each function with a class constraint that gets a file because it
        is a loop or passes a function on, at its type variables and at the
        types at which the program uses it.
        """
        calls = self.near
        def loops(n):
            seen, todo = set(), list(calls.get(n, ()))
            while todo:
                x = todo.pop()
                if x == n: return True
                if x not in seen: seen.add(x); todo += calls.get(x, ())
            return False
        def reach(c):
            if not isinstance(c, tuple): return
            if c[:1] == ('own',): self.reach(c)
            for x in c: reach(x)
        # of GHC's library only the functions with a hand file for all programs
        # (library/): another loop of it gets no entry, and its class would
        # bring in types that nothing here mentions
        here = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'library')
        files = {open(f'{here}/{f}').readline().split(':', 1)[1].split()[0].split('.')[0] for f in os.listdir(here)}
        filed = lambda n: n not in self.linked['library'] or n in files or any(d in files and '`$f' in d for d in calls if n in calls[d])
        wanted = [n for n in calls if n in self.sigs and not (n.split('`', 1)[1].startswith('$f')) and self.constrained(n) and filed(n) and (self.loops.get(n) or self.args.get(n) or n not in self.linked['library'] or loops(n))]
        # the functions that the program uses: a library function that nothing
        # calls says nothing about the types
        come, go = set(), [n for n in calls if n not in self.linked['library']]
        while go:
            n = go.pop()
            if n not in come: come.add(n); go += calls.get(n, ())
        wanted = [n for n in wanted if n in come]
        for n in wanted:
            for l in self.loops.get(n, []) + self.args.get(n, []):
                for t in [x[2] for x in (l[3] if len(l) == 6 else l[2]) if x[0] == 'dict']:
                    try: self.code(t, variables(self.sigs[n], []))
                    except Refused: pass
        def use(n, at):
            try: f = self.signature(n)[0]; reach(tuple(self.put(c, at) for c in [*f[0], f[1]]))
            except Refused: pass
        seen, todo = set(), [(n, tuple(('var', i) for i in range(len(variables(self.sigs[n], []))))) for n in calls if n in self.sigs and n not in self.linked['library']]
        while todo and len(seen) < 3000:
            n, at = todo.pop()
            if (n, at) in seen: continue
            seen.add((n, at))
            if n in wanted: use(n, at)
            # the types are numbered in this order, and the order of a set
            # differs from run to run
            todo += [(m, x) for m in calls.get(n, ()) if m in self.sigs for x in sorted((x for x in self.used_at(n, m, at) if x is not None), key=str)]
        # the instances of these classes, at the types at which they are used
        classes = {x[1] for x in self.own}
        for n, at in sorted(seen, key=str):
            if re.match(r'\$[fd]', n.split('`', 1)[1]) and (t := head_of(self.sigs[n])[1])[0] == 'c' and t[1] in classes and self.is_class(t[1]): use(n, at)
        # A data type of GHC's library that only a library function passes to a
        # loop, as `inits` passes its `SnocBuilder` to `map` and `scanl'`: the
        # entry of the loop is at that type. This excludes a function with a
        # class constraint, see `filed`.
        for n, at in sorted(seen, key=str):
            if n in self.linked['library'] and (n in files or self.loops.get(n) or loops(n)) and not self.constrained(n): use(n, at)

    # ---- infinite lists, as far as the Core shows them. If one is missed here,
    # a hand file cannot name it either; if there is one too many, it is a type
    # that is not used.

    def leaves(self, e, env=()):
        """The subexpressions that can be the value of an expression, each with
        its environment, the last binding first. An entry of the environment
        is the body of a loop or another bound expression, None if nothing is
        known, or `fields`, which stands for any number of entries, since the
        Core does not say how many fields a constructor has.
        """
        h = e[0] if isinstance(e, list) else e
        if h == 'lam': yield from self.leaves(e[1], (None, *env))
        elif h == 'bind': yield from self.leaves(e[2], (('is', e[1], env), *env))
        elif h == 'letrec':
            defs, d = [], e[1]
            while isinstance(d, list): defs.append(d[1]); d = d[2]
            inner = (*(('loop', x) for x in defs), *env)
            yield from self.leaves(e[2], (*(('loop', x, inner) for x in defs), *env))
        elif h == 'case':
            a = e[2]
            while isinstance(a, list):
                yield from self.leaves(a[-2], ('fields', None, *env) if a[0] == 'alt' else (None, *env)); a = a[-1]
        elif h != 'raise': yield e, env
    def call(self, e):
        """The function that an expression calls and its arguments, looking
        through `$` and through a method that is selected from a named
        instance.
        """
        xs = []
        while e[0] == 'app':
            if f := method(self.linked['core'], e): e = f; break
            if e[1][0] == 'app' and e[1][1] == ['top', 'Base`$']: xs.append(e[2]); e = e[1][2]
            elif e[1] == ['top', 'Base`$']: e = e[2]
            else: xs.append(e[2]); e = e[1]
        return e, xs[::-1]
    def without_end(self, e, env, trust=frozenset(), asked=frozenset(), known=None):
        """Whether the list that an expression returns is infinite, judged by
        its Core, or None where it is an exception in every case.

        ASKED has the functions and the bodies of loops that the question
        is about. After an element, or after a list that is prepended, they
        are in TRUST, and there they are assumed to return infinite lists. A
        function that calls itself without an element first, such as `f n = f
        (n + 1)`, returns no such list.

        KNOWN has, for the bound expressions that are finite or an exception,
        the expression and which of the two it is. It is needed because the
        function that GHC binds for the remaining cases can occur in each
        case, one nested in another.
        """
        known = {} if known is None else known
        def at(env, i):
            """the loops, or other expressions, that the I-th variable may be
            bound to
            """
            places, out = {i}, []
            for x in env:
                if x == 'fields': places = {p - k for p in places for k in range(min(p, 4) + 1)}; continue
                if 0 in places and x: out.append(x)
                places = {p - 1 for p in places if p}
                if not places: break
            return out
        def bound(d):
            """the same for what a variable is bound to"""
            loop, text, *its = d; me = id(text)
            if loop == 'loop' and me in trust: return True
            # a loop of the same group, or one that calls itself without an
            # element first
            if not its or me in asked: return False
            if me not in known: known[me] = text, self.without_end(text, its[0], trust, asked | ({me} if loop == 'loop' else set()), known)
            got = known[me][1]
            # this result may depend on what is in TRUST here
            if got: del known[me]
            return got
        def leaf(x):
            e, xs = self.call(x[0]); env = x[1]
            if e == ['con', '1'] and len(xs) == 2: return bool(self.without_end(xs[1], env, trust | asked, known=known))
            if e[0] == 'var':
                can = [bound(d) for d in at(env, int(e[1]))]
                # None: a call of the function that GHC binds for the remaining
                # cases, where that is an exception
                return True in can or (None if xs and None in can else False)
            if e[0] != 'top': return False
            if e[1] in trust or e[1] in asked: return e[1] in trust
            if e[1] in self.files: gives, its = self.files[e[1]]; now = (trust | asked, frozenset()) if e[1] == 'Base`++' else (trust, asked); return gives and all(i < len(xs) and bool(self.without_end(xs[i], env, *now, known)) for i in its)
            return self.never(e[1], trust, asked)
        some = None
        for x in self.leaves(e, env):  # the first finite one decides
            if (found := leaf(x)) is False: return False
            some = found or some
        return some
    def list_of(self, t):
        """For a printed type: the type of the elements, if the type after the
        last arrow is a list; otherwise None.
        """
        while t[0] in ('all', '=>', '->'): t = t[2]
        return t[2] if t[0] == 'c' and t[1] == 'GHC.Internal.Types:List' else None
    def never(self, name, trust=frozenset(), asked=frozenset()):
        """Whether the list that a function returns is infinite for all
        arguments, as far as its definition shows it.
        """
        if name not in self.sigs or name not in self.linked['core'] or not self.list_of(self.sigs[name]) or name in self.ends: return False
        # a function of GHC's library needs a file for it in library/; but `[n
        # ..]` is a method of an instance
        if name in self.linked['library'] and '`$c' not in name: return False
        if name not in self.known_never or trust and self.known_never[name]:
            got = bool(self.without_end(core_of(self.linked['core'][name]), (), trust, asked | {name}))
            # that the list is infinite may depend on what is assumed there;
            # that it is finite does not
            if trust and got: return got
            self.known_never[name] = got
        return self.known_never[name]
    def never_loop(self, name, i):
        """the same for the I-th local loop of the function"""
        if not self.list_of(self.loops[name][i][2]): return False
        found = []
        def loops(e):  # in the order of `loops` in Kit.antt
            if not isinstance(e, list): return
            if e[0] == 'letrec' and e[1][2] == 'no_def': found.append(e[1][1])
            for x in e[1:]: loops(x)
        loops(core_of(self.linked['core'][name]))
        # nothing is known about the free variables except the loop itself
        return i < len(found) and bool(self.without_end(found[i], (('loop', found[i]),), asked=frozenset({id(found[i])})))
    def makers(self, name):
        """Whether the definition of a function makes an infinite list by
        itself: it is such a function of library/, or its list, or that of a
        loop in it, is infinite.
        """
        if name in self.files: gives, its = self.files[name]; return gives and not its
        return name not in self.linked['library'] and (self.never(name) or any(self.never_loop(name, i) for i in range(len(self.loops.get(name, ())))))
    def needs_endless(self, name, filed=frozenset()):
        """Whether the definition of a function uses one that makes an infinite
        list. The functions in FILED have a file, so what they use counts
        only where they return such a list themselves. What an instance that
        is passed on uses does not count.
        """
        seen, todo = set(), [name]
        while todo:
            n = todo.pop()
            if n in seen or n in self.ends or n != name and re.search(r'`\$[fd]', n): continue
            seen.add(n)
            if self.makers(n) if n == name or n not in filed or n in self.files else self.never(n): return True
            if n == name or n not in filed: todo += self.near.get(n, ())
        return False
    def as_lists(self, f):
        """The type of a function with an ordinary list in place of each list
        that may be infinite, as in GHC.
        """
        def put(c): return ('list', c[2][0]) if c[:2] == ('own', OPEN) else tuple(put(x) if isinstance(x, (tuple, list)) else x for x in c)
        return [put(a) for a in f[0]], put(f[1])
    def kinds(self, name, filed, others=None):
        """For each function with a file in library/ for infinite lists that the
        definition of NAME uses: whether the lists that it is given there are
        infinite, with all answers as a set.

        FILED has the functions with a file, which are not entered. OTHERS
        collects, for survey.py, the library functions among these that are
        given an infinite list for which they have no file.
        """
        out, seen = {}, set()
        # XS: the pending arguments, each with its environment
        def go(e, env, xs):
            if not isinstance(e, list): return
            if len(steps) > 5000: return
            steps.append(e); h = e[0]
            if h == 'app': f, ys = self.call(e); return go(f, env, [*((y, env) for y in ys), *xs])
            if h == 'lam': return go(e[1], (('is', *xs[0]) if xs else None, *env), xs[1:])
            if h == 'bind': go(e[1], env, []); return go(e[2], (('is', e[1], env), *env), xs)
            if h == 'letrec':
                defs, d = [], e[1]
                while isinstance(d, list): defs.append(d[1]); d = d[2]
                inner = (*(('loop', x) for x in defs), *env); inner = (*(('loop', x, inner) for x in defs), *env)
                for x in defs: go(x, inner, [])
                return go(e[2], inner, xs)
            if h == 'case':
                go(e[1], env, []); a = e[2]
                while isinstance(a, list): go(a[-2], ('fields', None, *env) if a[0] == 'alt' else (None, *env), xs); a = a[-1]
                return
            if others is not None and h == 'top' and e[1] in self.linked['library'] and (e[1] in filed or e[1] in self.files) and any(self.without_end(*x) for i, (x, t) in enumerate(zip(xs, arguments(self.sigs.get(e[1])))) if self.list_of(t) and t[0] == 'c' and i not in self.files.get(e[1], (0, ()))[1]): others.add(e[1])
            if h == 'top' and e[1] in self.files and self.files[e[1]][1]:
                for i in self.files[e[1]][1]: out.setdefault(e[1], set()).add(i < len(xs) and bool(self.without_end(*xs[i])))
            elif h == 'top' and (key := (e[1], *(id(x[0]) for x in xs))) not in seen and e[1] not in filed and e[1] not in self.files and e[1] not in self.ends and e[1] in texts and not re.search(r'`\$[fd]', e[1]): seen.add(key); go(texts[e[1]], (), xs)
            for x, its in xs: go(x, its, [])
        def arguments(t):
            out = []
            while t and t[0] in ('all', '=>', '->'): out += [t[1]] if t[0] != 'all' else []; t = t[2]
            return out
        steps, texts = [], _Texts(self.linked['core']); go(texts[name], (), []); return out
    def endless_at(self, c):
        """the code of a list that may be infinite, made from the code of a list"""
        if (it := ('own', OPEN, (c[1],))) not in self.own: raise Refused(f'there is no type for an infinite list of {self.show(c[1])}: nothing in the Core shows that the program reaches one')
        return it
    def open_lists(self):
        """Puts into `own` a type of Open.antt for each infinite list that
        the program uses, by the type of its elements. These come from the
        functions that make one, at the types at which they are used, from
        functions such as `map` that are applied to one, and from the files
        of library/ for both, at the type variables of these files.
        """
        core, general = self.linked['core'], lambda n: tuple(('var', i) for i in range(len(variables(self.sigs[n], []))))
        start = [n for n in core if n not in self.linked['library'] and n in self.sigs and self.needs_endless(n)]
        start += [n for n in core if n in self.ends and n in self.sigs]
        seen, todo, out = {}, [(n, general(n)) for n in start], []
        def element(n, c, at): c = self.put(c, at); return [c[1]] if c[0] == 'list' else []
        while todo and len(seen) < 3000:
            n, at = todo.pop()
            if (n, at) in seen: continue
            seen[n, at] = 0
            for m in self.near.get(n, ()):
                if re.search(r'`\$[fd]', m) or m not in self.sigs or m in self.ends: continue
                ats = {x for x in self.used_at(n, m, at) if x is not None} if variables(self.sigs[m], []) else {()}
                todo += [(m, x) for x in sorted(ats | ({general(m)} if m in self.files else set()), key=str)]
        flows = []
        for n, at in sorted(seen, key=str):
            env = variables(self.sigs[n], []); self.now = n
            # not for other functions of GHC's library: the type puts what is
            # in it into `own`, and the fields of `CallStack` differ between
            # versions of GHC
            try: f = self.signature(n)[0] if n in self.files or n not in self.linked['library'] else None
            except Refused: f = None
            if n in self.files and f:
                gives, its = self.files[n]; inner = [x for i in its for x in element(n, f[0][i], at)]; own_ = at == general(n)
                if own_ or not its: out += inner + (element(n, f[1], at) if gives else [])
                elif gives: flows.append((inner, element(n, f[1], at)))
            elif n not in self.linked['library']:
                if f and self.never(n): out += element(n, f[1], at)
                for i, l in enumerate(self.loops.get(n, ())):
                    if not self.never_loop(n, i): continue
                    try: out += element(n, self.fun(l[2], env)[1], at)
                    except Refused: pass
        for _ in flows: out += [x for a, b in flows if a and all(x in out for x in a) for x in b]
        for c in dict.fromkeys(out):
            try: self.within(c)
            except Refused: continue
            self.own.append(('own', OPEN, (c,)))
        if out: self.data[OPEN] = [['a'], ['ended', 'plain', []], ['cell', 'plain', []]]

    def generalised(self, at):
        """Reads a local loop whose type GHC generalised, but that is used at
        one type only, at that type, together with everything in it.
        """
        def put(to, t): return t if not isinstance(t, list) else to.get(t[1], t) if t[:1] == ['v'] else [put(to, x) for x in t]
        for (name, i), tss in at.items():
            t, vs = self.loops[name][i][2], []
            while t[0] in ('all', '=>'): vs += [t[1]] if t[0] == 'all' else []; t = t[2]
            ts = {json.dumps(ts) for ts in tss if len(ts) == len(vs)}
            if len(ts) != 1: continue
            to = dict(zip(vs, json.loads(ts.pop())))
            for l in self.loops[name] + self.args.get(name, []): l[:] = [put(to, x) for x in l]

    def dictionary(self, t):
        """the name that GHC gives to the instance of a class at a type without
        arguments
        """
        if t[0] != 'c' or len(t) != 3 or not (t[2][0] == 'c' and len(t[2]) == 2 or t[2][0] == 'no'): return None
        # a type constructor without its argument, as in `Applicative Step`, is
        # printed as a string: its name
        n = '$f' + ''.join(x.split(':')[-1] for x in (t[1], t[2][1].strip('"')))
        found = [x for x in self.linked['core'] if x.split('`', 1)[1] == n]
        return found[0] if len(found) == 1 else None

    def free_dictionary(self, name, t, env):
        """How a dictionary that is free in a loop or a lambda of `name` is
        represented: by its code or by the name of the instance. Both
        skeleton.py and loop/survey.py use this.
        """
        # an implicit argument, such as the call stack
        if t[0] == 'no' or t[1].endswith(':IP'): return 'silent', SILENT
        if self.constrained(name): return 'code', self.passed(self.code(t, env))
        if self.dictionary(t): return 'named', self.dictionary(t)
        raise Refused(f'a dictionary without a name is free in it: {t}')

    def instances(self, uses):
        """Reads a polymorphic function that the program uses at one closed type
        at this type, its loops too, and records it in `inst`. The roots, the
        functions that the tree is for, are excluded: a theorem about a root
        is about its general type.

        GHC gives a type variable another unique in a local loop than in the
        signature, so a variable is found by its name. A use that selects a
        method from a dictionary that is an argument is not among USES, so
        the one type is a guess: `general` keeps the original signature.
        """
        self.inst, self.general, word_of = {}, {}, lambda v: v.split('.')[0]
        def put(at, t):
            if not isinstance(t, list): return t
            return at.get(word_of(t[1]), t) if t[:1] == ['v'] else [put(at, x) for x in t]
        for _ in self.sigs:
            before = len(self.inst)
            for name, sig in list(self.sigs.items()):
                vs = variables(sig, [])
                if not vs or name in self.inst or name in self.linked['roots']: continue
                order, t, cs = [], sig, []
                while t[0] in ('all', '=>'): (order if t[0] == 'all' else cs).append(t[1]); t = t[2]
                # the dictionaries are arguments in the Core
                for c in reversed(cs): t = ['=>', c, t]
                at = {json.dumps(ts) for by, g, ts in uses if g == name and by != name and len(ts) == len(order)}
                ts = json.loads(at.pop()) if len(at) == 1 else None
                if not ts or variables(['c', ''] + ts, []): continue
                at = {word_of(v): t for v, t in zip(order, ts)}
                self.inst[name] = at; self.general[name] = sig; self.sigs[name] = put(at, t)
                for l in self.loops.get(name, []) + self.args.get(name, []): l[:] = [put(at, x) for x in l]
                uses[:] = [(by, g, put(at, x) if by == name else x) for by, g, x in uses]
            if len(self.inst) == before: break

    def same_variables(self, by, name):
        """Whether `by` uses `name` only at the type variables of `by`, each at
        the position that it has in `by`: then what is proved of `name` holds
        there unchanged.
        """
        order, t, word_of = [], self.sigs[name], lambda v: v.split('.')[0]
        while t[0] in ('all', '=>'): order += [t[1]] if t[0] == 'all' else []; t = t[2]
        mine, its = variables(self.sigs[by], []), variables(self.sigs[name], [])
        tss = [ts for b, g, ts in self.uses if (b, g) == (by, name) and len(ts) == len(order)]
        return bool(tss) and all(len(ts) == len(order) and len(its) <= len(mine) and all((x := ts[order.index(v)])[0] == 'v' and word_of(x[1]) == word_of(m) for v, m in zip(its, mine)) for ts in tss)

    def put(self, c, at):
        """a code with the codes `at` substituted for its type variables"""
        if c[0] == 'var': return at[c[1]]
        if c[0] == 'later': return ('later', (tuple(self.put(a, at) for a in c[1][0]), self.put(c[1][1], at)))
        if c[0] == 'own': return ('own', c[1], tuple(self.put(a, at) for a in c[2]))
        return (c[0], *(self.put(x, at) for x in c[1:]))

    def used_at(self, by, name, at):
        """The codes for the type variables of `name`, in the order of its
        signature, one tuple for each use in the definition of `by`; `at` has
        the codes for the type variables of `by`. None stands for a use whose
        types are unknown, such as one at a type that has no code.
        """
        order, t = [], self.sigs[name]
        while t[0] in ('all', '=>'): order += [t[1]] if t[0] == 'all' else []; t = t[2]
        mine, its, out = variables(self.sigs[by], []), variables(self.sigs[name], []), set()
        for b, g, ts in self.uses:
            # for a use at two types the plugin prints another line with only
            # the first of them
            if (b, g) != (by, name) or len(ts) < len(order): continue
            try: out.add(tuple(self.put(self.code(ts[order.index(v)], mine), at) for v in its))
            except (Refused, ValueError): out.add(None)
        return out

    def used_by_method(self, by, name):
        """Like `used_at`, for a function that `by` reaches through a method,
        for which no types are printed: the types at which `by` uses the
        method, without the first, which is the instance. This is a guess,
        which is right if the function has the type variables of the method
        in the same order; AnTT refuses the clause if it is wrong.
        """
        def below(m, seen):
            for c in self.linked['calls'].get(m, ()):
                if c not in seen: seen.add(c); below(c, seen)
            return seen
        mine, n, out = variables(self.sigs[by], []), len(variables(self.sigs[name], [])), set()
        for b, g, ts in self.uses:
            if b != by or g[0] != '.' or len(ts) != n + 1: continue
            is_it = re.compile(r'`(\$c)?' + re.escape(g[1:]) + r'(_\d+)?$').search
            if not any(is_it(m) and (m == name or name in below(m, set())) for d, ms in self.linked['calls'].items() if '`$f' in d for m in ms): continue
            try: out.add(tuple(self.code(t, mine) for t in ts[1:]))
            except (Refused, ValueError): out.add(None)
        t = self.sigs[by]
        while t[0] in ('all', '=>'): t = t[2]
        # an instance that uses a function with one type variable: at the type
        # of the instance
        if not out and n == 1 and re.search(r'`\$(f|d)[A-Z]', by) and len(t) == 3:
            try: out.add((self.code(t[2], mine),))
            except (Refused, ValueError): pass
        return out

    def args_core(self, text, mark):
        """An expression that is passed on, from the file of types, with the
        names that the program uses; None if the plugin has no form for it.
        """
        if text == 'refused': return None
        return core_of(re.sub(r'(?<![^\s(])`([^\s()]+)', lambda m: '(top ' + self.linked['raw'].get(mark + ' ' + m[1], '?') + ')', text))

    def signature(self, name):
        "the code of a function's type, and the names of its type variables"
        self.now = name
        if name not in self.sigs: raise Refused('no type was printed')
        env = variables(self.sigs[name], [])
        return self.fun(self.sigs[name], env), env

    def early(self, name):
        """the smallest number of arguments with which the program calls a
        function, if that is less than its arity
        """
        try: arity = len(self.signature(name)[0][0])
        except Refused: return None
        ns = [n for text in self.linked['core'].values() for head, n in calls_of(core_of(text)) if head == ['top', name]]
        return min(ns) if ns and min(ns) < arity else None

    def fun(self, t, env):
        args = []
        while True:
            if t[0] == 'all': t = t[2]
            elif t[0] == '=>' and (t[1][0] == 'no' or t[1][1].endswith(':IP')): args.append(SILENT); t = t[2]
            elif t[0] == '=>':
                if not self.is_class(t[1][1]) or any(a[0] == 'no' for a in t[1][2:]): raise Refused(f'class constraint {t[1][1]}: no code for its dictionary')
                args.append(self.passed(self.code(t[1], env))); t = t[2]
            elif t[0] == '->': args.append(self.passed(self.code(t[1], env))); t = t[2]
            else: return args, self.code(t, env)

    def passed(self, c):
        "the code of an argument: a function has a value at each argument, unless DIR/partial names the function that takes it"
        return c if self.now in self.partial else self.total(c)

    def total(self, c):
        """the code c as that of a function that has a value at each argument"""
        if c[0] != 'later' or not c[1][0]: return c
        r = self.total(c[1][1])
        for a in reversed(c[1][0]): r = ('pure', a, r)
        return r

    def code(self, t, env):
        if t[0] == '!': self.within(t[1]); return t[1]
        if t[0] == 'v':
            if t[1] not in env and (at := [v for v in env if v.split('.')[0] == t[1].split('.')[0]]) and len(at) == 1: return ('var', env.index(at[0]))
            if t[1] not in env: raise Refused(f'the type variable {t[1].split(".")[0]} is not one of the function')
            return ('var', env.index(t[1]))
        if t[0] in ('->', '=>', 'all'): args, res = self.fun(t, env); return ('later', (tuple(args), res))
        if t[0] == 'no': raise Refused(f'no code for the type {t[1]}')
        name, args = t[1], t[2:]
        if (m := name.rpartition(':')[0]) in self.both: raise Refused(f'the program has a module {m} and GHC\'s library too, and the type {name} does not say which')
        if name in CODES: return (CODES[name],)
        if name in BOXED: return ('box', (BOXED[name],))
        args = [self.code(a, env) for a in args]
        if name in MADE and len(args) == (2 if MADE[name] == 'both' else 1): return (MADE[name], *args)
        if name not in self.data: raise Refused(f'no code for the type {name}')
        it = ('own', name, tuple(args))
        # the dictionary is the same as its only field
        if self.data[name][1:] and self.data[name][1][1] == 'unary': return self.constructors(it)[0][1][0]
        self.reach(it)
        return it

    def constructors(self, it):
        """the constructors of an instance, each with the codes of its fields"""
        _, name, args = it
        if name == OPEN: return [('ended', []), ('cell', [args[0], ('later', ((), it))])]
        params, cons = self.data[name][0], self.data[name][1:]
        if len(params) != len(args): raise Refused(f'{name} is not given all its arguments')
        def put(t):
            if not isinstance(t, list): return t
            return ['!', args[params.index(t[1])]] if t[:1] == ['v'] and t[1] in params else [t[0]] + [put(x) for x in t[1:]]
        if self.is_class(name): return [(c[0], [self.method(name, put(a)) for a in c[2]]) for c in cons]
        return [(c[0], [self.code(put(a), []) for a in c[2]]) for c in cons]

    def method(self, name, t):
        """the code of a method, or of a superclass, in the dictionary of a
        class
        """
        if t[0] == 'all': return SILENT  # it has an additional type variable
        try: c = self.code(t, [])
        except Refused: return SILENT
        return c if name.split(':')[-1] in LATER else self.total(c)

    def reach(self, it):
        """Puts an instance into `own`, after the types in it; types that
        contain each other are found by Tarjan's algorithm.
        """
        if it in self.own or "('param', " in str(it): return
        if self.whole and not self.stack: raise Refused(self.why.get(it) or f'the type {it[1]} at these arguments is in no function that gets a file; a file for a function of GHC\'s library with a class has to be in checked/library/')
        name = it[1]
        if it in self.open: self.low[self.stack[-1]] = min(self.low[self.stack[-1]], self.open.index(it)); return
        if name in [x[1] for x in self.open]: raise Refused(f'the data type {name} contains itself at other arguments: no form for it')
        for c in self.data[name][1:]:
            if c[1] == 'existential': raise Refused(self.why.setdefault(it, f'the constructor {c[0]} of {name} is existential or of a GADT'))
        # one more than its position: nothing leads back to it yet
        at = len(self.open); self.stack.append(it); self.open.append(it); self.low[it] = at + 1
        try:
            self.constructors(it)
            low = self.low[it]
            if low >= at:
                group = tuple(self.open[at:])
                if low == at: self.same_arguments(group); self.recursive.update({x: group for x in group})
                self.own += group; del self.open[at:]
        except Refused as e: self.why.setdefault(it, str(e)); del self.open[at:]; raise
        finally: self.stack.pop()
        if low < at: self.low[self.stack[-1]] = min(self.low[self.stack[-1]], low)

    def within(self, c):
        """Calls `reach` for each data type in a code that stands for a type
        variable of a data type: that data type may be inside itself in this
        way.
        """
        if c[0] == 'own': self.reach(c)
        elif c[0] == 'later': [self.within(x) for x in (*c[1][0], c[1][1])]
        elif c[0] not in ('var', 'param'): [self.within(x) for x in c[1:]]

    def same_arguments(self, group):
        """Refuses types that contain each other, unless each is applied to
        exactly the type variables of the first, in their order.
        """
        at = tuple(('param', p) for p in self.data[group[0][1]][0]); names = [x[1] for x in group]
        def look(c):
            if not isinstance(c, tuple): return
            if c[:1] == ('own',) and c[1] in names and c[2] != at: raise Refused(f'{c[1]} is inside {", ".join(names)} at other arguments: no form for it')
            for x in c: look(x)
        def under(c):
            if c[0] in ('later', 'pure') and any(self.has(c, ('own', n, at)) for n in names): raise Refused(f'{names[0].split(":")[-1]} contains itself inside a function: no form for it')
            for x in c[1:] if c[0] not in ('later', 'pure', 'own') else (): isinstance(x, tuple) and under(x)
        for n in names:
            look(('own', n, at))
            for _, fs in self.constructors(('own', n, at)):
                for f in fs: look(f); under(f)

    def group(self, it): return self.recursive.get(it, (it,))
    def inside(self, c, it):
        "whether a type of the group of `it` is in the code"
        return any(self.has(c, x) for x in self.group(it))

    # ---- in AnTT

    def label(self, it):
        "the word for an instance, as in colour_ty"
        same = [x for x in self.own if x[1].split(':')[-1] == it[1].split(':')[-1]]
        w = lower(word(it[1].split(':')[-1])) + ('_dict' if self.is_class(it[1]) else '')
        return w if len(same) == 1 else f'{w}{same.index(it) + 1}'

    def data_name(self, name):
        """The name of a data type; it includes the module if another module has
        a type of the same name.
        """
        own = name.split(':')[-1]
        if name == OPEN: return own
        if own in self.given: return own
        w = word(own if len({x[1] for x in self.own if x[1].split(':')[-1] == own and x[1] != OPEN}) < 2 else name.replace('.', '_').replace(':', '_'))
        # the program's `OpenList`, beside that of the kit
        return w + '_' * (OPEN in self.data and w in OPEN_NAMES)

    def con_name(self, name, con):
        if name == OPEN: return con
        if (own := name.split(':')[-1]) in self.given: return self.given[own][1].get(con) or lower(con).removesuffix('_')
        types = [x for x in {x[1]: 0 for x in self.own} if x != OPEN and any(c[0] == con for c in self.data[x][1:])]
        # a constructor `Request` beside a function `request`
        w = lower(word(con)); w += '_' * (w in self.words or w in OWN or OPEN in self.data and w in OPEN_NAMES)
        return w if len(types) < 2 else f'{w}{types.index(name) + 1}'

    def built(self, name, con, xs):
        """a constructor applied to its fields, also an infix one"""
        if self.is_class(name): return f'({", ".join(xs)})' if xs else 'tt'
        w = self.con_name(name, con)
        return f'{xs[0]} {w[1:-1]} {xs[1]}' if w[0] == w[-1] == '◌' and len(xs) == 2 else ' '.join([w, *xs])

    def places(self):
        """the modules from which a file imports the types that AnTT already
        has, with their constructors
        """
        o = {}
        for x in {x[1]: 0 for x in self.own}:
            if x != OPEN and (own := x.split(':')[-1]) in self.given: o.setdefault(self.given[own][0], []).extend([own] + [self.con_name(x, c[0]) for c in self.data[x][1:]])
        return o

    def show(self, c, top=False):
        "a code in AnTT"
        par = lambda s: s if top else f'({s})'
        if c[0] == 'own': return self.label(c) + '_ty'
        if c[0] == 'var': return par(f'any {len(self.own) + c[1]}')
        if c[0] == 'later': return par('later ' + self.show_fun(c[1], False))
        return c[0] if len(c) == 1 else par(' '.join([c[0]] + [self.show(x) for x in c[1:]]))

    def show_fun(self, f, top=True):
        s = ' ⇒ '.join([self.show(a) for a in f[0]] + ['to ' + self.show(f[1])])
        return s if top else f'({s})'

    def read_fun(self, text, f):
        """Reads a code in AnTT's notation, for a function whose code in the
        program is f; `_` stands for the code of the program at that place.
        """
        ts = re.findall(r'[()]|[^\s()]+', text)
        def many():
            out = [app()]
            while ts and ts[0] == '⇒': ts.pop(0); out.append(app())
            return out
        def app():
            xs = [atom()]
            while ts and ts[0] not in (')', '⇒'): xs.append(atom())
            if xs[0] == 'any': i = int(xs[1]); return self.own[i] if i < len(self.own) else ('var', i - len(self.own))
            if isinstance(xs[0], tuple): return xs[0]
            own = [x for x in self.own if self.label(x) + '_ty' == xs[0]]
            return own[0] if own else tuple(xs)
        def atom():
            t = ts.pop(0)
            if t != '(': return t if t in ('_', 'any', 'list', 'maybe', 'box', 'both', 'pure', 'later', 'to') or t.isdigit() else next((x for x in self.own if self.label(x) + '_ty' == t), (t,))
            xs = many(); ts.pop(0)
            return (xs[:-1], xs[-1][1]) if xs[-1][0] == 'to' else xs[0]
        def fill(b, a):
            """`endless` stands for the program's list at that place, made
            infinite, and `_` for the program's code
            """
            if b in ('_', ('_',)): return a
            if b in ('endless', ('endless',)):
                if a[:2] == ('own', OPEN): return a
                if a[0] != 'list': raise Refused(f'`endless` in a type by hand where the program has no list, but {self.show(a)}')
                return self.endless_at(a)
            if b[0] == 'later': return ('later', (tuple(map(fill, b[1][0], a[1][0])), fill(b[1][1], a[1][1]))) if a[0] == 'later' and len(a[1][0]) == len(b[1][0]) else ('later', (tuple(b[1][0]), fill(b[1][1], a)))
            return (b[0], *(fill(x, y) if isinstance(x, tuple) and isinstance(y, tuple) or x in ('_', 'endless') else x for x, y in zip(b[1:], a[1:]))) if b[0] == a[0] != 'own' and len(b) == len(a) else b
        *args, res = many()
        if len(args) != len(f[0]): raise Refused(f'the type by hand has {len(args)} arguments, the program {len(f[0])}')
        return [fill(b, a) for a, b in zip(f[0], args)], f[1] if res == ('_',) else fill(res[1], f[1])

    def el(self, c, vars_='Vars', top=False):
        "the AnTT type that a code stands for"
        par = lambda s: s if top else f'({s})'
        simple = {'nat': 'ℕ', 'byte': 'ℕ', 'char': 'ℕ', 'int': 'ℤ', 'whole': 'ℤ', 'bool': 'Bool'} | dict.fromkeys(WIDE, 'ℕ')
        if c[0] == 'param': return c[1]
        if c[0] in simple: return simple[c[0]]
        if c[0] == 'unit': return par('Unit {0}')
        if c[0] == 'box': return self.el(c[1], vars_, top)
        if c[0] == 'list': return par('List ' + self.el(c[1], vars_))
        if c[0] == 'maybe': return par('Option ' + self.el(c[1], vars_))
        if c[0] == 'both': return par(self.el(c[1], vars_) + ' × ' + self.el(c[2], vars_))
        if c[0] == 'pure': return par(self.el(c[1], vars_) + ' → ' + self.el(c[2], vars_, c[2][0] == 'pure'))
        if c[0] == 'later': return par(self.el_fun(c[1], vars_)) if c[1][0] else par('Outcome ' + self.el(c[1][1], vars_))
        if c[0] == 'own' and self.is_class(c[1]): return par(' × '.join(self.el(f, vars_) for f in self.constructors(c)[0][1]) or 'Unit {0}')
        if c[0] == 'own' and (n := c[1].split(':')[-1]) in self.implicit: return par(f'{n} {{{self.implicit[n]} = {self.el(c[2][0], vars_, True)}}}')
        if c[0] == 'own': return par(' '.join([self.data_name(c[1])] + [self.el(a, vars_) for a in c[2]])) if c[2] else self.data_name(c[1])
        return par(f'{vars_} {c[1]}')

    def el_fun(self, f, vars_='Vars', result='Outcome '):
        return ' → '.join([self.el(a, vars_) for a in f[0]] + [(result + self.el(f[1], vars_)) if result else self.el(f[1], vars_, True)])

    def has(self, c, it):
        "whether a code has the type `it` in it"
        if c[0] == 'later': return c == it or any(self.has(x, it) for x in (*c[1][0], c[1][1]))
        return c == it or c[0] != 'own' and any(self.has(x, it) for x in c[1:] if isinstance(x, tuple))

    def bounded(self, c):
        """whether a value of this code has a bound: it contains a byte or an
        `Int`, or a character if `chars` is set
        """
        if c[0] in ('int', 'byte', *WIDE) or c[0] == 'char' and self.chars: return True
        # `good` says nothing about the elements of an infinite list
        if c[0] in ('later', 'pure') or c[:2] == ('own', OPEN): return False
        if c[0] == 'own': return any(self.bounded(x) for y in self.group(c) for _, fs in self.constructors(y) for x in fs if not self.inside(x, c))
        return any(self.bounded(x) for x in c[1:] if isinstance(x, tuple))

    def depth(self, it):
        def inner(c):
            if c[0] == 'own': return self.depth(c)
            if c[0] == 'later': return max(map(inner, [*c[1][0], c[1][1]]))
            return max([0] + [inner(x) for x in c[1:] if isinstance(x, tuple)])
        return 1 + max([0] + [inner(x) for y in self.group(it) for _, fs in self.constructors(y) for x in fs if not self.inside(x, it)])
