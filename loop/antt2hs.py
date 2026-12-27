#!/usr/bin/env python3
"""Prints plain functions of AnTT, and the facts about them, as a legal Haskell
module: functions as functions, facts as claims (Say.hs). Not trusted.

usage: antt2hs.py DIR OUT.hs [option..] NAME...

DIR is a folder that start.sh made, or `-`. A NAME is MODULE.name, or
FILE.antt:name.

  --suffix S         is appended to each name that is defined here (default
                     2), so that the module can be used beside the prototype
  --import M         takes the types of the program from the Haskell module
                     M; may be given more than once. Without it they are
                     declared again
  --small            tries only small numbers, for functions that count down
                     from an argument; --small=F,G does so only for F and G
  --also=F:N,M       for F, a function of one number, tries these numbers
                     first, since Tries.hs reaches them seldom or never
  --int, --integer   says what `ℤ` is; without it the codes of the types in
                     the file decide
  --same             also prints `comparisons`, see below
  --witness X,Y      for `(X : A) × P X` prints P, with X an argument of
                     what is printed: whoever runs the claim gives it
  --clause           NAME is a function with a lemma NAME-is: the clause is
                     printed, with the function itself for its unknown `G`

With --same there is a comparison for each NAME that is not a fact: the
prototype and the function printed here at the same values. ghc.sh runs them
and prints three results (Agree.hs). `same_..` says whether the prototype has
the value of the function here wherever that has one. `full_..` says whether
the function here has a value wherever the prototype has one. `seen_..` says
at how many values both have one, how many different ones these are, and at
how many only the prototype has a part of a value, or has a value in time.

Some values are different in Haskell and in AnTT: a `Char` is its number in
AnTT. With --same these are converted where the prototype is called. A data
type with such a type in a field is a different type, so it is declared again
here. With --clause this is done for every data type except those in PLAIN,
and the `==` of the comparison then compares all fields, whatever instance
the program has.

The texts to try are the literals in DIR/hs: first those of NAME.texts, the
inputs of the program, then those of the program.

What a NAME calls is printed too, except for the names in PRIMS. If a form is
not known, the script stops with a message and the place.
"""
import glob, os, re, sys
from antt import Def, File, Refused, ROOTS, text_type
from place import CHECKED, RATTLE_TREE
sys.path.insert(0, CHECKED)
sys.setrecursionlimit(10000)

KEYWORDS = set('case class data default deriving do else foreign if import in infix infixl infixr instance let module newtype of then type where forall mdo rec proc'.split())
# the names that the printed text takes from the Prelude or from Say: no local
# name may hide them
USED = set('not fst snd max abs toInteger fromInteger fromIntegral error is every some naturals integers bytes lists pairs options among firstly throw min div mod quot rem signum map fmap each oneOf length maximum'.split())
# for each operator its precedence and its associativity
OPS = {'^': (8, 'r'), '+': (6, 'l'), '-': (6, 'l'), '*': (7, 'l'), '++': (5, 'r'), ':': (5, 'r'), '==': (4, 'n'), '/=': (4, 'n'), '<=': (4, 'n'), '<': (4, 'n'), '&&': (3, 'r'), '||': (2, 'r'),
       '/\\': (3, 'r'), '\\/': (2, 'r'), '==>': (1, 'r')}
# the functions of AnTT that are also functions of Haskell, by the last part of
# the name of the file that defines them
PRIMS = {('Nat', '◌+◌'): '+', ('Nat', '◌*◌'): '*', ('Nat', '◌-◌'): 'monus', ('Nat', '◌/◌'): 'over', ('Nat', '◌%◌'): 'rest', ('Nat', '◌^◌'): '^', ('Bool', 'leb'): '<=', ('Bool', 'ltb'): '<', ('Bool', 'eqb'): '==',
         ('Nat', '◌≤◌'): '<=', ('Nat', '◌<◌'): '<', ('Compare', '◌≤◌'): '<=', ('Compare', '◌<◌'): '<',
         ('Bool', '◌&&◌'): '&&', ('Bool', '◌||◌'): '||', ('Bool', 'not'): 'not', ('Bool', 'true'): 'True', ('Bool', 'false'): 'False',
         ('Defs', '[]'): '[]', ('Defs', '◌∷◌'): ':', ('Defs', '◌++◌'): '++', ('Option', 'none'): 'Nothing', ('Option', 'some'): 'Just',
         ('Integer', '◌+ℤ◌'): '+', ('Integer', '◌-ℤ◌'): '-', ('Integer', '◌*ℤ◌'): '*', ('Integer', 'leb_ℤ'): '<=', ('Integer', 'ltb_ℤ'): '<', ('Integer', 'eqb_ℤ'): '==',
         ('Integer', '◌/ℤ◌'): 'quotZ', ('Integer', '◌%ℤ◌'): 'remZ', ('Integer', 'modulo'): 'modulo', ('Int64', 'floor_quot'): 'floorQuot', ('Int64', 'floor_rem'): 'floorRem', ('Int64', 'word_of'): 'wordOf',
         ('Integer', 'magnitude'): 'magnitude', ('Integer', 'positive_part'): 'positivePart', ('Prim', 'tt'): '()', ('Cmp', 'Less'): 'LT', ('Cmp', 'Equal'): 'EQ', ('Cmp', 'Greater'): 'GT'}
WHOLE = {'+': '◌+ℤ◌', '-': '◌-ℤ◌', '*': '◌*ℤ◌'}
# the names that skeleton.py gives to the parameters of a module for the types
# that stand for type variables, with `As 0` for the first one, and for what a
# value of each is on the machine, which no function uses
FAMILIES = {'As', 'Rs', 'Vars', 'VarRs'}
TYPES = {'ℕ': 'Natural', 'Bool': 'Bool', 'Unit': '()', 'Ordering': 'Ordering'}
# where the two languages differ: each of these is printed into a module that
# uses it
HELPERS = {
    'monus': 'monus :: Natural -> Natural -> Natural\nmonus a b = if a <= b then 0 else a - b',
    'over': 'over :: Natural -> Natural -> Natural\nover a b = if b == 0 then 0 else a `div` b',
    'rest': 'rest :: Natural -> Natural -> Natural\nrest a b = if b == 0 then a else a `mod` b',
    'wrap': 'wrap :: Integer -> Int\nwrap = fromInteger',
    'quotZ': 'quotZ :: Integer -> Integer -> Integer\nquotZ a b = if b == 0 then 0 else a `quot` b',
    'remZ': 'remZ :: Integer -> Integer -> Integer\nremZ a b = if b == 0 then a else a `rem` b',
    'floorQuot': 'floorQuot :: Integer -> Integer -> Integer\nfloorQuot a b = if b == 0 then min 0 (signum a) else a `div` b',
    'floorRem': 'floorRem :: Integer -> Integer -> Integer\nfloorRem a b = if b == 0 then max 0 a else a `mod` b',
    'modulo': 'modulo :: Integer -> Natural -> Natural\nmodulo a b = fromInteger (if b == 0 then max 0 a else a `mod` toInteger b)',
    'wordOf': 'wordOf :: Integer -> Natural\nwordOf a = fromInteger (a `mod` 2 ^ (64 :: Int))',
    'first': 'first :: (a, b) -> a\nfirst (x, _) = x',
    'second': 'second :: (a, b) -> b\nsecond (_, y) = y',
    'magnitude': 'magnitude :: Integer -> Natural\nmagnitude z = fromInteger (abs z)',
    'positivePart': 'positivePart :: Integer -> Natural\npositivePart z = fromInteger (max 0 z)',
    # written by hand, since `Perm` is a data type: each element of one list is
    # removed from the other once, and nothing is left
    'perm': 'perm :: Eq a => [a] -> [a] -> Bool\nperm [] ys = null ys\nperm (x : xs) ys = case break (== x) ys of { (front, _ : back) -> perm xs (front ++ back); _ -> False }',
    # the only value that an equation allows for a name, if there is one: x of
    # `a ++ (x ++ b) == e`, and n of `pos n == e`
    'middle': 'middle :: Eq a => [a] -> [a] -> [a] -> Maybe [a]\nmiddle a b e = if n >= 0 && a ++ x ++ b == e then Just x else Nothing\n  where { n = length e - length a - length b; x = take n (drop (length a) e) }',
    'natural': 'natural :: Integer -> Maybe Natural\nnatural z = if z < 0 then Nothing else Just (fromInteger z)',
    # one place beyond the end of all lists that this indexes stands for all
    # such places
    'places': 'places :: [Int] -> [Natural]\nplaces ns = [0 .. fromIntegral (maximum ns)]',
    'toChar': 'toChar :: Natural -> Char\ntoChar n = if n < 1114112 then toEnum (fromIntegral n) else errorWithoutStackTrace "no character"',
    'fromChar': 'fromChar :: Char -> Natural\nfromChar c = fromIntegral (fromEnum c)'}
# data types of GHC that have a name in the Prelude or none: how the type is
# written; its constructors keep their names
PLAIN = {'GHC.Internal.Types:Ordering': 'Ordering', 'GHC.Internal.Data.Either:Either': 'Either'} | {f'GHC.Internal.Tuple:Tuple{n}': f'({"," * (n - 1)})' for n in range(3, 8)}

# ---- Haskell as trees: ('v', name) ('n', number) ('a', f, [arg..]) ('o', sign,
# l, r) ('l', [pattern..], e) ('if', c, a, b) ('let', p, e, body) ('case', e or
# None, alts)
# ('t', [..]) ('ls', [..]); as a pattern also ('bang', p)

def flat(e, p=0):
    """e on one line; `p` is 0 anywhere, 1 to 9 inside an operator, 10 for an
    argument
    """
    k = e[0]; par = lambda s, yes: f'({s})' if yes else s
    if k == 'v': return f'({e[1]})' if e[1] in OPS else e[1]
    if k == 'bang': return '!' + flat(e[1], 10)
    if k == 'n': return par(str(e[1]), e[1] < 0 and p > 0)
    if k == 'a': return par(' '.join([flat(e[1], 10)] + [flat(x, 10) for x in e[2]]), p >= 10)
    if k == 'o':
        q, side = OPS[e[1]]
        return par(f'{flat(e[2], q + (side != "l"))} {e[1]} {flat(e[3], q + (side != "r")) if e[3][0] not in ("l", "let") else flat(e[3])}', p > q)
    if k == 'l': return par('\\' + ' '.join(flat(x, 10) for x in e[1]) + ' -> ' + flat(e[2]), p > 0)
    if k == 'if': return par(f'if {flat(e[1])} then {flat(e[2])} else {flat(e[3])}', p > 0)
    if k == 'let': return par(f'let {flat(e[1])} = {flat(e[2])} in {flat(e[3])}', p > 0)
    if k == 'case': return par(('\\case' if e[1] is None else f'case {flat(e[1])} of') + ' { ' + '; '.join(f'{flat(q)} -> {flat(b)}' for q, b in e[2]) + ' }', p > 0)
    if k == 't': return '(' + ', '.join(flat(x) for x in e[1]) + ')'
    if k == 'ls': return '[' + ', '.join(flat(x) for x in e[1]) + ']'
    raise ValueError(k)

def broken(e):
    """whether e contains a form that is never put on one line"""
    return isinstance(e, (tuple, list)) and (len(e) > 0 and e[0] in ('case', 'let') or any(broken(x) for x in e))

def lay(e, at, p=0):
    """the lines of e, where the first one begins in column `at`"""
    s = flat(e, p)
    if not broken(e) and at + len(s) <= 80 or e[0] in ('t', 'ls') and not e[1]: return [s]
    pad = ' ' * at; k = e[0]
    def under(x, more, q=0): return [' ' * (at + more) + l if i == 0 else l for i, l in enumerate(lay(x, at + more, q))]
    if p > 0 and k in ('if', 'let', 'case', 'l') or k == 'a' and p >= 10 or k == 'o' and p > OPS[e[1]][0]:
        ls = lay(e, at + 1, 0); return ['(' + ls[0]] + ls[1:-1] + [ls[-1] + ')'] if len(ls) > 1 else ['(' + ls[0] + ')']
    if k == 'if':
        c = lay(e[1], at + 3)
        return ['if ' + c[0]] + c[1:] + [pad + '  then ' + (a := lay(e[2], at + 7))[0]] + a[1:] + [pad + '  else ' + (b := lay(e[3], at + 7))[0]] + b[1:]
    if k == 'let':
        l = flat(e[1]) + ' = '; x = lay(e[2], at + 4 + len(l)); b = lay(e[3], at + 3)
        return ['let ' + l + x[0]] + x[1:] + [pad + 'in ' + b[0]] + b[1:]
    if k == 'case':
        head = '\\case' if e[1] is None else 'case ' + flat(e[1]) + ' of'; out = [head]
        for q, b in e[2]:
            l = flat(q) + ' -> '; ls = lay(b, at + 2 + len(l))
            if len(ls) > 1 and b[0] != 'case': ls = under(b, 4); out += [pad + '  ' + l.rstrip()] + ls
            else: out += [pad + '  ' + l + ls[0]] + ls[1:]
        return out
    if k == 'l': return ['\\' + ' '.join(flat(x, 10) for x in e[1]) + ' ->'] + under(e[2], 2)
    if k == 'a': return [flat(e[1], 10)] + [l for x in e[2] for l in under(x, 2, 10)]
    if k == 'o':
        q, side = OPS[e[1]]; a = lay(e[2], at, q + (side != 'l')); b = lay(e[3], at + 3 + len(e[1]), q + (side != 'r'))
        return a + [pad + '  ' + e[1] + ' ' + b[0]] + b[1:]
    if k in ('t', 'ls'):
        o, c = ('( ', ')') if k == 't' else ('[ ', ']'); out = []
        for i, x in enumerate(e[1]): ls = lay(x, at + 2); out += [(pad if i else '') + (', ' if i else o) + ls[0]] + ls[1:]
        return out + [pad + c]
    return [s]

class Printer:
    def __init__(self, base, suffix='2', imports=(), whole=None, small=False, witness=(), also=()):
        # `witness`: a value that exists by one of these names is an argument of
        # the claim; `given`: those of the current definition
        self.witness, self.given = witness, []
        self.small = small; self.also = dict(also)
        self.base, self.suffix, self.imports, self.whole = base, suffix, imports, whole
        self.done, self.out, self.helpers, self.used, self.types = {}, [], [], set(), {}
        self.G = None      # in a clause: the function that `G` stands for
        # about the functions printed by their clauses: whether each may have no
        # value, and the current one
        self.risks = {}; self.Gd = None
        self.Gs = []       # and the parameters of its module
        self.cases = False # whether the current definition has several clauses
        # inside a loop by turns: the call that `again` stands for
        self.turn = None
        # the modules with parameters around the current definition
        self.inside = ()
        # `clauses`: whether functions are printed by their clauses
        self.beside = []; self.hints = []; self.compared = []; self.clauses = False
        self.where = None
        # functions that need `Eq` of their type variables; the current type
        # variables
        self.needs = set(); self.eqs = {'perm', 'middle'}; self.vs = {}; self.signs = []
        # the local names of a definition: what each Haskell name stands for
        self.low = {}
        # the data types of the program that are declared again here; their
        # names; the functions that convert between the two
        self.mirrors, self.taken, self.changes = {}, {'type': set(), 'con': set()}, {}
        if base != '-':
            from codes import Types
            self.T = T = Types(base); self.cons, self.datas = {}, {}
            for x in T.data:
                self.datas[T.data_name(x)] = x
                for c in [c for c in T.data[x][1:] if isinstance(c[0], str)]: self.cons[T.con_name(x, c[0])] = (c[0], x)
        else: self.cons, self.datas = {}, {}

    def fail(self, at, why): raise Refused(f'{at[0]}:{at[1]}: no form for {why}' if isinstance(at, tuple) else f'{self.where}: no form for {why}')

    # ---- names

    def meaning(self, v):
        """the meaning of a name: ('local',) ('def', Def) ('prim', key) ('G',)"""
        _, name, at = v
        if len(at) < 3: self.fail(at, name)
        if name == '_': return ('local',)
        s = File.of(at[0]).meaning(at)
        if s is None: self.fail(at, f'`{name}`, about which antt says nothing')
        defs = [d for d in s['definitions'] if 'file' in d]
        if not defs: return ('local',) if s['token']['kind'] in ('binder', 'variable') else ('prim', ('Prim', name))
        d = defs[0]; file = d['file']
        if file.startswith('prelude:'): return ('prim', (file.split('.')[-1] if '.' in file else 'Prim', name))
        end = os.path.basename(file)[:-5]
        if s['token']['kind'] in ('binder', 'variable'): return ('local',)
        there = re.match(r'[\w?◌][^\s(){}⦃⦄.;,:]*', open(file).read().split('\n')[d['line'] - 1][d['column'] - 1:])
        # `use some as Some`
        if there and there[0] != name and '◌' not in there[0]: name = there[0]
        if (end, name) in PRIMS or end in ('Outcome', 'Turns', 'Int64') or name in TYPES and f'/{self.base}/' not in file: return ('prim', (end, name))
        f = File.of(file)
        for l in (d['line'],):
            if (l, name) in f.lines: return ('def', f.lines[l, name])
        return ('local',) if file == at[0] and s['token']['kind'] != 'definition' else self.fail(at, f'`{name}`, defined in {file}:{d["line"]}')

    # whether the name here is written with its library, as in `Deep.EqMap.map`
    def in_full(self, at): return File.of(at[0]).text.split('\n')[at[1] - 1][at[2] - 1:].partition('.')[0] in ROOTS

    def local(self, name):
        s = re.sub(r"[^\w']", '_', name); s = s[:1].lower() + s[1:]
        s = re.sub(r'[^\x00-\x7f]', lambda m: 'u%x' % ord(m[0]), s)
        if s in KEYWORDS or s in USED or s in HELPERS: s += '_'
        while self.low.setdefault(s, name) != name: s += "'"  # `l` and `L`
        return s

    def top(self, d):
        s = re.sub(r"[^\w']", '_', d.name.replace('◌', '')); s = re.sub(r'[^\x00-\x7f]', lambda m: 'u%x' % ord(m[0]), s)
        if not re.match(r'\w', s) or not s.strip('_'): self.fail(d.at, f'the operator `{d.name}` as a name')
        s = s[:1].lower() + s[1:]
        same = [k for k, v in self.done.items() if v == s + self.suffix and k != d.at]
        return s + (f'_{len(same)}' if same else '') + self.suffix

    # ---- types

    def type(self, t, vs, p=0):
        k = t[0]; par = lambda s, yes: f'({s})' if yes else s
        if k == 'arrow': return par(f'{self.type(t[1], vs, 1)} -> {self.type(t[2], vs)}', p > 0)
        if k == 'pi':
            if self.sort(t[2]) and (t[4] or self.uses(t[3], t[1])): return self.type(t[3], dict(vs, **{t[1]: self.tyvar(t[1])}), p)
            return par(f'{self.type(t[2], vs, 1)} -> {self.type(t[3], vs)}', p > 0)
        if k == 'times': return '(' + ', '.join(self.type(x, vs) for x in t[1]) + ')'
        if k == 'var' and t[1] in vs and self.meaning(t)[0] == 'local': return vs[t[1]]
        head, xs = (t[1], t[2]) if k == 'app' else (t, [])
        if head[0] != 'var': self.fail(self.where, 'this type')
        n = head[1]
        if n in FAMILIES and xs and xs[0][0] == 'num' and self.meaning(head)[0] == 'local': return f'{n.lower()}{xs[0][1]}'
        if n == 'Type': return 'Say'
        if n == 'ℤ': return self.integer(head[2])
        if n in TYPES and not xs: return TYPES[n]
        if n == 'List': return f'[{self.type(xs[0], vs)}]'
        if n == 'Option': return par('Maybe ' + self.type(xs[0], vs, 10), p >= 10)
        if n == 'Outcome': return self.type(xs[0], vs, p)
        if n == 'Turn': return self.type(xs[1], vs, p)
        m = self.meaning(head)
        # this is a name for a type
        if m[0] == 'def' and m[1].data is None and m[1].clauses and isinstance(m[1].clauses, list) and len(m[1].clauses) == 1:
            d = m[1]; ps, e, _, _ = d.clauses[0]
            return self.type(self.put(e, {q[1]: x for q, x in zip(ps, xs)}), vs, p)
        if m[0] == 'def' and n in self.datas:
            return self.applied_type(self.own_type(self.datas[n]), [lambda p, x=x: self.type(x, vs, p) for x in xs], p)
        if m[0] == 'def' and m[1].data: self.declare(m[1]); return par(' '.join([self.data(m[1])] + [self.type(x, vs, 10) for x in xs]), xs and p >= 10)
        self.fail(head[2], f'the type `{n}`')

    def applied_type(self, h, xs, p):
        """a data type applied to its arguments, each of which is a function
        from the precedence to the text; a tuple is written with commas
        """
        if xs and re.fullmatch(r'\(,+\)', h): return '(' + ', '.join(x(0) for x in xs) + ')'
        s = ' '.join([h] + [x(10) for x in xs]); return f'({s})' if xs and p >= 10 else s

    def put(self, e, xs):
        """a term with variables replaced by terms"""
        if e[0] == 'var': return xs.get(e[1], e)
        return tuple(self.put(x, xs) if isinstance(x, tuple) and x and isinstance(x[0], str) else [self.put(y, xs) for y in x] if isinstance(x, list) else x for x in e)

    def tyvar(self, n): return self.local(n[:1].lower() + n[1:])

    def sort(self, t):
        """whether t is a type of types"""
        while t[0] in ('arrow', 'pi'): t = t[2] if t[0] == 'arrow' else t[3]
        return t[0] == 'app' and t[1][:2] == ('var', 'Type')

    def integer(self, at):
        if self.whole: return self.whole
        text = File.of(at[0]).text
        some = {w for w in ('int', 'whole') if re.search(rf'(?m)^ *\w+_type =\s+(?:.*\n(?!\n))*?.*\b{w}\b', text)}
        if not some: body = re.sub(r'(?m)^from [^\n]*(\n    [^\n]*)*|--.*', '', text); some = {w for w in ('int', 'whole') if re.search(rf'\b{w}\b', body)}
        if some == {'int'}: return 'Int'
        # and an `Int` is an `Integer` within its bounds, converted where the
        # prototype is called (`coded`)
        if 'whole' in some: return 'Integer'
        # no `Int` is exchanged with the prototype here, and inside `ℤ` has no
        # bounds
        return 'Integer'

    # ---- the data types of the program: X is one of them, by its name in
    # codes.py, MODULE:NAME

    def theirs(self, x, name):
        "a type, a constructor or a function of the program or of GHC, by its name in its module"
        if x in PLAIN: return name
        module = x.split(':')[0]
        if module not in self.beside: self.beside.append(module)
        return f'{module}.{name}' if re.match(r'\w', name) else f'({module}.{name})'

    def own_type(self, x): return PLAIN[x] if x in PLAIN else self.mirror(x)[0] if self.mirrored(x) else self.theirs(x, x.split(':', 1)[1])
    def own_con(self, x, c): return self.mirror(x)[1][c] if self.mirrored(x) else self.theirs(x, c)

    def fields_of(self, x):
        """the constructors of a data type, each with the codes of its fields; a
        type variable of the data type is ('param', NAME)
        """
        return self.asked(lambda: self.T.constructors(('own', x, tuple(('param', p) for p in self.T.data[x][0]))))

    def asked(self, f):
        """the result of codes.py; where codes.py refuses something, so does the
        printer
        """
        import codes
        try: return f()
        except codes.Refused as e: self.fail(self.where, f'a type: {e}')

    def within(self, c, fields=True, seen=None):
        """all codes inside a code, and those in the fields of its data types"""
        yield c
        seen = set() if seen is None else seen; inner = [*c[1][0], c[1][1]] if c[0] == 'later' else [*c[2]] if c[0] == 'own' else [x for x in c[1:] if isinstance(x, tuple)]
        if fields and c[0] == 'own' and c[1] not in seen and not self.T.is_class(c[1]): seen.add(c[1]); inner += [f for _, fs in self.fields_of(c[1]) for f in fs]
        for x in inner: yield from self.within(x, fields, seen)

    # whether a code contains a type variable of a data type
    def over(self, c): return any(x[0] == 'param' for x in self.within(c, False))

    def param(self, p): return re.sub(r'\W', '_', p.split('.')[0])

    def mirrored(self, x):
        """whether a data type is declared again here"""
        return x not in PLAIN and (self.clauses or any(self.other(c) for c in self.within(('own', x, ()))))

    def other(self, c):
        """whether a value of this code is different in Haskell and in the type
        of AnTT, without considering what is inside the value
        """
        return c[0] in ('char', 'byte', 'word16', 'word32', 'word64') or c[0] == 'int' and self.whole_type() == 'Integer'

    def changed(self, c): return any(self.other(x) or x[0] == 'own' and self.mirrored(x[1]) for x in self.within(c))

    def name_for(self, kind, name):
        from codes import word
        w = re.sub(r'[^\x00-\x7f]', lambda m: 'u%x' % ord(m[0]), word(name)); w = w[:1].upper() + w[1:] + self.suffix
        while w in self.taken[kind]: w += "'"
        self.taken[kind].add(w); return w

    def mirror(self, x):
        """the name of a data type that is declared again, and those of its
        constructors. A type with an `Int` in it is declared once for `ℤ`
        printed as `Int` and once for `Integer`
        """
        cons = self.fields_of(x); inside = [*self.within(('own', x, ()))]; key = x, self.whole_type() if any(c[0] == 'int' for c in inside) else None
        if key not in self.mirrors:
            self.mirrors[key] = m = self.name_for('type', x.split(':', 1)[1]), {c: self.name_for('con', c) for c, _ in cons}
            text = ' | '.join(' '.join([m[1][c]] + [self.written(f, 10) for f in fs]) for c, fs in cons); vs = [self.param(p) for p in self.T.data[x][0]]
            # a type with a function in it has no such instances
            shown = '' if any(c[0] == 'pure' or c[0] == 'later' and c[1][0] for c in inside) else ' deriving (Data, Eq, Show)'
            self.out.append(f'data {" ".join([m[0]] + vs)} = {text}{shown}')
        return self.mirrors[key]

    def written(self, c, p=0):
        """the Haskell type that is used here for a code"""
        par = lambda s, yes: f'({s})' if yes else s; k = c[0]
        if k == 'box': return self.written(c[1], p)
        if k in ('nat', 'char', 'byte', 'word16', 'word32', 'word64'): return 'Natural'
        if k in ('int', 'whole', 'bool', 'unit'): return {'int': self.whole_type(), 'whole': 'Integer', 'bool': 'Bool', 'unit': '()'}[k]
        if k == 'list': return f'[{self.written(c[1])}]'
        if k == 'maybe': return par('Maybe ' + self.written(c[1], 10), p >= 10)
        if k == 'both': return f'({self.written(c[1])}, {self.written(c[2])})'
        if k in ('pure', 'later'): xs = [c[1], c[2]] if k == 'pure' else [*c[1][0], c[1][1]]; return par(' -> '.join([self.written(x, 1) for x in xs[:-1]] + [self.written(xs[-1])]), p > 0) if len(xs) > 1 else self.written(xs[0], p)
        if k == 'own' and not self.T.is_class(c[1]): return self.applied_type(self.own_type(c[1]), [lambda p, x=x: self.written(x, p) for x in c[2]], p)
        if k == 'param': return self.param(c[1])
        # one type is enough to show what a function on values of any type does
        if k == 'var': return 'Natural'
        self.fail(self.where, 'the dictionary of a class')

    def between(self, x, way):
        """the function that converts between a data type of the program and
        the one here, `there` or `back`; it takes a function for each type
        variable
        """
        key = x, way, self.own_type(x)  # a type with an `Int` may have two
        if key not in self.changes:
            ps = self.T.data[x][0]; name = f"{way}_{self.own_type(x) if self.mirrored(x) else self.name_for('type', x.split(':')[1])}"; self.changes[key] = name
            sides = lambda c: (self.own_con(x, c), self.theirs(x, c))[::1 if way == 'there' else -1]; ls = []
            for c, fs in self.fields_of(x):
                vs = [('v', f'x{i + 1}') for i in range(len(fs))]; one, two = sides(c); new = [('a', f, [v]) if (f := self.coded(k, way)) else v for k, v in zip(fs, vs)]
                body = ('a', ('v', two), new) if new else ('v', two); left = ' '.join([name] + [f'to_{self.param(p)}' for p in ps] + [flat(('a', ('v', one), vs) if vs else ('v', one), 10)])
                ls += [f'{left} =', '  ' + (b := lay(body, 2))[0]] + b[1:] if len(left) + 3 + len(flat(body)) > 80 else [f'{left} = {flat(body)}']
            if not ls: self.fail(self.where, f'the type `{x}` without a constructor')
            self.out.append('\n'.join(ls))
        return ('v', self.changes[key])

    def data(self, d): return self.local(d.name)[:1].upper() + self.local(d.name)[1:] + self.suffix
    def con(self, d): return self.local(d.name)[:1].upper() + self.local(d.name)[1:] + self.suffix

    def record(self, name):
        """a record with this name that is defined in a file read so far and has
        no parameters except types
        """
        ds = {f.defs[name].at: f.defs[name] for f in File.files.values() if name in f.defs and getattr(f.defs[name], 'kind', '') == 'record'}
        return [*ds.values()][0] if len(ds) == 1 and isinstance([*ds.values()][0].data, list) else None

    def field(self, d, n): return self.local(d.name) + '_' + self.local(n) + self.suffix

    def declare(self, d):
        if d.at in self.done: return
        self.done[d.at] = self.data(d)
        if isinstance(d.data, str): raise Refused(d.data)
        vs = {x: self.tyvar(x) for x in d.vars}; cons = []
        if getattr(d, 'kind', '') == 'record':
            fields = ', '.join(f'{self.field(d, n)} :: {self.type(ty, vs)}' for n, ty in d.data)
            self.out.append(f'data {" ".join([self.data(d)] + list(vs.values()))} = {self.data(d)} {{ {fields} }} deriving (Eq, Show)'); return
        for name, ty in d.data:
            fields = []
            while ty[0] in ('arrow', 'pi'): fields.append(self.type(ty[1] if ty[0] == 'arrow' else ty[2], vs, 10)); ty = ty[2] if ty[0] == 'arrow' else ty[3]
            cons.append(' '.join([self.con(Def(name, None, d.at, [], ()))] + fields))
        self.out.append(f'data {" ".join([self.data(d)] + list(vs.values()))} = {" | ".join(cons)} deriving Eq')

    def arity(self, e, used):
        """how many parts a term of a product type has, when these parts are
        used. The fields of a constructor are pairs inside pairs, of a type
        that is not unfolded; if the number were wrong, GHC would refuse the
        text
        """
        t = self.typed(e)
        if (t is None or t[0] != 'times') and set(used) <= {'0', '1'}: return 2
        if t is None or t[0] != 'times': self.fail(self.where, 'a projection from a term whose type is not known to be a product')
        return len(t[1])

    def typed(self, e):
        if e[0] == 'var':
            s = File.of(e[2][0]).meaning(e[2]); h = s and s['hover']
            return h and self.known(text_type(h.get('instantiated') or h.get('declared')), e[2])
        if e[0] == 'app':
            t = self.typed(e[1])
            for _ in e[2]:
                while t and t[0] == 'pi' and t[4]: t = t[3]
                if not t or t[0] not in ('arrow', 'pi'): return None
                t = t[2] if t[0] == 'arrow' else t[3]
            return self.known(t, None)
        if e[0] == 'proj':
            t = self.typed(e[1])
            if t and t[0] == 'times' and e[2].isdigit(): return self.known(t[1][int(e[2])], None)
        return None

    def known(self, t, at):
        """the type t of a term, as it is"""
        return t

    # ---- terms

    def whole_type(self): return self.integer(self.where)

    def expr(self, e):
        k = e[0]
        if k == 'num': return ('n', e[1])
        if k == 'hs': return e[1]
        if k == 'var': return self.call(e, [])
        if k == 'app':
            if e[1][0] == 'app': return self.expr(('app', e[1][1], e[1][2] + e[2]))
            if e[1][0] == 'var': return self.call(e[1], e[2])
            return ('a', self.expr(e[1]), [self.expr(x) for x in e[2]])
        if k == 'lam':
            b = self.expr(e[2]); ps = [self.pattern(x) for x in e[1]]
            if len(ps) == 1 and b[0] == 'case' and b[1] == ps[0] and ps[0][0] == 'v' and ps[0][1] not in [x[1] for x in self.vars(b[2])]: return ('case', None, b[2])
            return ('l', ps, b)
        if k == 'let':
            v = e[1]; uses = self.uses(e[3], v[1]) if v[0] == 'var' and v[1] != '_' else []
            # it is only taken apart, so it becomes a pattern
            if uses and None not in uses:
                n = self.arity(e[2] if uses[0][0] is None else uses[0][0], [u[1] for u in uses]); parts = {}
                for i in range(n):
                    if any(u[1] == str(i) for u in uses): parts[i] = self.local(f'{v[1]}{i}')
                body = self.put_parts(e[3], v[1], parts)
                return ('let', ('t', [('v', parts.get(i, '_')) for i in range(n)]), self.expr(e[2]), self.expr(body))
            return ('let', self.pattern(e[1]), self.expr(e[2]), self.expr(e[3]))
        if k == 'elim': return ('case', None if e[1] is None else self.expr(e[1]), [(self.pattern(p), self.expr(b)) for p, b in e[2]])
        if k == 'tuple': return ('t', [self.expr(x) for x in e[1]])
        if k == 'list': return ('ls', [self.expr(x) for x in e[1]])
        if k == 'proj':
            if not e[2].isdigit():
                t = self.typed(e[1]); h = t and (t[1] if t[0] == 'app' else t); d = h and h[0] == 'var' and self.record(h[1])
                if not d or e[2] not in [n for n, _ in d.data]: self.fail(self.where, f'the field `{e[2]}`')
                self.declare(d); return ('a', ('v', self.field(d, e[2])), [self.expr(e[1])])
            n, i = self.arity(e[1], [e[2]]), int(e[2]); x = self.expr(e[1])
            if n == 2: return self.applied(('first', 'second')[i], [x])
            return ('case', x, [(('t', [('v', 'part' if j == i else '_') for j in range(n)]), ('v', 'part'))])
        if k in ('pi', 'arrow', 'times', 'sigma'): return self.claim(e)
        self.fail(self.where, k)

    def heads(self, t):
        return {t[1]} if t[0] == 'var' else set().union(*[self.heads(x) for x in ([t[1], *t[2]] if t[0] == 'app' else t[1] if t[0] == 'times' else [])])

    def uses(self, e, v):
        """the uses of a variable: the projection, or None for a use that is not
        a projection
        """
        if e[0] == 'var': return [None] if e[1] == v else []
        if e[0] == 'proj' and e[1][0] == 'var' and e[1][1] == v: return [(e[1], e[2])]
        return [u for x in e for y in ([x] if isinstance(x, tuple) else x if isinstance(x, list) else []) if y and isinstance(y, tuple)
                for u in (self.uses(y, v) if isinstance(y[0], str) else [w for z in y if isinstance(z, tuple) for w in self.uses(z, v)])]

    def put_parts(self, e, v, parts):
        if e[0] == 'proj' and e[1][0] == 'var' and e[1][1] == v: return ('hs', ('v', parts[int(e[2])]))
        if e[0] == 'var': return e
        go = lambda x: self.put_parts(x, v, parts) if isinstance(x, tuple) and x and isinstance(x[0], str) else tuple(go(y) for y in x) if isinstance(x, tuple) else [go(y) for y in x] if isinstance(x, list) else x
        return tuple(go(x) for x in e)

    def vars(self, h):
        if isinstance(h, tuple) and h and h[0] == 'v': return [h]
        return [v for x in h for v in self.vars(x)] if isinstance(h, (tuple, list)) else []

    def pattern(self, p):
        if p[0] == 'hs': return p[1]
        if p[0] == 'hsvar': return ('v', self.local(p[1]))
        if p[0] == 'var':
            m = self.meaning(p)
            if m[0] == 'local': return ('v', '_' if p[1] == '_' else self.local(p[1]))
            return self.constructor(p, m, [])
        if p[0] == 'tuple':
            if p[1][-1][:2] == ('var', 'tt') and len(p[1]) == 2: return self.pattern(p[1][0])
            return ('t', [self.pattern(x) for x in p[1]])
        if p[0] == 'list': return ('ls', [self.pattern(x) for x in p[1]])
        if p[0] == 'app' and p[1][0] == 'var': return self.constructor(p[1], self.meaning(p[1]), p[2])
        self.fail(self.where, f'the pattern {p[0]}')

    def constructor(self, v, m, xs):
        name = v[1]
        if m[0] == 'prim':
            if m[1] == ('Nat', 'zero'): return ('n', 0)
            if m[1] == ('Nat', 'suc'): self.fail(v[2], '`suc` inside a pattern')
            if m[1] == ('Prim', 'tt'): return ('t', [])
            if m[1] in PRIMS: return self.applied(PRIMS[m[1]], [self.pattern(x) for x in xs])
        if m[0] == 'def' and name in self.cons and not m[1].at[0].startswith(f'{RATTLE_TREE}/'):
            c, x = self.cons[name]; return self.applied(self.own_con(x, c), [self.pattern(x) for x in xs])
        if m[0] == 'def' and getattr(m[1], 'of', None): self.declare(m[1].of); return self.applied(self.con(m[1]), [self.pattern(x) for x in xs])
        self.fail(v[2], f'`{name}` in a pattern')

    def applied(self, s, xs):
        if s in OPS and len(xs) == 2: return ('o', s, *xs)
        if s in OPS and len(xs) > 2: return ('a', ('o', s, *xs[:2]), xs[2:])
        if s in HELPERS and s not in self.helpers: self.helpers.append(s)
        return ('a', ('v', s), xs) if xs else ('v', s)

    def call(self, v, xs):
        "a name applied to terms"
        _, name, at = v; m = self.meaning(v)
        if m[0] == 'local':
            if name == 'G' and self.G: return self.applied(self.G, self.Gs + [self.expr(x) for x in xs])
            h = ('v', self.local(name)); return ('a', h, [self.expr(x) for x in xs]) if xs else h
        if m[0] == 'prim':
            end, n = m[1]
            if n in ('Unit', '⊥', '¬◌', '◌⊎◌', '◌↔◌', '◌≡◌', '◌≢◌', '◌∨₁◌'): return self.claim(('app', v, xs))
            if end == 'Outcome' and n == 'gives': return self.expr(xs[0])
            # nothing is known there
            if end == 'Outcome' and n == 'unfinished': return self.raised('unknown')
            if end == 'Outcome' and n == 'throws': return self.raised('throws')
            if end == 'Outcome' and n == 'on':
                a, f = xs
                if f[0] != 'lam': return ('a', self.expr(f), [self.expr(a)])
                b = self.expr(f[2] if len(f[1]) == 1 else ('lam', f[1][1:], f[2])); x = self.pattern(f[1][0]); a = self.expr(a)
                if not self.risky(xs[0]): return b if x == ('v', '_') else ('let', x, a, b)
                # `on throws f` throws whatever f is
                return ('let', ('bang', x), a, b)
            if end == 'Turns' and self.turn is not None:
                if n == 'done': return self.expr(xs[0])
                args = [self.expr(x) for x in self.untuple(xs[0])] if xs else []
                if n == 'again': return self.applied(self.turn[0], self.turn[1] + args)
                if n == 'then_' and xs[1][0] == 'lam': return ('let', self.pattern(xs[1][1][0]), self.applied(self.turn[0], self.turn[1] + args), self.expr(xs[1][2]))
            if end == 'Turns' and n == 'loop': self.fail(at, '`loop` other than as the one clause of a function')
            if end == 'Int64' and n == 'wrap_int':
                if self.whole_type() == 'Int': return self.wrapped(xs[0])
                return ('a', ('v', 'toInteger'), [self.applied('wrap', [self.expr(xs[0])])])
            if (end, n) in PRIMS and PRIMS[end, n] in ('quotZ', 'remZ', 'modulo', 'floorQuot', 'floorRem', 'wordOf') and self.whole_type() == 'Int': self.fail(at, f'`{n}` at `Int`')
            if (end, n) == ('Nat', 'zero'): return ('n', 0)
            if (end, n) == ('Nat', 'suc'): return ('o', '+', self.expr(xs[0]), ('n', 1)) if xs else ('l', [('v', 'n')], ('o', '+', ('v', 'n'), ('n', 1)))
            if (end, n) in PRIMS:
                s = PRIMS[end, n]
                if name in WHOLE.values() and self.whole_type() == 'Int': self.fail(at, f'`{name}` at `Int` outside `wrap_int`: the sum may leave `Int`, and then the two languages differ')
                if end == 'Integer' and n in ('magnitude', 'positive_part') and self.whole_type() == 'Int': xs = [('hs', ('a', ('v', 'toInteger'), [self.expr(xs[0])]))]
                if n in ('◌≤◌', '◌<◌'): return ('a', ('v', 'is'), [self.applied(s, [self.expr(x) for x in xs])])
                return self.applied(s, [self.expr(x) for x in xs])
        if m[0] == 'def':
            d = m[1]; end = os.path.basename(d.at[0])[:-5]
            # in a clause a loop is printed by its own clause
            if self.clauses and name[-2:] == '_F' and name[:-2] + '-is' in (here := File.of(d.at[0]).defs): name = name[:-2]; d = here[name]
            if name == 'cond' and end == 'Bool':
                if len(xs) < 3: self.fail(at, '`cond` with less than three arguments')
                c = ('if', *[self.expr(x) for x in xs[:3]]); return ('a', c, [self.expr(x) for x in xs[3:]]) if xs[3:] else c
            if name in ('pos', 'negsuc') and end == 'Integer':
                x = xs[0]
                if x[0] == 'num': return ('n', x[1] if name == 'pos' else -1 - x[1])
                if name == 'pos' and self.whole_type() == 'Integer': return ('a', ('v', 'toInteger'), [self.expr(x)])
                if name == 'negsuc' and self.whole_type() == 'Integer': return ('o', '-', ('n', -1), ('a', ('v', 'toInteger'), [self.expr(x)]))
                self.fail(at, f'`{name}` of a number that is not written out')
            if name in ('Unit', '⊥', '¬◌', '◌⊎◌', '◌↔◌', '◌≡◌', '◌≢◌', '◌∨₁◌'): return self.claim(('app', v, xs))
            if name in self.cons and end == 'Own':
                c, x = self.cons[name]; return self.applied(self.own_con(x, c), [self.expr(x) for x in xs])
            if getattr(d, 'of', None): self.declare(d.of); return self.applied(self.con(d), [self.expr(x) for x in xs])
            local = [s for s in d.scope if s[0] == 'local']
            if local: return self.applied(self.local(name), [self.expr(x) for x in xs])
            if name == 'Perm' and end == 'Permutation': return ('a', ('v', 'is'), [self.applied('perm', [self.expr(x) for x in xs])])
            self.function(d)
            if self.done[d.at] in self.needs: self.fail(at, f'a call of `{name}`, which needs a witness')
            # the current definition is in the same module, so its parameters
            # are passed on
            if d.scope and all(s in self.inside for s in d.scope):
                return self.applied(self.done[d.at], [('v', self.local(q[0])) for q in d.params if not q[2] and not self.family(q)] + [self.expr(x) for x in xs])
            # in addition to its arguments, the parameters of its file and its
            # module are written here; the types and their families among these
            # do not exist in Haskell
            if self.in_full(at):
                ps = [q for q in File.of(d.at[0]).header + d.params if not q[2]]; xs = [x for q, x in zip(ps, xs) if not self.kind(q) and not self.family(q)] + xs[len(ps):]
            return self.applied(self.done[d.at], [self.expr(x) for x in xs])
        self.fail(at, f'`{name}`' + (f' of {m[1][0]}' if m[0] == 'prim' else ''))

    # `errorWithoutStackTrace` is a function that the kit supports
    def raised(self, why): return ('a', ('v', 'errorWithoutStackTrace'), [('v', f'"{why}"')])

    def risky(self, e):
        """whether an outcome in a clause may have no value: because it or a
        clause that it calls contains `throws` or `unfinished`, or because it
        is an unknown outcome
        """
        if not isinstance(e, (tuple, list)) or not e: return False
        if e[0] == 'app' and e[1][:2] == ('var', 'on') and e[2][0][0] == 'var' and self.meaning(e[2][0])[0] == 'local': return True
        if e[0] != 'var': return any(self.risky(x) for x in e)
        if e[1] in ('throws', 'unfinished'): return True
        if len(e) < 3 or len(e[2]) < 3: return False
        m = self.meaning(e)
        if m[0] == 'local': return e[1] == 'G' and self.risks.get(self.Gd, False)
        if m[0] != 'def': return False
        d = m[1]; defs = File.of(d.at[0]).defs; d = defs.get(d.name[:-2], d) if d.name[-2:] == '_F' else d
        if d.name + '-is' not in defs: return False
        # a recursive call adds nothing
        if d.at not in self.risks: self.risks[d.at] = False; self.risks[d.at] = self.risky(self.clause_of(d)[0][1])
        return self.risks[d.at]

    def untuple(self, e):
        out = []
        while e[0] == 'tuple' and len(e[1]) == 2: out.append(e[1][0]); e = e[1][1]
        if e[:2] not in (('var', 'tt'), ('var', '_'), ('tuple', [])): self.fail(self.where, 'arguments of a turn that are not a written tuple')
        return out

    def wrapped(self, e):
        """a term under `wrap_int` at `Int`: Haskell wraps each sum, difference
        and product of `Int`s, which gives the same as wrapping once
        """
        if e[0] == 'app' and e[1][:2] == ('var', 'pos') and e[2][0][0] != 'num': return ('a', ('v', 'fromIntegral'), [self.expr(e[2][0])])
        if e[0] == 'app' and e[1][0] == 'var' and e[1][1] in WHOLE.values(): return ('o', next(s for s, n in WHOLE.items() if n == e[1][1]), *[self.wrapped(x) for x in e[2]])
        return self.expr(e)

    # ---- statements

    def claim(self, t):
        k = t[0]; op = lambda s, a, b: ('o', s, a, b)
        if k == 'arrow': return op('==>', self.claim(t[1]), self.claim(t[2]))
        if k == 'times':
            out = self.claim(t[1][-1])
            for x in reversed(t[1][:-1]): out = op('/\\', self.claim(x), out)
            return out
        if k in ('pi', 'sigma'):
            if self.sort(t[2]): self.fail(self.where, 'a claim about all types')
            if parts := self.divided(t): return op('\\/' if k == 'sigma' else '/\\', *[self.claim(x) for x in parts])
            if k == 'sigma' and t[1] in self.witness:
                # there are other clauses, whose patterns may use this name
                x = self.local(t[1]) + "'" * self.cases; self.given.append((x, self.type(t[2], self.vs)))
                return self.claim(self.put(t[3], {t[1]: ('hs', ('v', x))}) if self.cases else t[3])
            if one := self.one_point(t):
                e, some, rest = one; x = ('v', self.local(t[1])); body = self.claim(rest)
                if not some: return ('let', x, self.expr(e), body)
                return ('case', self.expr(e), [(('a', ('v', 'Just'), [x]), body), (('v', 'Nothing'), ('a', ('v', 'is'), [('v', 'True' if k == 'pi' else 'False')]))])
            x = self.local(t[1]); body = self.claim(t[3])
            if t[2][:2] == ('var', 'ℕ') and (ls := self.indexed(body, x)): return ('a', ('v', 'each' if k == 'pi' else 'oneOf'), [self.applied('places', [('ls', [('a', ('v', 'length'), [l]) for l in ls])]), ('l', [('v', x)], body)])
            return ('a', ('v', 'every' if k == 'pi' else 'some'), [self.tries(t[2]), ('l', [('v', x)], body)])
        head, xs = (t[1], t[2]) if k == 'app' else (t, [])
        if head[0] == 'var':
            n = head[1]; test = lambda x: ('a', ('v', 'is'), [x])
            if n in ('◌≡◌', '◌≢◌'):
                a, b = xs; end = b[:2]
                if n == '◌≡◌' and end == ('var', 'true'): return test(self.expr(a))
                if n == '◌≡◌' and end == ('var', 'false'): return test(('a', ('v', 'not'), [self.expr(a)]))
                return test(op('==' if n == '◌≡◌' else '/=', self.expr(a), self.expr(b)))
            if n == 'Unit': return test(('v', 'True'))
            if n == '⊥': return test(('v', 'False'))
            if n == '¬◌': return op('==>', self.claim(xs[0]), test(('v', 'False')))
            if n in ('◌⊎◌', '◌∨₁◌'): return op('\\/', self.claim(xs[0]), self.claim(xs[1]))
            if n == '◌↔◌': a, b = self.claim(xs[0]), self.claim(xs[1]); return op('/\\', op('==>', a, b), op('==>', b, a))
            return self.call(head, xs)
        self.fail(self.where, 'this statement')

    def opened(self, t):
        """a statement, unfolded as long as it is a definition with one clause
        and no cases
        """
        while t[0] == 'app' and t[1][0] == 'var':
            m = self.meaning(t[1])
            if m[0] != 'def' or not isinstance(m[1].clauses, list) or len(m[1].clauses) != 1 or m[1].data is not None: return t
            ps, e, local, _ = m[1].clauses[0]
            if local or len(ps) != len(t[2]) or any(p[0] != 'var' for p in ps) or [q for q in m[1].params if not self.sort(q[1])]: return t
            t = self.put(e, {p[1]: x for p, x in zip(ps, t[2])})
        return t

    def one_point(self, t):
        """for a statement `for all x` or `there is x`, with a premise or a part
        `E ≡ some x` or `E ≡ x`: returns E, whether it has `some`, and
        the rest of the statement. No values have to be tried for such an x
        """
        k, x, later = t[0], t[1], set()
        def go(b):
            if b[0] == k and k == 'pi':
                later.add(b[1]); r = go(b[3]); return r and (*r[:2], (*b[:3], r[2], *b[4:]))
            if k == 'pi' and b[0] == 'arrow': parts, back = [b[1]], lambda y: b[2]
            elif k == 'sigma' and self.opened(b)[0] == 'app': parts, back = [b], lambda y: ('var', 'Unit', None)
            elif k == 'sigma' and b[0] == 'times': parts, back = b[1], lambda y: ('times', [p for p in b[1] if p is not y]) if len(b[1]) > 2 else next(p for p in b[1] if p is not y)
            else: return None
            for p in parts:
                q = self.opened(p)
                if q[0] == 'app' and q[1][:2] == ('var', '◌≡◌'):
                    for r, e in (q[2][::-1], q[2]):
                        if (one := self.solved(r, x)) and not any(self.uses(y, z) for y in [e, r] for z in later) and not self.uses(e, x):
                            f, some = one; return ('hs', f(self.expr(e))) if f else e, some, back(p)
            if k == 'pi': r = go(b[2]); return r and (*r[:2], ('arrow', b[1], r[2]))
        return go(t[3])

    def solved(self, r, x):
        """for `r ≡ e`, where `x` occurs once in r: how the value of x is
        computed from e, or None if it is e, and whether there may be no
        value
        """
        if self.uses(r, x) != [None]: return None
        if r[0] == 'var': return None, False
        if r[0] != 'app' or r[1][0] != 'var': return None
        n, xs = r[1][1], r[2]
        if n == 'some' and xs[0][:2] == ('var', x): return None, True
        if n == 'pos' and xs[0][:2] == ('var', x): return lambda e: self.applied('natural', [e]), True
        if n == '◌+ℤ◌' and self.uses(xs[1], x) and (one := self.solved(xs[1], x)): return lambda e: (one[0] or (lambda e: e))(('o', '-', e, self.expr(xs[0]))), one[1]
        m = self.meaning(r[1])
        if m[0] == 'def' and getattr(m[1], 'of', None) and len(xs) == 1 and xs[0][:2] == ('var', x):
            self.declare(m[1].of); it = ('v', 'it')
            return lambda e: ('case', e, [(('a', ('v', self.con(m[1])), [it]), ('a', ('v', 'Just'), [it])), (('v', '_'), ('v', 'Nothing'))]), True
        def parts(t): return parts(t[2][0]) + parts(t[2][1]) if t[0] == 'app' and t[1][:2] == ('var', '◌++◌') else [('list', [t[2][0]])] + parts(t[2][1]) if t[0] == 'app' and t[1][:2] == ('var', '◌∷◌') else [t]
        ps = parts(r); at = [i for i, p in enumerate(ps) if p[:2] == ('var', x)]
        if len(ps) < 2 or len(at) != 1: return None
        def joined(ps):
            out = ('ls', []) if not ps else self.expr(ps[-1])
            for p in reversed(ps[:-1]): out = ('o', '++', self.expr(p), out)
            return out
        return lambda e: self.applied('middle', [joined(ps[:at[0]]), joined(ps[at[0] + 1:]), e]), True

    def divided(self, t):
        """splits a statement in two. `there is x with A or B` becomes `there
        is x with A` or `there is x with B`. `for all x, A exactly where B`
        becomes `for all x, B if A` and `for all x, A if B`. This is done
        only where one of the parts has one point
        """
        b = t[3]; sign = {'sigma': '◌⊎◌', 'pi': '◌↔◌'}[t[0]]
        if b[0] != 'app' or b[1][:2] != ('var', sign): return None
        a, c = b[2]; parts = [(*t[:3], y, *t[4:]) for y in ([a, c] if t[0] == 'sigma' else [('arrow', a, c), ('arrow', c, a)])]
        return parts if any(self.one_point(y) for y in parts) else None

    def indexed(self, body, x):
        """the lists that `x` indexes, if it has no other use in the printed
        body and the lists do not depend on what is bound there
        """
        ls, bound = [], []
        def go(h):
            if h == ('v', x): return False
            if h[0] == 'a' and h[1][0] == 'v' and h[1][1].startswith('get_elem_') and len(h[2]) == 2 and h[2][1] in (('v', x), ('o', '+', ('v', x), ('n', 1))): ls.append(h[2][0]); return x not in [v[1] for v in self.vars(h[2][0])]
            if h[0] == 'l': bound.extend(v[1] for v in self.vars(h[1]))
            if h[0] == 'let': bound.extend(v[1] for v in self.vars(h[1]))
            if h[0] == 'case': bound.extend(v[1] for q, _ in h[2] for v in self.vars(q))
            return all(go(y) for z in h[1:] for y in (z if isinstance(z, list) else [z]) if isinstance(y, tuple) and y and isinstance(y[0], str)) and all(go(b) for z in h[1:] if h[0] == 'case' and isinstance(z, list) for _, b in z)
        return ls if go(body) and ls and not any(v[1] in bound for l in ls for v in self.vars(l)) else None

    def tries(self, t):
        "a hint: values of a type to try, from Tries.hs"
        s = self.type(t, {}); v = lambda x: ('v', x)
        def go(t):
            if t[0] == 'times' and len(t[1]) == 2: return ('a', v('pairs'), [go(x) for x in t[1]])
            if t[0] == 'arrow': return ('a', v('functions'), [go(t[2])])
            h, xs = (t[1], t[2]) if t[0] == 'app' else (t, [])
            if h[0] == 'var':
                if h[1] in ('ℕ', 'Bool', 'ℤ'): return v({'ℕ': 'naturals', 'Bool': 'truths', 'ℤ': 'ints' if h[1] == 'ℤ' and self.integer(h[2]) == 'Int' else 'integers'}[h[1]])
                if h[1] == 'List': return ('a', v('lists'), [go(xs[0])])
                if h[1] == 'Option': return ('a', v('options'), [go(xs[0])])
                m = self.meaning(h)
                if h[1] in self.datas:
                    d = m[1]
                    con = lambda c: v(self.own_con(self.cons[c][1], self.cons[c][0])); ways = []; deep = []
                    if all(ty[0] == 'var' for _, ty in d.data): return ('a', v('among'), [('ls', [con(c) for c, _ in d.data])])
                    for c, ty in d.data:
                        e = ('a', v('among'), [('ls', [con(c)])]); ty = self.put(ty, dict(zip(d.vars, xs))); to = ways
                        while ty[0] == 'arrow':
                            if h[1] in self.heads(ty[1]) and (xs or ty[1][:2] != h[:2]): self.fail(self.where, f'values of the recursive type {s} to try')
                            # the lambda below binds `again`
                            if h[1] in self.heads(ty[1]): e = ('a', v('with'), [e, v('again')]); to = deep
                            else: e = ('a', v('with'), [e, go(ty[1])])
                            ty = ty[2]
                        to.append(e)
                    if deep and not ways: self.fail(self.where, f'values of the type {s}, which has none without itself, to try')
                    if deep: return ('a', v('nested'), [('ls', ways), ('l', [v('again')], ('ls', deep))])
                    return ('a', v('mixed'), [('ls', ways)]) if len(ways) > 1 else ways[0]
            self.fail(self.where, f'values of the type {s} to try')
        out = go(t); self.used |= {x[1] for x in self.vars(out)} - {'again'}; return out

    # ---- definitions

    def comment(self, d): return ''

    def split_suc(self, pats, body):
        """translates patterns. `suc n` of ℕ becomes a variable, and `n` is
        one less than it. `pos n` and `negsuc n` of ℤ become a variable
        with a test in `signs`, and `n` is computed from it
        """
        lets = []; self.signs = []
        def go(p):
            if p[0] == 'app' and p[1][0] == 'var' and p[1][1] in ('pos', 'negsuc') and self.meaning(p[1])[0] == 'def':
                q = p[2][0]; z = ('v', f'z{len(self.signs) + 1}'); one = 0; self.where = p[1][2]
                if self.whole_type() != 'Integer': self.fail(p[1][2], f'the pattern `{p[1][1]}` at `Int`')
                if q[:2] == ('var', 'zero') or q == ('num', 0, q[-1]):
                    if p[1][1] == 'pos': return ('hs', ('n', 0))
                    self.signs.append(('o', '==', z, ('n', -1))); return ('hs', z)
                if q[0] == 'app' and q[1][:2] == ('var', 'suc'): q = q[2][0]; one = 1
                if q[0] != 'var' or self.meaning(q)[0] != 'local': self.fail(p[1][2], f'the pattern `{p[1][1]}` of a pattern')
                self.signs.append(('o', '<=', ('n', one), z) if p[1][1] == 'pos' else ('o', '<', z, ('n', -one)))
                part = z if p[1][1] == 'pos' and not one else ('o', '-', z, ('n', 1)) if p[1][1] == 'pos' else ('o', '-', ('n', -1 - one), z)
                if q[1] != '_': lets.append((('v', self.local(q[1])), self.applied('magnitude', [part]), True))
                return ('hs', z)
            if p[0] == 'app' and p[1][0] == 'var' and p[1][1] == 'suc':
                q = p[2][0]
                if q[0] != 'var' or self.meaning(q)[0] != 'local': self.fail(self.where, '`suc` of a pattern')
                n = self.local(q[1]) + '1'; lets.append((('v', self.local(q[1])), ('o', '-', ('v', n), ('n', 1)), q[1] != '_')); return ('hs', ('v', n))
            if p[0] == 'app': return ('app', p[1], [go(x) for x in p[2]])
            if p[0] == 'tuple': return ('tuple', [go(x) for x in p[1]])
            return p
        return [self.pattern(go(p)) for p in pats], lets

    def family(self, q): return q[0] in FAMILIES and q[1][0] in ('arrow', 'pi')
    # whether it is a type; an explicit parameter with arguments is a relation
    def kind(self, q): return self.sort(q[1]) and (q[2] or q[1][0] not in ('arrow', 'pi'))

    def equations(self, name, clauses, first, indent=0):
        """`first`: patterns that come before the others, for the parameters of
        the module
        """
        out = []; pad = ' ' * indent
        for i, (pats, body, local, at) in enumerate(clauses):
            self.where = at; ps, lets = self.split_suc(pats, body); signs = self.signs; e = self.expr(body)
            for v, x, named in reversed(lets):
                if named and v in self.vars(e): e = ('let', v, x, e)
            earlier = [self.split_suc(q[0], None)[0] for q in clauses[:i]]
            zeros = lambda j: any(x[j] == ('n', 0) for x in earlier)
            tests = signs + [('o', '<', ('n', 0), p) for j, p in enumerate(ps) if any(l[1][0] == 'o' and l[1][2] == p for l in lets) and not zeros(j)]
            head = ' '.join([name] + [flat(x, 10) for x in first + ps])
            if tests: head += ' | ' + ', '.join(flat(x) for x in tests)
            ls = lay(e, indent + len(head) + 3)
            if len(ls) > 1: ls = lay(e, indent + 2); out += [pad + head + ' ='] + [pad + '  ' + ls[0]] + ls[1:]
            else: out.append(pad + head + ' = ' + ls[0])
            if local:
                out.append(pad + '  where')
                for d in local.values():
                    if isinstance(d.clauses, str): raise Refused(d.clauses)
                    self.where = d.at; out.append(pad + f'    {self.local(d.name)} :: {self.type(d.ty, {})}'); out += self.equations(self.local(d.name), d.clauses, [], indent + 4)
        return out

    def function(self, d, clause=False):
        if d.at in self.done: return
        clause = clause or self.clauses and d.name + '-is' in File.of(d.at[0]).defs
        if isinstance(d.clauses, str): raise Refused(d.clauses)
        if d.ty is None or not d.clauses: self.fail(d.at, f'`{d.name}`: no type or no clauses')
        self.done[d.at] = name = self.top(d); vs_ = self.vs; keep = self.turn, self.inside, self.where, self.G, self.Gs, self.Gd
        low, self.low = self.low, {}; self.where = d.at; self.inside = d.scope; self.turn = None; self.G = None
        vs = {q[0]: self.tyvar(q[0]) for q in d.params if self.kind(q)}; outer, self.given = self.given, []
        t = d.ty
        while t[0] == 'pi' and self.sort(t[2]) and (t[4] or self.uses(t[3], t[1])): vs[t[1]] = self.tyvar(t[1]); t = t[3]
        ps = [q for q in d.params if not self.kind(q) and not self.family(q)]
        for q in ps:
            if q[2]: self.fail(d.at, f'the implicit parameter `{q[0]}`')
        ty = d.ty
        for q in reversed(ps): ty = ('arrow', q[1], ty)
        first = [('v', self.local(q[0])) for q in ps]; clauses = d.clauses
        sig = self.type(ty, vs); self.vs = vs
        if clause:
            clauses = self.clause_of(d); self.G = name; self.Gs = first; self.Gd = d.at
            if d.at not in self.risks: self.risks[d.at] = False; self.risks[d.at] = self.risky(clauses[0][1])
        elif len(clauses) == 1 and (x := clauses[0][1])[0] == 'app' and x[1][:2] == ('var', 'loop') and self.meaning(x[1]) == ('prim', ('Turns', 'loop')):
            # a loop by turns: prints its turn, with the call itself for `again`
            t = self.meaning(x[2][0] if x[2][0][0] == 'var' else x[2][0][1])[1]
            clauses = [(self.untuple(c[0][0]), *c[1:]) for c in t.clauses]; self.turn = (name, first)
        cases, self.cases = self.cases, len(clauses) > 1; ls = self.equations(name, clauses, first); self.cases = cases
        if self.given:
            # if two clauses have the same one, it is one argument
            self.given = list(dict.fromkeys(self.given))
            if len({x for x, _ in self.given}) < len(self.given): self.fail(d.at, 'a witness with two types')
            sig = ' -> '.join([f'({ty})' if ' ' in ty else ty for _, ty in self.given] + [sig]); head = ' '.join([name] + [x for x, _ in self.given])
            ls = [re.sub(rf"^{name}(?![\w'])", head, l) for l in ls]; self.given = []; self.needs.add(name)
        text = '\n'.join(ls)
        # `≡` is the equality of the values, so the instance has to tell apart
        # all values that differ
        if vs and (re.search(r' (==|/=) ', text) or any(re.search(rf"(?<![\w']){n}(?![\w'])", text) for n in self.eqs)):
            self.eqs.add(name); eq = [f'Eq {v}' for v in dict.fromkeys(vs.values()) if re.search(rf"(?<![\w']){v}(?![\w'])", sig)]; sig = (f'({", ".join(eq)})' if len(eq) > 1 else ''.join(eq)) + (' => ' if eq else '') + sig
        self.out.append('\n'.join(self.signature(name, sig) + ls)); self.turn, self.inside, self.where, self.G, self.Gs, self.Gd = keep; self.low = low; self.given = outer; self.vs = vs_

    def signature(self, name, sig):
        if len(name) + 4 + len(sig) <= 80: return [f'{name} :: {sig}']
        parts, d, last = [], 0, 0
        for i, c in enumerate(sig):
            d += (c in '([') - (c in ')]')
            if d == 0 and sig.startswith(' -> ', i): parts.append(sig[last:i]); last = i + 4
        parts.append(sig[last:]); return [f'{name}', '  :: ' + parts[0]] + [f'  -> {x}' for x in parts[1:]]

    def clause_of(self, d):
        """the clause, from `NAME-is : (G : ..) (x1 : ..) → BODY G x1 .. ≡
        CLAUSE`
        """
        f = File.of(d.at[0]); l = f.defs.get(d.name + '-is')
        if not l or l.ty is None: self.fail(d.at, f'`{d.name}` without a lemma `{d.name}-is`')
        t, xs = l.ty, []
        while t[0] == 'pi': xs.append(t[1]); t = t[3]
        at = l.at
        return [([('hsvar', x) for x in xs[xs[:1] == ['G']:]], t[2][1], {}, at[:2])]

    def answers(self, t, seen=(), given=()):
        """which answers the claim for this statement can give: (No, Yes).
        `every` never gives Yes and `some` never gives No (Say.hs). Where
        `claim` prints `each`, `oneOf` or a `case` for a quantifier, the
        claim can give both, which this function does not take into account
        """
        k = t[0]; go = lambda x: self.answers(x, seen, given); some = lambda rs: (any(n for n, _ in rs), any(y for _, y in rs))
        if k == 'arrow': (a, b), (c, e) = go(t[1]), go(t[2]); return b and c, a or e
        if k == 'times': rs = [go(x) for x in t[1]]; return any(n for n, _ in rs), all(y for _, y in rs)
        if k == 'pi': return go(t[3])[0], False
        if k == 'sigma': return False, go(t[3])[1]
        if k == 'elim': return some([go(b) for _, b in t[2]])
        head, xs = (t[1], t[2]) if k == 'app' else (t, []); n = head[1] if head[0] == 'var' else ''
        if n in ('Unit', '⊥'): return n == '⊥', n == 'Unit'
        if n == '¬◌': return go(xs[0])[::-1]
        if n in ('◌⊎◌', '◌∨₁◌'): rs = [go(x) for x in xs]; return all(n for n, _ in rs), any(y for _, y in rs)
        if n == '◌↔◌': (a, b), (c, e) = go(xs[0]), go(xs[1]); return b and c or e and a, (a or e) and (c or b)
        if n == 'cond': return some([go(x) for x in xs[1:]])
        # a predicate that was passed as an argument
        if n in dict(given): return dict(given)[n]
        if n and self.prop(head):
            d = self.meaning(head)[1]
            # a recursive call adds only what the other clauses can say
            if d.at in seen: return False, False
            if not isinstance(d.clauses, list): return True, True
            passed = lambda ps: tuple((p[1], go(x)) for p, x in zip(ps, xs) if p[0] == 'var' and (h := x[1] if x[0] == 'app' else x)[0] == 'var' and (h[1] in dict(given) or self.meaning(h)[0] == 'def' and self.prop(h)))
            return some([self.answers(c[1], seen + (d.at,), passed(c[0])) for c in d.clauses])
        return True, True  # a test

    def never(self, t):
        "the parts of a statement whose claim can never say No; the whole statement if none of its parts can"
        if not self.answers(t)[0]: return [t]
        if t[0] in ('pi', 'arrow'): return self.never(t[3] if t[0] == 'pi' else t[2])
        return [p for x in t[1] for p in self.never(x)] if t[0] == 'times' else []

    def fact(self, d):
        """prints a theorem as a claim about everything that it quantifies over,
        with values to try
        """
        if d.at in self.done: return
        name = self.done[d.at] = self.top(d); self.where, self.inside, self.low = d.at, d.scope, {}
        t = d.ty; qs, premises = [], []
        for q in reversed(d.params): t = ('pi', q[0], q[1], t, q[2])
        while t[0] in ('pi', 'arrow'):
            if t[0] == 'pi': qs.append((t[1], t[2])); t = t[3]
            else: premises.append(t[1]); t = t[2]
        for p in reversed(premises): t = ('arrow', p, t)
        for x, ty in qs:
            if self.sort(ty): self.fail(d.at, f'`{d.name}`: a claim about all types')
        e = self.claim(t); ts = [self.type(ty, {}) for _, ty in qs]; one = ('v', self.local(qs[0][0])) if len(qs) == 1 else ('t', [('v', self.local(x)) for x, _ in qs])
        try:
            hint = self.tries(qs[-1][1])
            for x, ty in reversed(qs[:-1]): hint = ('a', ('v', 'pairs'), [self.tries(ty), hint])
        except Refused as x: self.fail(d.at, f'`{d.name}`: {x}')
        if len(qs) > 2:  # tuples from pairs
            nest = ('v', self.local(qs[-1][0]))
            for x, _ in reversed(qs[:-1]): nest = ('t', [('v', self.local(x)), nest])
            one = nest; tt = ts[-1]
            for x in reversed(ts[:-1]): tt = f'({x}, {tt})'
        else: tt = ts[0] if len(ts) == 1 else f'({ts[0]}, {ts[1]})'
        weak = self.never(t); note = [] if not weak else [f'-- | By its quantifiers this claim can never say No: {name} refutes nothing, whatever the functions do.' if weak == [t] else f'-- | {len(weak)} part(s) of this claim can by their quantifiers never say No.']
        if weak: print(f'cannot refute: {name}{"" if weak == [t] else ", in part"}')
        body = lay(e, 2); self.out.append('\n'.join(note + [f'{name} :: Tries {tt if tt[0] in "([" or " " not in tt else "(" + tt + ")"} -> Say', f'{name} tries = every tries \\{flat(one, 10)} ->', '  ' + body[0]] + body[1:]))
        self.used |= {'Say', 'pairs'}; self.hints.append((name, hint))

    def naturals_(self): self.used.add('naturals'); return ('v', 'naturals')

    def coded(self, c, way):
        """for a code, the function that converts a value of the type here into
        one of the program's type ('there'), or the other way ('back'); None
        if nothing changes
        """
        k = c[0]; v = lambda x: ('v', x); opposite = {'there': 'back', 'back': 'there'}[way]
        if k == 'param': return v(f'to_{self.param(c[1])}')
        if not self.changed(c) and not self.over(c): return None
        if k == 'box': return self.coded(c[1], way)
        if k == 'char': return self.applied('toChar' if way == 'there' else 'fromChar', [])
        if k == 'int': return v('fromInteger' if way == 'there' else 'toInteger')
        if k in ('byte', 'word16', 'word32', 'word64'): return v('fromIntegral')
        if k in ('list', 'maybe'): return ('a', v('fmap'), [self.coded(c[1], way)])
        of = lambda f, x: ('a', f, [x]) if f else x
        if k == 'both': return ('l', [('t', [v('a'), v('b')])], ('t', [of(self.coded(x, way), v(n)) for x, n in zip(c[1:], 'ab')]))
        if k == 'own': return ('a', f, [self.coded(x, way) or v('id') for x in c[2]]) if (f := self.between(c[1], way)) and c[2] else f
        if k in ('pure', 'later'):
            xs, r = ([c[1]], c[2]) if k == 'pure' else c[1]
            if not xs: return self.coded(r, way)
            if any(self.over(x) for x in xs): self.fail(self.where, 'a function over a type variable inside a data type')
            ys = [v(f'y{i + 1}') for i in range(len(xs))]; return ('l', [v('f'), *ys], of(self.coded(r, way), ('a', v('f'), [of(self.coded(x, opposite), y) for x, y in zip(xs, ys)])))
        self.fail(self.where, f'a change of `{k}` between the two languages')

    def hint(self, c, again=None):
        """for a code, the values to try, from Tries.hs; `again` is the data
        type that we are in
        """
        v = lambda x: ('v', x); k = c[0]; words = {'word16': 2 ** 16, 'word32': 2 ** 32, 'word64': 2 ** 64}
        if k == 'box': return self.hint(c[1])
        if k in ('var', 'bool'): return v({'var': 'naturals', 'bool': 'truths'}[k])
        near = {'nat': 'nearNaturals', 'whole': 'nearIntegers', 'byte': 'nearBytes', 'int': 'nearInts' if self.whole_type() == 'Int' else 'nearWideInts'}
        if k in near: return ('a', v(near[k]), [v('near')])
        if k in words: return ('a', v('below'), [('n', words[k]), v('near')])
        if k == 'unit': return ('a', v('among'), [('ls', [('t', [])])])
        if k == 'char' or k == 'list' and c[1] in (('char',), ('box', ('char',))): return ('a', v('chars' if k == 'char' else 'texts'), [v('pool'), v('near')])
        if k in ('list', 'maybe', 'both'): return ('a', v({'list': 'lists', 'maybe': 'options', 'both': 'pairs'}[k]), [self.hint(x) for x in c[1:]])
        if k in ('pure', 'later'):
            xs, r = ([c[1]], c[2]) if k == 'pure' else c[1]; h = self.hint(r)
            for x in xs:
                if any(y[0] == 'pure' or y[0] == 'later' and y[1][0] for y in self.within(x)): self.fail(self.where, 'a function to try that takes a function')
                self.written(x); h = ('a', v('functions'), [h])
            return h
        if k == 'own' and not self.T.is_class(c[1]):
            ways, deep = [], []; cons = self.asked(lambda: self.T.constructors(c))
            if not any(fs for _, fs in cons): return ('a', v('among'), [('ls', [v(self.own_con(c[1], n)) for n, _ in cons])])
            for n, fs in cons:
                e = ('a', v('among'), [('ls', [v(self.own_con(c[1], n))])]); to = ways
                for f in fs:
                    # the lambda below binds `again`
                    if f == c: e = ('a', v('with'), [e, v('again')]); to = deep
                    elif self.T.inside(f, c): self.fail(self.where, f'values to try of the type `{c[1]}`, which contains itself inside another type')
                    else: e = ('a', v('with'), [e, self.hint(f)])
                to.append(e)
            if deep and not ways: self.fail(self.where, f'values to try of the type `{c[1]}`, which has none without itself')
            if deep: return ('a', v('nested'), [('ls', ways), ('l', [v('again')], ('ls', deep))])
            return ('a', v('mixed'), [('ls', ways)]) if len(ways) > 1 else ways[0]
        self.fail(self.where, 'a class whose dictionary is an argument')

    def same(self, d):
        """the function of the prototype and the one printed here at the same
        values, as pairs of results, both in the type that AnTT has for them
        (Agree.hs)
        """
        from codes import SILENT
        text = File.of(d.at[0]).text; m = re.search(rf'(?m)Computes (\S+?`\S+) {re.escape(d.name)}_type', text)
        if not m: self.fail(d.at, f'`{d.name}` as a function of the prototype')
        self.where = d.at; its, res = self.asked(lambda: self.T.signature(m[1]))[0]
        if len(self.args(d.ty)) != len(its): self.fail(d.at, f'`{d.name}` with other arguments than its type has')
        all_ = [('t', []) if c == SILENT else ('v', f'x{i + 1}') for i, c in enumerate(its)]; its, xs = (*zip(*[z for z in zip(its, all_) if z[0] != SILENT]),) or ((), ())
        if any(c[0] == 'pure' or c[0] == 'later' and c[1][0] for c in self.within(res)): self.fail(d.at, 'a comparison of functions, which are in the result')
        # the comparison takes a result apart, also one whose type is from the
        # program
        for c in self.within(res):
            if c[0] == 'own' and c[1] not in PLAIN and not self.mirrored(c[1]):
                vs = [self.param(p) for p in self.T.data[c[1]][0]]; ty = ' '.join([self.own_type(c[1])] + vs); ty = f'({ty})' if vs else ty; given = ', '.join(f'Data {v}' for v in vs)
                if (line := f'deriving instance {f"({given}) => " if vs else ""}Data {ty}') not in self.out: self.out.append(line)
        hints = [self.hint(c) for c in its]; nest, tt, hint = (xs[-1], self.written(its[-1], 10), hints[-1]) if xs else (('v', '_'), 'Natural', self.naturals_())
        for x, c, h in zip(reversed(xs[:-1]), reversed(its[:-1]), reversed(hints[:-1])): nest = ('t', [x, nest]); tt = f'({self.written(c)}, {tt})'; hint = ('a', ('v', 'pairs'), [h, hint])
        module, f = self.T.linked['found'][m[1]]; f = ('v', self.theirs(f'{module}:', f)); mine = ('v', self.done[d.at])
        proto = [('a', g, [x]) if (g := self.coded(c, 'there')) else x for c, x in zip(its, xs)]; back = self.coded(res, 'back')
        two = [('a', f, proto) if xs else f, ('a', mine, all_) if all_ else mine]
        if back: two[0] = ('a', back, [two[0]])
        # F is right only where `ok` holds
        ok = File.of(d.at[0]).defs.get(d.name + '_ok')
        if ok and isinstance(ok.clauses, list) and len(ok.clauses) == 1 and ok.clauses[0][1][:2] != ('var', 'true') and not self.clauses:
            self.where = ok.at; good = self.expr(ok.clauses[0][1])
            if [x for x in self.vars(good) if re.fullmatch(r'x\d+', x[1]) and x not in xs]: self.fail(ok.at, 'the names in `ok`')
        else: good = None
        two = ('t', [two[0], two[1]]); e = lay(('if', good, two, ('v', 'undefined')) if good else two, 2); n = f'same_{self.done[d.at]}'
        self.out.append('\n'.join([f'{n} :: Tries {tt} -> Compared', f'{n} tries = compared tries \\{flat(nest, 10)} ->', '  ' + e[0]] + e[1:])); self.compared.append((self.done[d.at], n, hint))

    def few(self, h):
        if h[0] == 'a' and (few := {'nearNaturals': 'fewNaturals', 'nearIntegers': 'fewIntegers', 'nearInts': 'fewInts', 'nearWideInts': 'fewIntegers'}.get(h[1][1])): return ('v', few)
        return ('v', {'naturals': 'fewNaturals', 'integers': 'fewIntegers', 'ints': 'fewInts', 'wideInts': 'fewIntegers'}.get(h[1], h[1])) if h[0] == 'v' else tuple([self.few(y) for y in x] if isinstance(x, list) else self.few(x) if isinstance(x, tuple) else x for x in h)

    def numbers(self, name):
        """the numbers in the text of a function here and of the functions that
        it calls, each with its neighbours: where a test has such a number,
        a fault next to it would show there. Also the numbers of the program
        that are in no function here, since the plugin may have lost one
        """
        texts = {}; seen, todo = set(), [name]
        for t in self.out: texts.setdefault(re.match(r"(?:-- [^\n]*\n)?([\w']+)", t)[1], t)
        while todo:
            if (n := todo.pop()) in texts and n not in seen: seen.add(n); todo += re.findall(r"(?<![\w'.])[a-z_][\w']*", texts[n])
        found = {int(x) for n in seen for x in re.findall(r"(?<![\w'.])-?\d+(?![\w'.])", texts[n])}; return sorted({m for n in found for m in (n - 1, n, n + 1)} | self.lost())

    def lost(self):
        """the numbers of the program that are in no function here, at most 40"""
        code = ' '.join(re.sub(r'''--[^\n]*|\{-.*?-\}|'(?:[^'\\\n]|\\[^\n'][^'\n]*|\\')'|"(?:[^"\\\n]|\\.)*"''', ' ', open(f, encoding='utf8').read(), flags=re.S) for f in sorted(glob.glob(f'{self.base}/hs/*.hs')))
        word = r"(?<![\w'.])\d+(?![\w'.])"; here = set(re.findall(word, ' '.join(self.out))); return {int(x) for x in [x for x in dict.fromkeys(re.findall(word, code)) if x not in here][:40]}

    def pool(self):
        """the texts to try: the literals from the inputs beside the program and
        from the program, as they are written there; the first 200 with fewer
        than 400 characters
        """
        pool = {}
        # the first few are tried more often than the others
        for f in sorted(glob.glob(f'{self.base}/hs/*.texts')) + sorted(glob.glob(f'{self.base}/hs/*.hs')):
            for m in re.finditer(r'''--[^\n]*|\{-.*?-\}|[A-Za-z_][\w']*|(?P<s>"(?:[^"\\\n]|\\[^\s])*")|'(?P<c>[^'\\\n]|\\[^\n'][^'\n]*|\\')\'''', open(f, encoding='utf8').read(), re.S):
                if m['s'] and len(m['s']) < 400: pool[m['s']] = 0
                if m['c']: pool['"' + {'"': '\\"'}.get(m['c'], m['c']) + '"'] = 0
        return [('v', x) for x in [*pool][:200]]

    def module(self, name):
        few = lambda n: self.small is True or self.small and n.removesuffix(self.suffix) in self.small
        self.hints = [(n, self.few(h) if few(n) else h) for n, h in self.hints]; self.compared = [(n, f, self.few(h) if few(n) else h) for n, f, h in self.compared]
        self.compared = [(n, f, ('a', ('v', 'firstly'), [('ls', [('n', x) for x in self.also[n.removesuffix(self.suffix)]]), h]) if n.removesuffix(self.suffix) in self.also else h) for n, f, h in self.compared]
        table = lambda rows: '[ ' + '\n  , '.join('\n'.join(lay(x, 4)) for x in rows) + '\n  ]'; lists = []
        def listed(n, ty, xs): lists.append('\n'.join([f'{n} :: {ty}', f'{n} ='] + ['  ' + l if i == 0 else l for i, l in enumerate(lay(('ls', xs), 2))])); return ('v', n)
        def put(h, to): return to.get(h[1], h) if h[0] == 'v' else tuple([put(y, to) for y in x] if isinstance(x, list) else put(x, to) if isinstance(x, tuple) else x for x in h)
        if "'pool'" in str(self.compared): listed('pool', '[String]', self.pool())
        self.compared = [(n, f, put(h, {'near': listed(f'near_{n}', '[Integer]', [('n', x) for x in self.numbers(n)])}) if "'near'" in str(h) else h) for n, f, h in self.compared]
        if self.hints: self.out.append('-- | Each claim over the values that Tries.hs has for its types.\nclaims :: [(String, Say)]\nclaims =\n  ' + table([('t', [('v', f'"{n}"'), ('a', ('v', n), [h])]) for n, h in self.hints]))
        elif self.compared: self.out.append('claims :: [(String, Say)]\nclaims = []')
        if self.compared: self.out.append('-- | Each function here and that of the prototype over such values.\ncomparisons :: [(String, Compared)]\ncomparisons =\n  ' + table([('t', [('v', f'"{n}"'), ('a', ('v', f), [h])]) for n, f, h in self.compared]))
        self.out += lists
        text = '\n\n'.join(self.out + [HELPERS[h] for h in self.helpers]); has = lambda w: re.search(rf"(?<![\w']){re.escape(w)}(?![\w'])", text)
        lines = ['{-# LANGUAGE GHC2024, BlockArguments #-}', f'-- | Printed by antt2hs.py. Not trusted.', f'module {name} where', '']
        lines += [f'import {m}' for m in self.imports]
        lines += [f'import qualified {m}' for m in self.beside]
        if has('Data'): lines.append('import Data.Data (Data)')
        if has('Natural'): lines.append('import Numeric.Natural (Natural)')
        if has('Say'): lines += ['import Say hiding (Tries, among, lists, naturals, pairs)', 'import Tries']
        if self.compared: lines.append('import Agree')
        return '\n'.join(lines).rstrip() + '\n\n' + text + '\n'

def main(args):
    opts, names = {'suffix': '2', 'imports': [], 'whole': None}, []; clause = same = False
    base, out, args = args[0].rstrip('/'), args[1], args[2:]
    while args:
        a = args.pop(0)
        if a == '--suffix': opts['suffix'] = args.pop(0)
        elif a == '--import': opts['imports'].append(args.pop(0))
        elif a in ('--int', '--integer'): opts['whole'] = a[2:].capitalize()
        elif a.partition('=')[0] == '--small': opts['small'] = set(a[8:].split(',')) if a[7:] else True
        elif a.startswith('--also='): opts.setdefault('also', []).append((a[7:].split(':')[0], [int(x) for x in a.split(':')[1].split(',')]))
        elif a == '--witness': opts['witness'] = args.pop(0).split(',')
        elif a == '--clause': clause = True
        elif a == '--same': same = True
        else: names.append(a)
    P = Printer(base, **opts); same_ = []; P.clauses = clause
    for n in names:
        file, name = n.rsplit(':', 1) if ':' in n else (f'{base}/antt/src/{n.split(".")[0]}.antt', n.split('.', 1)[1])
        d = File.of(file).defs.get(name)
        if d is None: raise Refused(f'{file}: no definition `{name}`')
        t = d.ty
        while t and t[0] in ('pi', 'arrow'): t = t[3] if t[0] == 'pi' else t[2]
        is_fact = t and (t[0] in ('times', 'sigma') and any(o in str(t) for o in ('◌≡◌', '◌≤◌', '◌<◌')) or t[0] == 'app' and t[1][0] == 'var' and (t[1][1] in ('◌≡◌', '◌≤◌', '◌<◌', '◌⊎◌', '◌≢◌', '◌↔◌') or P.prop(t[1])))
        if is_fact and not clause: P.fact(d); continue
        P.function(d, clause)
        if same: same_.append(d)
    for d in same_: P.same(d)
    open(out, 'w').write(P.module(os.path.basename(out)[:-3]))
    print(f'{out}: {len(P.out)} definitions, {open(out).read().count(chr(10))} lines')

def prop(self, head):
    """whether it is a call of a function into `Type 0` that is not a data type"""
    if head[1] in ('List', 'Option', 'Outcome', 'Turn'): return False
    m = self.meaning(head)
    return m[0] == 'def' and m[1].data is None and m[1].ty is not None and self.sort(m[1].ty) and not all(self.sort(x) for x in self.args(m[1].ty))
def args_(self, t):
    out = []
    while t[0] in ('pi', 'arrow'): out.append(t[2] if t[0] == 'pi' else t[1]); t = t[3] if t[0] == 'pi' else t[2]
    return out
Printer.prop, Printer.args = prop, args_

if __name__ == '__main__':
    if len(sys.argv) < 4: sys.exit(__doc__)
    try: main(sys.argv[1:])
    except Refused as e: sys.exit(f'refused: {e}')
