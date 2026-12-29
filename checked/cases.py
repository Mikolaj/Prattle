"""Cases for the theorems of said.py: for each theorem, values at which all its
premises hold at once, with the thunks for which the machine returns them,
for AnTT to check (tree/Met.antt). A theorem with a premise that can never
hold, such as an `ok` that is always false, has no case, and AnTT refuses its
CaseX.

The values are the simplest of their types: 0, the empty list, a constant
function; a type variable stands for the numbers. Where these do not work,
cases.list has a line `TREE NAME VALUE..`, with the values in Haskell
as in inputs/ and `_` for the simplest one, or a line `TREE NAME NO
CASE: REASON`. Nothing here is trusted: a wrong case is refused.

usage: checked/cases.py SRC MODULE.THEOREM MODULE.CASE TYPE

Checks whether CASE, which is written by hand, is a use of THEOREM with all
its premises met. TYPE is a file with the type that AnTT prints for CASE.
prove.sh runs this. A name in that type may stand for a premise, so the type
is printed for a person to read.

usage: checked/cases.py each SRC NAME.. < SAID

Checks whether each NAME has its theorem in a SaidX.antt and a use of it at a
case in CaseX.antt, or whether SAID, the output of said.py, says NO CASE for
it; and whether these files define only what said.py and properties/stated.py
write there. prove.sh runs this too, since said.py may have left a name out
silently.
"""
import os, re, sys
# prove.sh starts Python so that it does not search the folder of this file,
# which has names.py
sys.path.append(os.path.dirname(os.path.abspath(__file__)))
from names import WIDE, imports, lower, word

CODES = 'no_vars with_var any bool both box byte char int later list maybe nat pure to unit whole word16 word32 word64 ◌⇒◌'.split()
LIMIT = {'byte': 'a_byte', 'char': 'a_char'} | {w: f'a_{w}' for w in WIDE}

def read(text):
    """the values in a line of Haskell: a number, a character, a list, a tuple,
    or a constructor with its fields
    """
    ts = re.findall(r'"(?:[^"\\]|\\.)*"|\'(?:[^\'\\]|\\.)+\'|-?\d+|[\w\'.]+|[()\[\],]', text)
    def atom():
        t = ts.pop(0)
        if t in '([':
            xs = []
            while ts[0] not in ')]':
                xs.append(many())
                if ts[0] == ',': ts.pop(0)
            ts.pop(0)
            return ['list', *xs] if t == '[' else xs[0] if len(xs) == 1 else ['tuple', *xs]
        if t[0] == '"': return ['list', *(ord(c) for c in eval(t))]
        return ord(eval(t)) if t[0] == "'" else int(t) if re.fullmatch(r'-?\d+', t) else t
    def many():
        xs = [atom()]
        while ts and ts[0] not in list(')],'): xs.append(atom())
        return xs[0] if len(xs) == 1 else ['con', *xs]
    out = []
    while ts: out.append(atom())
    return out

class Case:
    def __init__(self, T): self.T, self.depth = T, {}; self.measure()

    def measure(self):
        """For each type of the program, the constructor to use for its simplest
        value: one whose fields need no value of the type itself.
        """
        def of(c):
            if c[0] in ('list', 'maybe'): return 0
            if c[0] == 'pure': return of(c[2])
            if c[0] == 'later': return of(c[1][1])
            if c[0] == 'own': return self.depth.get(c, (None, 0))[0]
            ds = [of(x) for x in c[1:] if isinstance(x, tuple)]
            return None if None in ds else max(ds, default=0)
        for _ in self.T.own:
            for it in self.T.own:
                for k, (_, fs) in enumerate(self.T.constructors(it)):
                    ds = [of(f) for f in fs]
                    if None not in ds and (it not in self.depth or 1 + max(ds, default=0) < self.depth[it][0]): self.depth[it] = (1 + max(ds, default=0), k)

    def some(self, c, v='_'):
        """AnTT source for the value V of the code C, or for the simplest value,
        with its thunk.
        """
        T, some = self.T, self.some
        if c[0] in ('nat', 'var'): return f'(a_nat {0 if v == "_" else v})'
        if c[0] in LIMIT: return f'({LIMIT[c[0]]} {0 if v == "_" else v} omega)'
        if c[0] in ('int', 'whole'): z = 0 if v == '_' else v; return f'({"an_int" if c[0] == "int" else "a_whole"} ({f"pos {z}" if z >= 0 else f"negsuc {-z - 1}"}){" refl" if c[0] == "int" else ""})'
        if c[0] == 'bool': return f'(a_bool {"false" if v == "_" else v.lower()})'
        if c[0] == 'unit': return 'a_unit'
        if c[0] == 'box': return f'(boxed {T.show(c[1])} {some(c[1], v)})'
        if c[0] == 'list':
            o = f'(no_items {T.show(c[1])})'
            for x in reversed(v[1:] if v != '_' else []): o = f'(item {T.show(c[1])} {some(c[1], x)} {o})'
            return o
        if c[0] == 'maybe': return f'(nothing {T.show(c[1])})' if v in ('_', 'Nothing') else f'(just {T.show(c[1])} {some(c[1], v[2])})'
        if c[0] == 'both': x, y = v[1:] if v != '_' else ('_', '_'); return f'(pair {T.show(c[1])} {T.show(c[2])} {some(c[1], x)} {some(c[2], y)})'
        # a constant function that returns V
        if c[0] == 'pure': return f'(always {T.show(c[1])} {T.show(c[2])} {some(c[2], v)})'
        if c[0] == 'later':
            o, f = f'(lazy {T.show(c[1][1])} {some(c[1][1], v)})', ([], c[1][1])
            for a in reversed(c[1][0]): o = f'(always_ {T.show(a)} {T.show_fun(f, False)} {o})'; f = ([a, *f[0]], f[1])
            return o
        # a dictionary is a tuple
        cons = T.constructors(c); name, vs = (v[1], v[2:]) if isinstance(v, list) and v[0] == 'con' else (cons[0][0], v[1:]) if isinstance(v, list) and v[0] == 'tuple' else (v, [])
        k = self.depth[c][1] if v == '_' else [x[0] for x in cons].index(name); fs = cons[k][1]; o = 'tt'
        for f, x in zip(fs, vs or ['_'] * len(fs)): o = f'({some(f, x)}, {o})'
        return f'(made_of {T.own.index(c)} refl {k} {o} _ refl)'

def arguments(s):
    """Splits arguments such as ` Vars (with_rel (rel nat) no_rels)` into words
    and expressions in brackets, which stay as they are.
    """
    out, depth = [], 0
    for x in re.findall(r'[()]|[^\s()]+|\s+', s):
        if x == ')': depth -= 1
        if depth or x == ')': out[-1] += x
        elif x.strip(): out.append(x)
        if x == '(': depth += 1
    return out

def opened(src, module, names, at, all_=False, needs=None):
    """The names that have to be unfolded so that NAMES of MODULE compute, by
    the module that each is imported from: NAMES and the names in their
    definitions. AT are the parameters of MODULE. With ALL_ they include the
    names that compute without being unfolded. If NEEDS is given, it gets the
    names in the parameters of these modules, such as types of the program,
    by the module that has them.
    """
    out, todo, seen = {}, [(module, n, n, at) for n in names], set()
    own = lambda w: rf"(?m)^( *)(?:(?:unfoldable|abbrev|pub) )*{re.escape(w)} (?:\{{[^}}]*\}} )?:(?: .*)?\n(?:\1.*\n)*?(?=\n|\Z)"
    while todo:
        m, n, as_, at = todo.pop()
        if (m, as_, at) in seen or not os.path.exists(f'{src}/{m}.antt'): continue
        seen.add((m, as_, at)); text = open(f'{src}/{m}.antt').read(); d = re.search(own(n), text)
        if not d: continue
        if all_ or 'unfoldable' in d[0].split(':')[0]: out.setdefault(f'Deep.{m}{at}', []).append(n if n == as_ else f'{n} as {as_}')
        # every set is traversed in the order of the names, since two runs would
        # otherwise write two different texts
        words = set(re.findall(r"[^\s()\[\],.;{}λ]+", d[0])) - {n}
        todo += [(m, w, w, at) for w in sorted(words) if re.search(own(w), text)]
        ps = re.findall(r'\((\w+) :', text.split(' where', 1)[0]) if f'mod {m} ' in text else []; to = dict(zip(ps, arguments(at)))
        # a callee at a second type is `lenAcc as lenAcc2`
        uses = [(u, {x.split(' as ')[-1].strip(): x.split(' as ')[0].strip() for x in u[3].split(',')}) for u in re.finditer(r'(?m)^from (\S+)([^\n]*?) use\s+([^\n]*(?:\n +[^\n]*)*)', text)]
        for u, its in uses:
            if not u[1].startswith('Deep.') or not words & set(its): continue
            todo += [(u[1][5:], its[w], w, re.sub(r'\w+', lambda x: to.get(x[0], x[0]), u[2])) for w in sorted(words & set(its))]
            if needs is None: continue
            for w in sorted(set(re.findall(r"[\w']+", u[2])) - set(to)):
                for v, others in uses:
                    if not v[2] and w in others and w not in needs.setdefault(v[1], []): needs[v[1]].append(w if others[w] == w else f'{others[w]} as {w}')
    return out

MET = """a_nat a_byte a_char a_word16 a_word32 a_word64 a_bool an_int a_whole a_unit no_items item nothing just boxed pair lazy always always_ made_of Met at_case given""".split()

def write(T, given_, src, n, w, module, said, f, F, P, at, plain):
    """Writes CaseX.antt: that the premises of the theorem of N are met at
    once, and what the theorem says there. The theorem is `W-said` in the
    module SAID, for the type `f` and the specification `F`. P and AT are the
    parameters of the modules of the kit and of those of the program, PLAIN
    the names whose value has to be computed, GIVEN_ a line of cases.list.
    """
    closed = lambda s: re.sub(r'\b(Vars|As)\b', 'Numbers', re.sub(r'\b(VarRs|Rs)\b', 'NumbersR', s)) if at else s
    P, at = closed(P), closed(at); As = re.match(r'program names (\([^()]*\)|\S+)', P)[1]; case = module.replace('Eq', 'Case', 1)
    vs = read(given_) if given_ else ['_'] * len(f[0]); C, xs, t = Case(T), 'tt', T.show_fun(f, False)
    if len(vs) != len(f[0]): raise ValueError(f'cases.list has {len(vs)} values for {n}, which has {len(f[0])} arguments')
    for c, v in reversed(list(zip(f[0], vs))): xs = f'({C.some(c, v)}, {xs})'
    # AnTT unfolds a definition for all parameters of its module, so it is
    # imported once, with the first ones; where two modules have the same name,
    # the second gets another one
    needs, once, key0 = {}, {}, f'Deep.{module}{at}'; brought = opened(src, module, plain, at, needs=needs)
    if 'fits_int' not in brought.setdefault('Deep.Int64', []): brought['Deep.Int64'].append('fits_int')
    taken = {f'{w}-said', *MET, *CODES, *(T.data_name(x[1]) for x in T.own), *'of rel if_ Result delayed gives program names shape laws pos negsuc true false none refl'.split()}
    for key in sorted(brought, key=lambda k: k != key0):
        for x, _, as_ in (x.partition(' as ') for x in brought[key]):
            if (key.split()[0], x) in once: continue
            if key != key0: as_ = next(y for y in (as_ or x, *(f'{x}_{i}' for i in range(2, 1000))) if y not in taken | {w, f'{w}_ok'})
            once[key.split()[0], x] = (key, as_ or x); taken.add(as_ or x)
    open_ = {}
    for (_, x), (key, as_) in once.items(): open_.setdefault(key, []).append(x if x == as_ else f'{x} as {as_}')
    names = sorted({as_ for _, as_ in once.values()} | (set(re.findall(r'\w+', xs)) & set(MET[:-3]) if plain else set()))
    body = ['', f'pub {w}-met : Met {t} {F}', f'unfolding {" ".join(names)}', f'{w}-met = ({xs}, _, refl)', '',
            f'pub {w}-case : (rel (Result {t})).is {w}-met.1 (given {t} (of (delayed ∅ (program {n}))) {w}-met.0)', f'{w}-case = at_case {t} _ _ {w}-said {w}-met']
    uses = [('Deep.Numbers', ['Numbers', 'NumbersR'] if at else []), ('Deep.Rules program', ['of', 'no_rels', 'with_rel']), *needs.items(), (f'Deep.Related {P.rsplit(" ", 1)[0] if P[-1] != ")" else P[:P.rindex(" (")]}', ['rel']), *open_.items(), (f'Deep.{module}{at}', [w, f'{w}_ok']), (f'Deep.{said}{at}', [f'{w}-said']), (f'Deep.Equation {As}', ['if_', 'Result']),
            ('Deep.Machine', ['delayed', '∅']), ('Deep.Mono', [] if at else ['As', 'Rs', 'laws', 'names', 'shape']), ('Deep.Named', ['names'] if at else []), (f'Deep.Met {P}', MET), ('Deep.Outcome', ['gives']),
            ('Deep.Own', [f'{T.label(x)}_ty' for x in T.own] + (['OwnAs', 'OwnRs', 'own_laws', 'own_shape'] if at else [])), ('Deep.Program', ['program', n]), ('Deep.Types', CODES), ('Prim.Native.Nat', ['ℕ']), ('RattleIntegers.Integer', ['negsuc', 'pos', 'ℤ']), ('std.Bool', ['Bool', 'false', 'true']),
            ('std.List', ['List']), ('std.Option', ['Option', 'none']), ('std.Path', ['refl'])]
    # the names in the parameters of a module have to be imported before it
    open(f'{src}/{case}.antt', 'w').write(imports([f'-- {n}: written by said.py: a case of the theorem of {said}.antt', f'mod {case} where'], sorted(uses, key=lambda u: ' ' in u[0]), body))
    return case

TOKEN = re.compile(r"""(?<![\w'.«-])b'(?:\\.|[^'\\\n])'|"(?:[^"\\\n]|\\.)*"|\{-|(?:(?<=[ \n(){}⦃⦄.;,@"»])|\A)--[^\n]*""")
def code(file):
    """The source of an AnTT file, or '' if there is no such file, with its
    comments replaced by blanks, by the rules of AnTT's lexer: `{-` and `-}`
    nest, and no comment begins inside a string.
    """
    s, out, at = open(file).read() if os.path.exists(file) else '', '', 0
    while m := TOKEN.search(s, at):
        end, depth = m.end(), m[0] == '{-'
        while depth and (x := re.compile(r'\{-|-\}').search(s, end)): end = x.end(); depth += 1 if x[0] == '{-' else -1
        if depth: end = len(s)
        out += s[at:m.start()] + (re.sub(r'[^\n]', ' ', s[m.start():end]) if m[0][:2] in ('{-', '--') else m[0]); at = end
    return out + s[at:]

def brings(text, module, name): return re.search(rf"(?m)^from Deep\.{re.escape(module)}\b[^\n]* use\s+(?:[^\n]*,\s*)?{re.escape(name)}\s*(?:,|$)", text)

def each(src, names, said):
    """What is wrong with the theorems and cases of these NAMES, and what else
    the files that said.py writes define.
    """
    out, theorems, no_case = [], {}, set(re.findall(r'(?m)^  (\S+): NO CASE: ', said))
    for f in sorted(os.listdir(src)):
        if not re.match(r'(Said|Case[^a-z]).*\.antt$', f): continue
        text = code(f'{src}/{f}'); defined = list(dict.fromkeys(re.findall(r'(?m)^(?!mod |from |unfolding )(?:(?:pub|unfoldable|abbrev|axiom|data|record) )*(\S+)', text)))
        w = next((x[:-5] for x in defined if x.endswith('-said' if f[:4] == 'Said' else '-case')), '')
        if f[:4] == 'Said': theorems.setdefault(w, []).append(f[4:-5])
        beside = [x for x in defined if x not in ([f'{w}-said'] if f[:4] == 'Said' else [f'{w}-{x}' for x in ('met', 'case', 'lawful', 'stated-case')])]
        if beside: out.append(f'  {f} defines beside its {"theorem" if f[:4] == "Said" else "case"}: {", ".join(beside)[:300]}')
    for n in names:
        w = lower(word(re.split('[:`]', n)[-1]))
        if w not in theorems: out.append(f'  {n}: said.py wrote no theorem {w}-said')
        for x in theorems.get(w, []) if n not in no_case else []:
            text = code(f'{src}/Case{x}.antt'); line = rf'(?m)^{re.escape(w)}-case = at_case [^\n]* {re.escape(w)}-said {re.escape(w)}-met$'
            if not text: out.append(f'  {n}: NO CASE: said.py wrote no Case{x}.antt, and gave no reason')
            elif not (re.search(line, text) and brings(text, f'Said{x}', f'{w}-said') and brings(text, 'Met', 'at_case')) or not re.search(rf'(?m)^mod Case{re.escape(x)} where *$', text): out.append(f'  {n}: NO CASE: Case{x}.antt does not use its theorem at a case')
    return out

if __name__ == '__main__':
    if sys.argv[1] == 'each':
        bad = each(sys.argv[2], sys.argv[3:], sys.stdin.read()); print(*bad, f'  {len(sys.argv) - 3} theorems of said.py, ' + ('each with a case or NO CASE' if not bad else f'{len(bad)} fault(s)'), sep='\n'); sys.exit(1 if bad else 0)
    src, theorem, case, type_ = sys.argv[1:]; m, _, c = case.partition('.'); of, _, name = theorem.partition('.'); why = None
    text = code(f'{src}/{m}.antt') if m else ''; t = open(type_).read().strip(); flat = t
    while flat != (flat := re.sub(r'\([^()]*\)', '_', flat)): pass
    if not case: why = 'it has no case: proofs.list needs MODULE.CASE after it, or the word `conditional`'
    elif not t: why = f'AnTT does not know {case}'
    elif re.search(rf'(?m)^mod {re.escape(m)}\s+[({{]', text): why = f'the module of {case} has parameters, which are premises too'
    elif '→' in flat: why = f'{case} has premises left: {t[:300]}'
    elif not re.search(rf"(?m)^{re.escape(c)} = {re.escape(name)}(?![\w'`-])", text) or not brings(text, of, name): why = f'{case} does not use it'
    print(f'  {theorem}: ' + (f'NO CASE: {why}' if why else f'{case} has all its premises met: {" ".join(t.split())[:300]}')); sys.exit(1 if why else 0)
