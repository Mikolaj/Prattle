#!/usr/bin/env python3
"""Prints DIR/antt/src/Mono.antt, and Own.antt if the program has data types
without a code: the types, their codes, shapes, relations and laws.

usage: checked/shapes.py DIR

start.sh runs it. Own.antt has parameters: the program, and `Vars`, `VarRs`
for type variables; Mono.antt is for functions without type variables.

Nothing here is trusted: if a shape is wrong, the laws refuse it, or the
clause of a function that uses it has `unfinished`.
"""
import os, shutil, sys
from codes import OPEN, Types, imports, library_file, word

base = sys.argv[1]; src = f'{base}/antt/src'; kit = os.path.dirname(os.path.abspath(__file__))
T = Types(base); own = T.own; n = len(own)
for what, words in (('constructors', {(x[1], c[0]): T.con_name(x[1], c[0]) for x in own if not T.is_class(x[1]) for c in T.data[x[1]][1:]}), ('types', {('', x): T.label(x) for x in own})):
    # AnTT would refuse the file, but name only one of them; constructors of two
    # types may have the same name
    for (t, _), w in words.items():
        if len(same := [k[1] if t else k[1][1].split(':')[-1] for k in words if k[0] == t and words[k] == w]) > 1: sys.exit(f'STOP: the {what} {" and ".join(same)} of the program would have the same name in AnTT, {w}: give one of them another name')

def num(k, last=None):
    """a pattern: k, or k successors of the variable `last`"""
    s = 'zero' if last is None else last
    for _ in range(k): s = f'(suc {s})'
    return s

if not own:
    shutil.copy(f'{kit}/tree/Mono.antt', src)
    if os.path.exists(f'{src}/Own.antt'): os.remove(f'{src}/Own.antt')
    library_file(base); print('own types: none'); sys.exit()

from rec import Rec
# what is needed in addition for types that contain themselves or each other:
# rec.py
groups = [Rec(T, g) for g in dict.fromkeys(T.recursive[it] for it in own if it in T.recursive)]
recs = {it: r for r in groups for it in r.its}
o, done_ = [], set()
for name in dict.fromkeys(x[1] for x in own):
    ps = [word(p.split('.')[0]).upper() + "'" for p in T.data[name][0]]
    # a dictionary is a tuple of its superclasses and methods
    if T.is_class(name): continue
    if name == OPEN or name.split(':')[-1] in T.given and not any(name == it[1] for it in recs): continue
    r = next((r for r in groups if name in [it[1] for it in r.its]), None)
    if r: o += r.data(ps) if r.its[0][1] == name else []; continue
    o.append(f'pub data {T.data_name(name)}{"".join(f" ({p} : Type 0)" for p in ps)} : Type 0 where')
    for con, fields in T.constructors(('own', name, tuple(('param', p) for p in ps))):
        o.append(f'  {T.con_name(name, con)} : ' + ' → '.join([T.el(f) for f in fields] + [' '.join([T.data_name(name)] + ps)]))
    o.append('')
o.append('-- ---- their codes\n')
for i, it in enumerate(own): o += [f'abbrev pub {T.label(it)}_ty : Ty', f'{T.label(it)}_ty = any {i}']
for x in groups: o += [] if x.inside else [''] + [l[2:] for l in x.tests()]
o += ['', 'unsome {ℓ} : {X : Type ℓ} {x y : X} → some x ≡ some y → x ≡ y', 'unsome is = cc', '',
      '-- `Vars` says what the type variables of a function stand for; the code of its i-th is `any` with the number of types above added to i',
      'mod _ (Vars : ℕ → Type 0) where', '  abbrev pub OwnAs : ℕ → Type 0']
o += [f'  OwnAs {num(i)} = {T.el(it, top=True)}' for i, it in enumerate(own)] + [f'  OwnAs {num(n, "i")} = Vars i', '']
o.append('  -- the shapes: the fields of a constructor are listed the last one first')
for i, it in enumerate(own):
    l, cons, name = T.label(it), T.constructors(it), it[1]; m = len(cons)
    o += [f'  abbrev pub {l}_fields : ℕ → List Ty']
    o += [f'  {l}_fields {num(k)} = ' + ''.join(T.show(f) + ' ∷ ' for f in reversed(fs)) + '[]' for k, (_, fs) in enumerate(cons)]
    # Open.antt defines how a list of this kind is taken apart and put together
    if name == OPEN:
        o += [f'  {l}_fields {num(m, "_")} = []', '', f'  abbrev pub {l}_make : (k : ℕ) → Fields OwnAs ({l}_fields k) → Option (OwnAs {i})', f'  {l}_make zero xs = some (said ended)', f'  {l}_make (suc zero) xs = some (open-kept xs.1.0 xs.0)',
              f'  {l}_make (suc (suc _)) xs = none', '', f'  abbrev pub {l}_shape : Shape OwnAs (OwnAs {i})', f'  {l}_shape = record {{', f'      fields = {l}_fields;', f'      cases = λ x go. elim (open-seen x) [ none ↦ go 0 tt | some c ↦ go 1 (c.1, (c.0, tt)) ];', f'      make = {l}_make;', '      test = some (λ _. true) }', '']
        continue
    o += [f'  {l}_fields {num(m, "_")} = []', '', f'  abbrev pub {l}_make : (k : ℕ) → Fields OwnAs ({l}_fields k) → Option (OwnAs {i})']
    R = recs.get(it); to_, of_ = (R.to, R.of) if R else (lambda f, x: x, lambda f, x: x)
    place = lambda j, c: 'xs' + '.1' * (c - 1 - j) + '.0'
    for k, (c, fs) in enumerate(cons):
        made = T.built(name, c, [to_(fs[j], place(j, len(fs))) for j in range(len(fs))])
        o.append(f'  {l}_make {num(k)} xs = some ' + (f'({made})' if fs else made))
    arms = []
    for k, (c, fs) in enumerate(cons):
        vs, t = [f'x{j}' for j in range(len(fs))], 'tt'
        for v, f in zip(vs, fs): t = f'({of_(f, v)}, {t})'
        arms.append(f'{T.built(name, c, vs)} ↦ go {k} {t}')
    # by its parts, so that a dictionary that is not known does not block the
    # run
    if T.is_class(name):
        t = 'tt'
        for j in range(len(cons[0][1])): t = f'(x.{j}, {t})'
    by_case = f'go 0 {t}' if T.is_class(name) else f'elim x [ {" | ".join(arms)} ]'
    o += [f'  {l}_make {num(m, "_")} xs = none', ''] + (R.tests() if R and R.inside and R.its[0] == it else []) + [f'  abbrev pub {l}_shape : Shape OwnAs (OwnAs {i})', f'  {l}_shape = record {{', f'      fields = {l}_fields;',
          f'      cases = λ x go. {by_case};', f'      make = {l}_make;', f'      test = {f"some {l}_within" if R else "none"} }}', '']
o += ['  abbrev pub own_shape : (i : ℕ) → Option (Shape OwnAs (OwnAs i))'] + [f'  own_shape {num(i)} = some {T.label(it)}_shape' for i, it in enumerate(own)]
o += [f'  own_shape {num(n, "_")} = none', '', '  -- ---- the relation of each type, from its shape, over the relations of the types before it', '',
      '  mod _ {Name : Type 0} (program : Name → Expr Name) (names : Names Name) (VarRs : (i : ℕ) → Rel program (Vars i)) where']
def open_relation(i, it):
    """For a list that may be infinite: its relation, and the proof that it is
    the one of its shape, by Endless.antt.
    """
    l, a = T.label(it), T.show(it[2][0]); R = f'(rel program names OwnAs own_shape below{i} {a})'; S = f'ShapeV program names OwnAs own_shape OwnRs {l}_shape x'
    return [f'    abbrev {l}_rel : Rel program (OwnAs {i})', f'    {l}_rel = open_rel program {R}', ''], [
        f'    {l}-undo : (k : ℕ) (xs : Fields OwnAs ({l}_fields k)) (x : OwnAs {i}) → {l}_make k xs ≡ some x → {{X : Type 0}} (go : (k : ℕ) → Fields OwnAs ({l}_fields k) → X) → {l}_shape.cases x go ≡ go k xs',
        '    unfolding open-seen', f'    {l}-undo zero xs x made go = subst (λ y. {l}_shape.cases y go ≡ go 0 xs) (unsome made) refl',
        f'    {l}-undo (suc zero) xs x made go = subst (λ y. {l}_shape.cases y go ≡ go 1 xs) (unsome made) (rw (seen-kept xs.1.0 xs.0) refl)', f'    {l}-undo (suc (suc _)) xs x made go = absurd cc', '',
        f'    {l}-out : (x : OwnAs {i}) (c : Stack Name → State Name) → open_R program {R} x c → Settles program c ({S})',
        f'    {l}-out x c it = elim (open-out program {R} x c it) [', f'        inl (e, h) ↦ improve (λ v is. (0, tt, ap some (sym e), ∅, is, refl)) h',
        f'      | inr (y, o, e, h) ↦ improve (λ v (t, ts, is, of_y, rest). (1, (o, (y, tt)), ap some e, ∅ ▹ t ▹ ts, is, (∅ ▹ t, ts, refl, (∅, t, refl, refl, of_y), rest))) h ]', '',
        f'    {l}-into : (x : OwnAs {i}) (c : Stack Name → State Name) → Settles program c ({S}) → open_R program {R} x c', f'    {l}-into x c it = at_ it.good.0 it.good.1 it.good.2 it.good.3 it.good.4 it.good.5', '      where',
        f'        at_ : (k : ℕ) (xs : Fields OwnAs ({l}_fields k)) → {l}_make k xs ≡ some x → (env : Env Name) → it.value ≡ built k env → FieldsR program names OwnAs own_shape OwnRs ({l}_fields k) xs env → open_R program {R} x c',
        f'        at_ zero xs made env is nil = subst (λ y. open_R program {R} y c) (unsome made) (record {{ turns = it.turns; value = it.value; there = it.there; good = is ∙ ap (built 0) nil }})',
        f'        at_ (suc zero) xs made env is (r, ts, e, (r0, t, e0, nil, of_x), rest) = subst (λ y. open_R program {R} y c) (unsome made) (kept-into program {R} xs.1.0 xs.0 c',
        '            (record { turns = it.turns; value = it.value; there = it.there; good = (t, ts, cc, of_x, rest) }))', '        at_ (suc (suc _)) xs made env is _ = absurd cc', '']
def by_fields(i, it):
    """The relation of a type that does not contain itself, or of a dictionary,
    given for each field. By computing it is the same whatever the type
    variables stand for, so what is proved of `Either Bool a`, or of a type
    beside a type variable, can be used for the one at given types. Also the
    proof that this is what its shape says.
    """
    l, cons = T.label(it), T.constructors(it); at = f'program names OwnAs own_shape below{i}'; class_ = T.is_class(it[1])
    env = lambda k: '∅' + ''.join(f' ▹ t{j}' for j in range(k))
    def out(k): return 'refl' if k == 0 else f'(({env(k - 1)}), t{k - 1}, refl, {out(k - 1)}, a{k - 1})'
    def pat(k): return 'e' if k == 0 else f'(r{k - 1}, t{k - 1}, e{k - 1}, {pat(k - 1)}, a{k - 1})'
    def same(k): return 'e' if k == 0 else f'(e{k - 1} ∙ ap (λ r. r ▹ t{k - 1}) {same(k - 1)})'
    # a dictionary is not taken apart, so that one that is not known does not
    # block the run
    of_x = lambda j: f'x.{j}' if class_ else f'x{j}'
    whole = lambda c, m: 'x' if class_ else (lambda b: f'({b})' if m else b)(T.built(it[1], c, [of_x(j) for j in range(m)]))
    goods, outs, intos = [], [], []
    for k, (c, fs) in enumerate(cons):
        m = len(fs); js = range(m); xs = 'tt'
        for j in js: xs = f'({of_x(j)}, {xs})'
        good = ' × '.join([f'(t{j} : Thunk Name)' for j in js] + [f'(v ≡ built {k} ({env(m)}))'] + [f'(rel {at} {T.show(f)}).is {of_x(j)} (of program t{j})' for j, f in enumerate(fs)])
        ts, as_ = ''.join(f't{j}, ' for j in js), ''.join(f', a{j}' for j in js); given = f'({ts}is{as_})' if m else 'is'
        goods.append(f'    {l}_good {whole(c, m)} v = {good}')
        outs.append(f'    {l}_out {whole(c, m)} v {given} = ({k}, {xs}, refl, ({env(m)}), is, {out(m)})')
        got = f'is ∙ ap (built {k}) {same(m)}'
        intos.append(f'    {l}_into x v ({num(k)}, xs, made, env, is, {pat(m)}) = subst (λ y. {l}_good y v) (unsome made) ({f"{ts}{got}{as_}" if m else got})')
    return [f'    abbrev {l}_good : OwnAs {i} → Value Name → Type 0', *goods, '',
            f'    abbrev {l}_rel : Rel program (OwnAs {i})', f"    {l}_rel = data' program {l}_good", '',
            f'    {l}_out : (x : OwnAs {i}) (v : Value Name) → {l}_good x v → ShapeV {at} {l}_shape x v', *outs, '',
            f'    {l}_into : (x : OwnAs {i}) (v : Value Name) → ShapeV {at} {l}_shape x v → {l}_good x v', *intos,
            f'    {l}_into x v ({num(len(cons), "k")}, xs, made, _, _, _) = absurd cc', '']
for i in range(n + 1):
    # this is done with the first type of its group
    if i < n and own[i] in recs and recs[own[i]].at != i: continue
    r = 'OwnRs' if i == n else f'below{i}'
    o += [f'    abbrev {"pub " if i == n else ""}{r} : (i : ℕ) → Rel program (OwnAs i)'] + [f'    {r} {num(j)} = {T.label(own[j])}_rel' for j in range(i)]
    o += [f'    {r} {num(n, "i")} = VarRs i'] + ([f'    {r} _ = record {{ is = λ x c. ⊥; back = λ n x c it. it }}'] if i < n else []) + ['']
    if i < n and own[i] in recs: o += recs[own[i]].relation()
    elif i < n: o += open_relation(i, own[i])[0] if own[i][1] == OPEN else by_fields(i, own[i])
for x in groups: o += x.lemmas()
for i, it in enumerate(own): o += open_relation(i, it)[1] if it[1] == OPEN else []
o += ['    pub own_laws : (i : ℕ) (s : Shape OwnAs (OwnAs i)) → own_shape i ≡ some s → Law program names OwnAs own_shape OwnRs i s']
for i, it in enumerate(own):
    l, m = T.label(it), len(T.constructors(it)); s = f'{l}_shape'
    if it in recs: o += recs[it].law(i, it); continue
    if it[1] == OPEN: o += [f'    own_laws {num(i)} s is = subst (Law program names OwnAs own_shape OwnRs {i}) (unsome {{X = Shape OwnAs (OwnAs {i})}} {{x = {s}}} {{y = s}} is) (record {{ undo = {l}-undo; out = {l}-out; into = {l}-into;',
                            f'        tested = λ t is x c it. subst (λ f. f x ≡ true) (unsome is) refl }})']; continue
    o += [f'    own_laws {num(i)} s is = subst (Law program names OwnAs own_shape OwnRs {i}) (unsome {{X = Shape OwnAs (OwnAs {i})}} {{x = {s}}} {{y = s}} is)',
          f'        (shape-law program names OwnAs own_shape OwnRs below{i} {i} {s} undo up down (λ x c it. improve ({l}_out x) it) (λ x c it. improve ({l}_into x) it) refl)', '      where',
          f'        undo : (k : ℕ) (xs : Fields OwnAs ({l}_fields k)) (x : OwnAs {i}) → {l}_make k xs ≡ some x',
          f'            → (X : Type 0) (go : (k : ℕ) → Fields OwnAs ({l}_fields k) → X) → {s}.cases x go ≡ go k xs']
    o += [f'        undo {num(k)} xs x made X go = subst (λ y. {s}.cases y go ≡ go {k} xs) (unsome made) refl' for k in range(m)] + [f'        undo {num(m, "_")} xs x made X go = absurd cc']
    for way, a, b in (('up', f'below{i}', 'OwnRs'), ('down', 'OwnRs', f'below{i}')):
        o += [f'        {way} : (k : ℕ) (xs : Fields OwnAs ({l}_fields k)) (env : Env Name)',
              f'            → FieldsR program names OwnAs own_shape {a} ({l}_fields k) xs env → FieldsR program names OwnAs own_shape {b} ({l}_fields k) xs env']
        o += [f'        {way} {num(k)} xs env it = it' for k in range(m)] + [f'        {way} {num(m, "_")} xs env it = it']
o += [f'    own_laws {num(n, "_")} s is = absurd cc']
open(f'{src}/Own.antt', 'w').write(imports('-- Written by shapes.py from the types that GHC gave: the data types of the program, and how each is taken apart and made. Not trusted.', [*T.places().items(),
    ('Deep.Open', ['OpenList', 'said', 'ended', 'open-kept', 'open-seen', 'seen-kept']), ('Deep.Endless', ['kept-into', 'open-out', 'open_R', 'open_rel']), ('std.Logic', ['inl', 'inr']),
    ('Deep.Core', ['Expr']), ('Deep.Kit', ['shape-law', 'improve', 'both_true']), ('Deep.Int64', ['fits_int']), ('Deep.Machine', ['Env', 'State', 'Stack', 'Thunk', 'Value', 'built', 'steps', '∅', '◌▹◌']), ('Deep.Outcome', ['Outcome']),
    ('Deep.Related', ['FieldsR', 'Law', 'ShapeV', 'rel']), ('Deep.Rules', ['Rel', "data'", 'Settles', 'settles-back', "ListV'", 'MaybeV', 'of']), ('Deep.Texts', ['Names']),
    ('Deep.Types', ['Fields', 'Shape', 'Ty', 'any', 'bool', 'both', 'box', 'byte', 'char', 'int', 'later', 'list', 'maybe', 'nat', 'pure', 'to', 'unit', 'whole', 'word16', 'word32', 'word64', '◌⇒◌']),
    ('Prim.Native.Nat', ['suc', 'zero', 'ℕ', '◌+◌']), ('RattleIntegers.Integer', ['ℤ']), ('native.Bool', ['ltb']), ('std.Bool', ['Bool', 'true', '◌&&◌']), ('std.List', ['List', '[]', '◌∷◌']),
    ('std.Option', ['Option', 'none', 'some']), ('std.Path', ['ap', 'refl', 'subst', 'sym', '◌∙◌', '◌≡◌'])], o))
open(f'{src}/Mono.antt', 'w').write('''-- Written by shapes.py: what the modules of the kit take as parameters, for functions without a type variable. The types are in Own.antt.

pub from Deep.Named use names
from Deep.Own use OwnAs, OwnRs, own_laws, own_shape
from Deep.Program use program
from Deep.Related use Law
from Deep.Rules use Rel
from Deep.Types use Shape
from Prim.Native.Nat use ℕ
from std.Option use Option, some
from std.Path use ◌≡◌

abbrev NoVars : ℕ → Type 0
NoVars _ = Unit {0}

abbrev NoRs : (i : ℕ) → Rel program (NoVars i)
NoRs i = record { is = λ x c. ⊥; back = λ n x c it. it }

abbrev pub As : ℕ → Type 0
As = OwnAs NoVars

abbrev pub shape : (i : ℕ) → Option (Shape As (As i))
shape = own_shape NoVars

abbrev pub Rs : (i : ℕ) → Rel program (As i)
Rs = OwnRs NoVars program names NoRs

pub laws : (i : ℕ) (s : Shape As (As i)) → shape i ≡ some s → Law program names As shape Rs i s
laws = own_laws NoVars program names NoRs
''')
# compare.sh reads it
sys.stdout = type('Both', (), {'write': lambda _, s, to=sys.stdout, f=open(f'{base}/out/types', 'w'): (to.write(s), f.write(s), f.flush()), 'flush': lambda _: None})()
for it in own:
    print(f'own type {T.label(it)}_ty, {T.el(it, top=True)} in AnTT: ' + ' | '.join(' '.join(['tuple' if T.is_class(it[1]) else T.con_name(it[1], c)] + [T.show(f) for f in fs]) for c, fs in T.constructors(it)))
    if it in recs and recs[it].its[0] == it: print(*recs[it].notes(), sep='\n', end='\n' if recs[it].notes() else '')
    if T.depth(it) > 3 and T.bounded(it): print(f'note: {T.label(it)}_ty is nested more than three deep: `fine` does not check an `Int` or `Word8` below that')
