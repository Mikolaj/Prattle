"""The parts of Own.antt for data types that contain themselves or each other,
directly or under lists, `Maybe` and pairs. Used by shapes.py; nothing here
is trusted.

The types that contain each other are one group (`Types.recursive`): they are
declared together, with one relation for each, by recursion on the terms of
all of them.

AnTT does not support a type that contains itself inside another type, so
`Call Name [Expr]` becomes `call : ℕ → ExprList → Expr` beside a copy
`ExprList` of the list type; `of_exprList` and `to_exprList` convert between
the copy and the list. The shape uses the list, so the rest of the kit does
not depend on the copies.

The relation is by recursion on the AnTT term, which is finite: the fields of
a constructor are related if the smaller terms are.
"""
from codes import Refused, WIDE

NUM = lambda k, last=None: ('zero' if last is None else last) if k == 0 else f'(suc {NUM(k - 1, last)})'
AND = lambda xs: ' && ('.join(xs + ['true']) + ')' * len(xs)
ALL = lambda xs: ''.join(f'both_true ({x}) (' for x in xs) + 'refl' + ')' * len(xs)
C = 'Stack Name → State Name'
ENV = 'program names OwnAs own_shape'

class Rec:
    def __init__(self, T, group):
        self.T, self.its, first = T, group, group[0][1]
        params = tuple(('param', p) for p in T.data[first][0])
        self.pits = [('own', it[1], params) for it in group]
        self.pcons, self.cons = [T.constructors(p) for p in self.pits], [T.constructors(it) for it in group]
        self.ls = [T.label(it) for it in group]; self.at = T.own.index(group[0])
        # at a type variable of a function: its tests then take `Vars` first
        self.inside = any('Vars' in T.el(it) for it in group)
        # a code with the type inside it -> the name of its copy
        self.named, self.pnamed, self.copies = {}, {}, []
        for ps, cs in zip(self.pcons, self.cons):
            for (_, a), (_, b) in zip(ps, cs):
                for x, y in zip(a, b): self.walk(x, y)
        self.els, self.args = [T.el(it, top=True) for it in group], ''.join(' ' + T.el(a) for a in group[0][2])

    def members(self): return list(zip(self.its, self.ls, self.els, self.cons))
    def label(self, c): return self.ls[self.its.index(c)]

    def walk(self, p, c):
        within = [x for x in self.pits if self.T.has(p, x)]
        if p in self.pits or not within: return
        if p[0] not in ('list', 'maybe', 'both'): raise Refused(f'{within[0][1]} contains itself under {p[0]}')
        for x, y in zip(p[1:], c[1:]): self.walk(x, y)
        if p in self.pnamed: return
        n = self.T.data_name(within[0][1]).rstrip('_') + {'list': 'List', 'maybe': 'Maybe', 'both': 'Pair'}[p[0]]; k = sum(x.startswith(n) for x in self.pnamed.values())
        self.pnamed[p] = self.named[c] = n + (str(k + 1) if k else ''); self.copies.append((p, c, self.named[c]))

    low = staticmethod(lambda n: n[0].lower() + n[1:])
    def to(self, c, x): return f'(to_{self.low(self.named[c])} {x})' if c in self.named else x
    def of(self, c, x): return f'(of_{self.low(self.named[c])} {x})' if c in self.named else x
    def con(self, it, c, fs): return self.T.built(it[1], c, [f'x{j}' for j in range(len(fs))])
    def by_kind(self, c, n):
        """The constructors of a copy: the pattern, the same pattern in the
        kit's type, its fields as (code, variable), its place.
        """
        w = self.low(n)
        return {'list': [(f'{w}_nil', '[]', [], 0), (f'({w}_cons x xs)', '(x ∷ xs)', [(c[1], 'x'), (c, 'xs')], 1)], 'maybe': [(f'{w}_none', 'none', [], 0), (f'({w}_some x)', '(some x)', [(c[1], 'x')], 1)],
                'both': [(f'({w}_pair x y)', '(x, y)', [(c[1], 'x'), (c[-1], 'y')], 0)]}[c[0]]

    def data(self, ps):
        """The types, and the conversions between a copy and the original."""
        T, tail, named = self.T, ''.join(' ' + p for p in ps), self.pnamed; first = self.its[0][1]
        head, imp = ''.join(f' ({p} : Type 0)' for p in ps), ''.join(f'{{{p} : Type 0}} → ' for p in ps); ren = dict(zip(T.data[first][0], ps))
        def go(c): return ('param', ren[c[1]]) if c[:1] == ('param',) else tuple(go(x) if isinstance(x, tuple) else x for x in c)
        def el(c):
            n = T.data_name(c[1]) if c in self.pits else named.get(c)
            return T.el(go(c)) if not n else f'({n}{tail})' if ps else n
        given = [it[1].split(':')[-1] in T.given for it in self.its]
        if any(given):
            if not all(given) or self.copies: raise Refused(f'{first}: of the types that contain each other, either all have to be types of AnTT, without lists of them, or none')
            return []
        many = len(self.its) > 1 or self.copies; ind = '  ' if many else ''; o = ['mutual'] if many else []
        for (_, name, _), cons in zip(self.its, self.pcons):
            D = T.data_name(name)
            o += [f'{ind}pub data {D}{head} : Type 0 where'] + [f'{ind}  {T.con_name(name, con)} : ' + ' → '.join([el(f) for f in fs] + [D + tail]) for con, fs in cons]
        for p, _, n in self.copies:
            o += [f'  pub data {n}{head} : Type 0 where'] + [f"    {pat.strip('()').split()[0]} : " + ' → '.join([el(c) for c, _ in fs] + [n + tail]) for pat, _, fs, _ in self.by_kind(p, n)]
        o.append('')
        for p, _, n in self.copies:
            w, kt = self.low(n), T.el(go(p), top=True); arg = f'({kt})' if p[0] == 'both' else kt
            put = lambda way, f, x: f'({way}_{self.low(named[f])} {x})' if f in named else x
            o += [f'abbrev pub of_{w} : {imp}{n}{tail} → {kt}']; rows = self.by_kind(p, n)
            def kits(fs): x = [put('of', f, v) for f, v in fs]; return {'list': ' ∷ ', 'both': ', '}[p[0]].join(x) if p[0] != 'maybe' else 'some ' + x[0]
            o += [f'of_{w} {a} = ' + (b if not fs else f'({kits(fs)})') for a, b, fs, _ in rows] + ['', f'abbrev pub to_{w} : {imp}{arg} → {n}{tail}']
            o += [f'to_{w} {b} = ' + ' '.join([a.strip('()').split()[0]] + [put('to', f, v) for f, v in fs]) for a, b, fs, _ in rows]
            o += ['', f'pub {w}-same : {imp}(xs : {kt}) → of_{w} (to_{w} xs) ≡ xs']
            for a, b, fs, _ in rows:
                eqs = ', '.join(f'{self.low(named[f])}-same {v}' for f, v in fs if f in named); o.append(f'{w}-same {b} = ' + (f'rw ({eqs}) refl' if eqs else 'refl'))
            o += ['', f'pub {w}-back : {imp}(xs : {n}{tail}) → to_{w} (of_{w} xs) ≡ xs']
            for a, b, fs, _ in rows:
                eqs = ', '.join(f'{self.low(named[f])}-back {v}' for f, v in fs if f in named); o.append(f'{w}-back {a} = ' + (f'rw ({eqs}) refl' if eqs else 'refl'))
            o.append('')
        return o

    # ---- for an instance: `_R` relates a term to a computation, `_V` relates a
    # copy to a value

    def V(self, c): return self.low(self.named[c]) + ('' if sum(x[1] == self.its[0][1] for x in self.T.own) == 1 else self.ls[0])
    def rl(self, c, x, k, below):
        if c in self.its: return f'{self.label(c)}_R {x} ({k})'
        return f'Settles program ({k}) ({self.V(c)}_V {x})' if c in self.named else f'(rel {ENV} {below} {self.T.show(c)}).is {x} ({k})'
    def fields(self, fs, j, env, below):
        if j < 0: return f'({env} ≡ ∅)'
        return f"((r{j} : Env Name) × (t{j} : Thunk Name) × ({env} ≡ r{j} ▹ t{j}) × {self.fields(fs, j - 1, f'r{j}', below)} × {self.rl(fs[j], f'x{j}', f'of program t{j}', below)})"

    def relation(self):
        """the relations of all types of the group"""
        below = f'below{self.at}'; o = ['    -- by recursion on the term: `_R` of its parts is that of smaller terms', '    abbrev mutual']
        for it, l, el, cons in self.members():
            o.append(f'      {l}_R : {el} → ({C}) → Type 0')
            for k, (c, fs) in enumerate(cons):
                o.append(f"      {l}_R ({self.con(it, c, fs)}) c = Settles program c λ v. (env : Env Name) × (v ≡ built {k} env) × {self.fields(fs, len(fs) - 1, 'env', below)}")
        for _, c, m in self.copies:
            o.append(f'      {self.V(c)}_V : {m}{self.args} → Value Name → Type 0')
            for a, _, fs, k in self.by_kind(c, m):
                ts = [f't{j}' for j in range(len(fs))]
                o.append(f'      {self.V(c)}_V {a} v = ' + ''.join(f'({t} : Thunk Name) × ' for t in ts) + ('(' if fs else '') + f"v ≡ built {k} " + (f"(∅{''.join(' ▹ ' + t for t in ts)}))" if fs else '∅')
                         + ''.join(f" × {self.rl(f, x, f'of program {t}', below)}" for (f, x), t in zip(fs, ts)))
        for i, (it, l, el, cons) in enumerate(self.members(), self.at):
            o += ['', f'    pub {l}-back : (n : ℕ) (x : {el}) (c : {C}) → {l}_R x (λ rest. steps program n (c rest)) → {l}_R x c']
            o += [f'    {l}-back n ({self.con(it, c, fs)}) c it = settles-back program _ n c it' for c, fs in cons]
            o += ['', f'    abbrev {l}_rel : Rel program (OwnAs {i})', f'    {l}_rel = record {{ is = {l}_R; back = {l}-back }}', '']
        return o

    def limit(self, c, x):
        """the bound of a field, as a test"""
        if c in self.its: return f'{self.label(c)}_within {x}'
        if c in self.named: return f'{self.V(c)}_within {x}'
        return {'int': f'fits_int {x}', 'byte': f'ltb {x} 256', 'char': f'ltb {x} 1114112', **{w: f'ltb {x} {n}' for w, n in WIDE.items()}}.get((c[1] if c[0] == 'box' else c)[0], 'true')
    def in_limit(self, c, x, h):
        """the proof of that test from the relation h"""
        if c in self.its: return f'{self.label(c)}-within {x} _ {h}'
        if c in self.named: return f'{self.V(c)}-within {x} _ {h}.good'
        h = f'{h}.good.2' if c[0] == 'box' else h
        return {'int': f'{h}.good.1', 'byte': f'(let low = {h}.good.1 in grind)', 'char': f'(let low = {h}.good.1 in grind)', **{w: f'(let low = {h}.good.1 in grind)' for w in WIDE}}.get((c[1] if c[0] == 'box' else c)[0], 'refl')
    def tests(self):
        o = ['  -- whether each number and character that is a field of it is within its bounds; it says nothing of one that is inside another type, as in a list', '  unfoldable mutual']
        for it, l, el, cons in self.members():
            o += [f'    pub {l}_within : {el} → Bool'] + [f'    {l}_within ({self.con(it, c, fs)}) = ' + AND([self.limit(f, f'x{j}') for j, f in enumerate(fs)]) for c, fs in cons]
        for _, c, m in self.copies:
            o += [f'    pub {self.V(c)}_within : {m}{self.args} → Bool'] + [f'    {self.V(c)}_within {a} = ' + AND([self.limit(f, x) for f, x in fs]) for a, _, fs, _ in self.by_kind(c, m)]
        count = lambda c, x: [f'{self.label(c)}_nodes {x}'] if c in self.its else [f'{self.V(c)}_nodes {x}'] if c in self.named else []; add = lambda xs: ' + '.join(['1'] + xs)
        o += ['', '  -- how many constructors are in it: for `size`, since each part has fewer', '  unfoldable mutual']
        for it, l, el, cons in self.members():
            o += [f'    pub {l}_nodes : {el} → ℕ'] + [f'    {l}_nodes ({self.con(it, c, fs)}) = ' + add([y for j, f in enumerate(fs) for y in count(f, f'x{j}')]) for c, fs in cons]
        for _, c, m in self.copies:
            o += [f'    pub {self.V(c)}_nodes : {m}{self.args} → ℕ'] + [f'    {self.V(c)}_nodes {a} = ' + add([y for f, x in fs for y in count(f, x)]) for a, _, fs, _ in self.by_kind(c, m)]
        return o + ['']

    def lemmas(self):
        """the proofs that the relations are those that the shapes give, for all
        types of the group
        """
        n = []; R = lambda c: f'(rel {ENV} OwnRs {self.T.show(c)})'
        same = lambda c, h: h; out = lambda c, h: f'(improve ({self.V(c)}-out _) {h})' if c in self.named else h; in_ = lambda c, h: f'(improve ({self.V(c)}-in _) {h})' if c in self.named else h
        # the end has a name that no constructor of a program gets; `nil`, for
        # example, is the name for `Nil`
        def tree(fs, j, f): return 'no-more' if j < 0 else f'(r{j}, t{j}, e{j}, {tree(fs, j - 1, f)}, {f(fs[j], f"h{j}")})'
        def tup(fs):
            t = 'tt'
            for j, f in enumerate(fs): t = f'({self.of(f, f"x{j}")}, {t})'
            return t
        good = lambda c, x: {'list': f"ListV' program {R(c[1])} {x} v", 'maybe': f'MaybeV program {R(c[1])} {x} v',
                             'both': f'(s : Thunk Name) × (t : Thunk Name) × (v ≡ built 0 (∅ ▹ s ▹ t)) × {R(c[1])}.is {x}.0 (of program s) × {R(c[-1])}.is {x}.1 (of program t)'}[c[0]]
        def arms(c, m, way, f, side):
            rows = []
            for row in self.by_kind(c, m):
                ts, hs = [f't{j}' for j in range(len(row[2]))], [f'h{j}' for j in range(len(row[2]))]
                rows.append(f'    {self.V(c)}-{way} {row[side]} v ' + ('is = is' if not ts else f"({', '.join(ts + ['is'] + hs)}) = ({', '.join(ts + ['is'] + [f(g, h) for (g, _), h in zip(row[2], hs)])})"))
            return rows
        # the lemmas for a copy that is a list call themselves on its rest:
        # `out` and `in_` for the code of the list are that call
        for _, c, m in self.copies:
            w = self.V(c); of = f'(of_{self.low(m)} x)'
            n += [f'    {w}-out : (x : {m}{self.args}) (v : Value Name) → {w}_V x v → {good(c, of)}'] + arms(c, m, 'out', out, 0)
            n += ['', f'    {w}-in : (x : {self.T.el(c, top=True)}) (v : Value Name) → {good(c, "x")} → {w}_V (to_{self.low(m)} x) v'] + arms(c, m, 'in', in_, 1) + ['']
        n += ['    mutual', '      unfolding ' + ' '.join([f'{l}_within' for l in self.ls] + [f'{self.V(c)}_within' for _, c, _ in self.copies])]
        for it, l, el, cons in self.members():
            n += [f'      {l}-within : (x : {el}) (c : {C}) → {l}_R x c → {l}_within x ≡ true']
            n += [f'      {l}-within ({self.con(it, c, fs)}) c it = ' + (f'let (env, _, {tree(fs, len(fs) - 1, same)}) = it.good in ' if fs else '') + ALL([self.in_limit(f, f'x{j}', f'h{j}') for j, f in enumerate(fs)]) for c, fs in cons]
        for _, c, m in self.copies:
            w = self.V(c); n += [f'      {w}-within : (x : {m}{self.args}) (v : Value Name) → {w}_V x v → {w}_within x ≡ true']
            for a, _, fs, _ in self.by_kind(c, m):
                n.append(f'      {w}-within {a} v ' + ('it = refl' if not fs else f"({'_, ' * len(fs)}_, {', '.join(f'h{j}' for j in range(len(fs)))}) = " + ALL([self.in_limit(f, x, f'h{j}') for j, (f, x) in enumerate(fs)])))
        again = lambda fs: ', '.join(f'{self.low(self.named[f])}-back x{j}' for j, f in enumerate(fs) if f in self.named)
        for it, l, el, cons in self.members():
            S = f'(ShapeV {ENV} OwnRs {l}_shape x)'; m = len(cons)
            n += ['', f'    {l}-out : (x : {el}) (c : {C}) → {l}_R x c → Settles program c {S}']
            n += [f'    {l}-out ({self.con(it, c, fs)}) c it = improve (λ v (env, is, {tree(fs, len(fs) - 1, same)}). ({k}, {tup(fs)}, {f'rw ({again(fs)}) refl' if again(fs) else 'refl'}, env, is, {tree(fs, len(fs) - 1, out)})) it' for k, (c, fs) in enumerate(cons)]
            n += ['', f'    {l}-into : (x : {el}) (c : {C}) → Settles program c {S} → {l}_R x c', f'    {l}-into x c it = at_ it.good.0 it.good.1 it.good.2 it.good.3 it.good.4 it.good.5', '      where',
                  f'        at_ : (k : ℕ) (xs : Fields OwnAs ({l}_fields k)) → {l}_make k xs ≡ some x → (env : Env Name) → it.value ≡ built k env → FieldsR {ENV} OwnRs ({l}_fields k) xs env → {l}_R x c']
            n += [f'        at_ {NUM(k)} xs made env is {tree(fs, len(fs) - 1, same)} = subst (λ y. {l}_R y c) (unsome made)\n            (record {{ turns = it.turns; value = it.value; there = it.there; good = (env, is, {tree(fs, len(fs) - 1, in_)}) }})' for k, (_, fs) in enumerate(cons)]
            n += [f'        at_ {NUM(m, "_")} xs made env is _ = absurd cc', '']
            n += [f'    {l}-undo : (k : ℕ) (xs : Fields OwnAs ({l}_fields k)) (x : {el}) → {l}_make k xs ≡ some x', f'        → {{X : Type 0}} (go : (k : ℕ) → Fields OwnAs ({l}_fields k) → X) → {l}_shape.cases x go ≡ go k xs']
            for k, (_, fs) in enumerate(cons):
                eqs = ', '.join(f'{self.low(self.named[f])}-same ' + 'xs' + '.1' * (len(fs) - 1 - j) + '.0' for j, f in enumerate(fs) if f in self.named)
                n.append(f'    {l}-undo {NUM(k)} xs x made go = subst (λ y. {l}_shape.cases y go ≡ go {k} xs) (unsome made) ' + (f'(rw ({eqs}) refl)' if eqs else 'refl'))
            n += [f'    {l}-undo {NUM(m, "_")} xs x made go = absurd cc', '']
        return n

    def law(self, i, it):
        "the clause of `own_laws`"
        l = self.label(it); s = f'{l}_shape'
        return [f'    own_laws {NUM(i)} s is = subst (Law {ENV} OwnRs {i}) (unsome {{X = Shape OwnAs (OwnAs {i})}} {{x = {s}}} {{y = s}} is) (record {{', f'        undo = {l}-undo; out = {l}-out; into = {l}-into;',
                f'        tested = λ t is x c it. subst (λ f. f x ≡ true) (unsome is) ({l}-within x c it) }})']

    def names(self):
        """The names that a file about a function on this type usually needs,
        besides the type and its constructors.
        """
        return [f'{l}_nodes' for l in self.ls] + [x for _, c, n in self.copies for x in [n, f'of_{self.low(n)}', f'to_{self.low(n)}', f'{self.V(c)}_nodes'] + [a.strip('()').split()[0] for a, *_ in self.by_kind(c, n)]]

    def notes(self):
        o = [f'  {", ".join(self.ls)} contain each other: declared together'] if len(self.its) > 1 else []
        return o + [f'  {n} stands for {self.T.el(c, top=True)} in it, with of_{self.low(n)} and to_{self.low(n)} between them; {self.V(c)}_nodes counts for `size`' for _, c, n in self.copies]
