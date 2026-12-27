#!/usr/bin/env python3
"""States the theorems of a tree of properties again, in the module Stated:
for each NAME that has a theorem NAME-cannot-fail in Proved, it writes
NAME-stated, with that theorem as its proof.

NAME-stated holds for any arguments, each with a thunk of the machine that
is related to it. It says that the machine, on the Core of NAME applied to
these thunks, returns a verdict other than `no_`. The codes of the arguments
are those of the type that GHC gave. Of Proved, which Says.hs prints, only
the premise `OrdLaws` is used: AnTT refuses Stated if the theorem there
has another premise, also as a parameter of its module, or is about other
arguments, another Core or another verdict.

If a theorem requires more than its arguments, that is a condition, and it is
printed. The conditions are:

- `NAME_ok` is true of the arguments, unless it is true of all;
- the first argument, an order, obeys the laws, `OrdLaws`;
- a handwritten code, NAME_type, is not the one of its type;
- the conditions on GHC of `marks` in codes.py;
- cases.list has `NO CASE` for the theorem, so nobody has shown that its
premises can hold at once.

tree.sh writes the module into the tree. properties.sh and prove.sh check
whether it is still what this program writes, and print the conditions.

usage: checked/properties/stated.py DIR write NAME..

Writes DIR/antt/src/Stated.antt.

usage: checked/properties/stated.py DIR NAME..

Checks whether that file is what this program writes, and prints the
condition of each theorem that has one; it ends with 1 if a theorem is
missing.

said.py writes a case for each theorem, values at which all premises of
NAME-right hold at once. For a theorem that requires the laws of an order
this program adds to that case, for AnTT to check, that the order there obeys
them, and a use of NAME-stated at these values. For that cases.list has to
have such an order, since the simplest one obeys none of the laws.
"""
import glob, os, re, sys
here = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, os.path.dirname(here))
import codes

class Tree:
    def __init__(self, base, names):
        self.base, self.src = base, f'{base}/antt/src'; self.T = T = codes.Types(base); proved = f'{self.src}/Proved.antt'; text = open(proved).read() if os.path.exists(proved) else ''
        self.theorems = {n: x[1] for n in names if (x := re.search(rf"(?m)^pub {re.escape(n)}-cannot-fail : (.*(?:\n +.*)*)", text))}; self.uses, self.body = [], []; self.conditions = {n: [] for n in self.theorems}
        self.core = {n: codes.named(T.linked['core'], T.near, n)[0] for n in self.theorems}; types = {n: T.signature(c) for n, c in self.core.items()}
        # those with type variables; if the module also has properties without,
        # the relation for those without is called `rel_closed`
        self.open = {n for n in types if types[n][1]}; mixed = 0 < len(self.open) < len(types)
        hands = {l.split()[3]: open(f).read() for f in sorted(glob.glob(f'{base}/hands/*.antt')) if (l := open(f).readline()).startswith('-- by hand: ')}; listed = [l.split(None, 2) for l in open(f'{here}/../cases.list')]
        self.modules = {l[3:].split(': ')[0]: os.path.basename(f)[:-5] for f in glob.glob(f'{self.src}/Eq*.antt') if (l := open(f).readline()).startswith('-- ')}
        for n in self.theorems: self.state(n, *types[n], hands.get(n, ''), 'rel_closed' if mixed and n not in self.open else 'rel'); self.conditions[n] += [l[2].strip() for l in listed if l[:2] == [os.path.basename(os.path.realpath(base)), n] and l[2].startswith('NO CASE: ')]
        P = 'program names (OwnAs Vars) (own_shape Vars) (OwnRs Vars program names VarRs)' if self.open else 'program names As shape Rs'
        self.uses += [(f'Deep.Related {P}', ['rel']), ('Deep.Related program names As shape Rs', ['rel as rel_closed'] if mixed else []), ('Deep.Named', ['names']) if self.open else ('Deep.Mono', ['As', 'Rs', 'shape', 'names']), ('Deep.Mono', ['As', 'Rs', 'shape'] if mixed else []), ('Deep.Machine', ['Thunk', 'delayed', '∅']), ('Deep.Rules', ['Rel']), ('Deep.Rules program', ['of', 'with']), ('Deep.Laws', ['OrdLaws']),
            ('Deep.Program', ['Name', 'program', *self.core.values()]), ('Deep.Own', [f'{T.label(x)}_ty' for x in T.own] + [T.data_name(x) for x in {x[1]: 0 for x in T.own} if not T.is_class(x)] + [T.con_name(x, c[0]) for x in {x[1]: 0 for x in T.own} if x == 'Say:Verdict' for c in T.data[x][1:]] + (['OwnAs', 'OwnRs', 'own_shape'] if self.open else [])),
            ('Deep.Types', 'any bool both box byte char int later list maybe nat pure to unit whole word16 word32 word64 ◌⇒◌'.split()), ('Deep.Outcome', ['Outcome']), ('Prim.Native.Nat', ['ℕ']), ('RattleIntegers.Integer', ['ℤ']), ('std.Bool', ['Bool', 'true']), ('std.List', ['List']), ('std.Option', ['Option']), ('std.Path', ['refl', '◌≡◌'])]
        given = {x for xs in T.places().values() for x in xs}; self.uses = [*T.places().items(), *[(m, [x for x in xs if m != 'Deep.Own' or x not in given]) for m, xs in self.uses]]
        head = ['-- written by properties/stated.py: what Proved says of each property, stated anew'] + (['mod Stated (Vars : ℕ → Type 0) (VarRs : (i : ℕ) → Rel program (Vars i)) where'] if self.open else ['mod Stated where'])
        # the names in the parameters of a module have to be imported before it
        self.text = codes.imports(head, sorted(self.uses, key=lambda u: ' ' in u[0]), self.body)

    def state(self, n, f, env, hand, rel):
        """Adds the theorem of a property, whose type has the code F, to the
        source of the module, and what the theorem requires beside the
        arguments to the conditions.
        """
        T = self.T; at = ' Vars VarRs' if env else ''; w = codes.lower(codes.word(n)); given = f; m = self.modules[self.core[n]]
        if x := re.search(rf'(?m)^{re.escape(w)}_type = (.*)', hand):
            f = T.read_fun(x[1], f)
            if T.show_fun(f) != T.show_fun(given): self.conditions[n].append(f'for arguments of the codes {T.show_fun(f)}, by hand, and not {T.show_fun(given)}, those of its type')
        if f[1] != ('own', 'Say:Verdict', ()): raise SystemExit(f'{n} gives no Verdict: {T.show(f[1])}')
        xs = [f'x{i + 1}' for i in range(len(f[0]))]; machine = f'of (delayed ∅ (program {self.core[n]}))'
        for x in xs: machine = f'with ({machine}) {x}_thunk'
        text = open(f'{self.src}/{m}.antt').read(); ok = [o for o in re.findall(rf'(?m)^{re.escape(w)}_ok [^\n]*(?:\n +[^\n]*)*', text) if ' : ' not in o.split('=')[0]]; always = bool(ok) and all(re.fullmatch(r'\S+ .*= true', o) for o in ok)
        if not always: self.conditions[n].insert(0, 'only where ' + ' '.join(' '.join(ok).split()))
        laws = 'OrdLaws ' in self.theorems[n]
        if laws: self.conditions[n].append('for an order that obeys the laws')
        self.conditions[n] += codes.marks(T.linked, [self.core[n]])
        asks = ([] if always else [(f'{w}_ok ({", (".join(xs)}, tt' + ')' * len(xs) + ' ≡ true', 'good')]) + ([(f'OrdLaws {xs[0]}', 'laws')] if laws else [])
        self.uses += [('Deep.Proved' + (' Vars VarRs' if self.open else ''), [f'{w}-cannot-fail']), (f'Deep.{m}{at}', [f'{w}_ok'])]
        self.body += ['', f'pub {w}-stated :', *[f'    ({x} : {T.el(c, top=True)}) ({x}_thunk : Thunk Name) → ({rel} {T.show(c)}).is {x} (of {x}_thunk) →' for x, c in zip(xs, f[0])], *[f'    {a} →' for a, _ in asks],
            f'    (v : Verdict) × ({rel} {T.show(f[1])}).is v ({machine}) × ¬ (v ≡ {T.con_name("Say:Verdict", "No")})',
            ' '.join([f'{w}-stated', *[f'{x} {x}_thunk {x}_is' for x in xs], *[b for _, b in asks], '=', f'{w}-cannot-fail', *[f'{x} {x}_thunk {x}_is' for x in xs], 'refl' if always else 'good', *['laws' for _ in [0] if laws]])]

LAWS = 'comparable = λ x y. refl; transitive = λ x y z e. refl; reflexive = λ x. refl; antisymmetric = λ x y e. refl; turned = λ x y. refl; max_is = λ x y. refl; ' \
    'same_transitive = λ x y z e. refl; respected = λ x y z e. refl'  # for an order made of constant functions, as cases.py makes it, each law holds by computing
def lawful(tree, n):
    """Adds the proof of the premise OrdLaws to the case of a theorem, or
    returns what is missing.
    """
    # said.py has already printed this
    if any(c.startswith('NO CASE: ') for c in tree.conditions[n]): return None
    files = [f for f in glob.glob(f'{tree.src}/Case*.antt') if re.search(rf'(?m)^pub {re.escape(n)}-met : ', open(f).read())]
    if len(files) != 1: return 'NO CASE: said.py has written none, so there is no case to which the one for its order could be added'
    count = len(tree.T.signature(tree.core[n])[0][0]); always = not tree.conditions[n][0].startswith('only where ')
    text = open(files[0]).read(); met = f'{n}-met.0'; of = re.search(rf'(?m)^pub {re.escape(n)}-met : Met (.*)$', text)[1]; code = next(of[:i + 1] for i in range(len(of)) if of[:i + 1].count('(') == of[:i + 1].count(')'))
    opened = [x for x in re.search(r'(?m)^from Deep\.Met .* use (.*)$', text)[1].split(', ') if x not in ('Met', 'at_case', 'given')]
    uses = ['from Deep.Laws use OrdLaws', 'from Deep.Own use Verdict, no_', f'from Deep.Stated Numbers NumbersR use {n}-stated', 'from std.Path use ◌≡◌']
    body = ['', '-- written by stated.py: the order of this case obeys the laws, and what the theorem that the verdict is not No says there',
            f'pub {n}-lawful : OrdLaws {met}.0.0', f'unfolding {" ".join([f"{n}-met", *opened])}', f'{n}-lawful = record {{ {LAWS} }}', '',
            f'pub {n}-stated-case : (v : Verdict) × (rel verdict_ty).is v (given {code} (of (delayed ∅ (program z`{n}))) {met}) × ¬ (v ≡ no_)',
            f'{n}-stated-case = {n}-stated ' + ' '.join(f'{met}{".1" * i}.0.{k}' for i in range(count) for k in range(3)) + ('' if always else ' refl') + f' {n}-lawful', '']
    at = text.index('\n\npub '); open(files[0], 'w').write(text[:at].rstrip() + '\n' + '\n'.join(uses) + text[at:].rstrip() + '\n' + '\n'.join(body))
    print(f'  {n}: its verdict is not No for an order that obeys the laws, such as the one in {os.path.basename(files[0])}')

if __name__ == '__main__':
    base, *names = sys.argv[1:]; bad = 0; file = f'{base}/antt/src/Stated.antt'
    if names[:1] == ['write']: open(file, 'w').write(Tree(base, names[1:]).text); sys.exit()
    tree = Tree(base, names)
    if not os.path.exists(file) or open(file).read() != tree.text: print('  Stated.antt is not what properties/stated.py writes now: run ./make.sh trees'); bad = 1
    for n in names:
        if n not in tree.theorems: print(f'  {n}: NO THEOREM in Proved'); bad = 1; continue
        if tree.conditions[n]: print(f'  {n}: CONDITIONAL: {"; ".join(tree.conditions[n])}')
        if 'for an order that obeys the laws' in tree.conditions[n] and (w := lawful(tree, n)): print(f'  {n}: {w}'); bad = 1
    codes.library_file(base); sys.exit(bad)
