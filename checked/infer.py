"""Infers the types at which the Core of a function uses its callees, and the
types of the functions that it passes on, where the types that GHC printed
do not show them: for a library loop that is reached through a method of a
known instance, or for a local function that GHC made polymorphic. Used by
skeleton.py; nothing here is trusted.

The Core has no types, so they are inferred. The Core is run as on the
machine, with arguments of which only the types are known, and a function
without an entry is entered; so each dictionary is known where a method
is selected from it. A callee with an entry gets its signature with new
variables, and the types of these variables are the result.

A type is ['?', n] while it is unknown, else (tag, parts ..). A function is
('fun', a, b), with an additional word if it may have no value (`later`). A
step that needs an unknown type waits. When only such steps are left, a
constructor determines which type it may be of, by its place and the number
of its fields. This is a guess, since a type of the program may have such a
constructor too. The first guesses without a clash are used; AnTT refuses the
file if they are wrong.
"""
from codes import LATER, OPEN, SILENT, Refused, core_of, head_of, passed, tops, variables

class Clash(Exception):
    pass

class Infer:
    def __init__(self, T, name, sig, entered, instances=(), steps=60000):
        """`entered`: whether a name has no entry in the table of NAME, so
        that the run goes into its definition. The run goes into one of
        `instances` only for a method, and `handed` has the instances that it
        meets otherwise.
        """
        self.T, self.name, self.entered, self.instances, self.back = T, name, entered, instances, {}
        # that an entered function has one type is a guess of `instances` in
        # codes.py: if nothing fits, try once more without it
        for self.general in (False, True):
            if self.tries(sig, steps): return
    def tries(self, sig, steps):
        """Runs until the types fit, and returns whether they do."""
        todo, runs = [()], 0
        while todo and runs < 40:
            guess = todo.pop(); self.start(sig, guess, steps); runs += 1
            if not self.why: return True
            # the last guess is changed first
            todo += [(*guess, *[0] * (j - len(guess)), k) for j in range(len(guess), len(self.guessed)) for k in range(self.guessed[j] - 1, 0, -1)]
        # nothing fits: run without a guess
        if runs > 1: self.start(sig, None, steps)
        return not self.why
    def start(self, sig, guess, steps):
        """One run. GUESS has for each guess the number of the type to take from
        those that fit; for later guesses it is the first one. None: nothing
        is guessed.
        """
        self.steps, self.guess, self.guessed = steps, guess, []
        self.to, self.n, self.uses, self.waits, self.core, self.once, self.place, self.passes, self.loose, self.typed, self.itself, self.handed, self.alone = {}, 0, [], [], {}, set(), {}, {}, set(), set(), set(), set(), set()
        try:
            fun = self.fun(sig, lambda c: c)
            self.todo = [((self.text(self.name), None), (), fun)]
            while self.todo:
                while self.todo:
                    self.steps -= 1
                    if self.steps < 0: raise Clash('the run is too long')
                    self.go(*self.todo.pop())
                again, wait = [], []
                for w in self.waits: (wait if self.find(w[0])[0] == '?' else again).append(w)
                self.waits = wait; self.todo = [w[1:] for w in again] or self.forced()
            self.why = None
        except (Clash, Refused, RecursionError) as e: self.why = str(e) or 'no end'

    def forced(self):
        """The steps to do next when each remaining step waits: first, a
        function is entered that is passed on by its name and whose type is
        unknown; then, a constructor determines the type.
        """
        for i, w in enumerate(self.waits):
            u, stack, want = w[1:]
            if u[0] is not None and u[0][0] == 'top' and not stack: del self.waits[i]; return [((self.text(u[0][1]), None), (), want)]
        for i, w in enumerate(self.waits if self.guess is not None else []):
            (e, _), stack, want = w[1:]; n = 0
            if e is None or any(x[0] != 'arg' for x in stack): continue
            while e[0] == 'app': e = e[1]; n += 1
            if e[0] != 'con' or not n + len(stack): continue
            want = self.find(want)
            while want[0] == 'fun': want = self.find(want[2]); n += 1
            fit = self.of_constructor(int(e[1]), n + len(stack))
            if not fit: continue
            k = self.guess[len(self.guessed)] if len(self.guessed) < len(self.guess) else 0
            self.guessed.append(len(fit)); self.unify(want, fit[k]); del self.waits[i]; return [w[1:]]
        return []
    def of_constructor(self, k, n):
        "the types whose K-th constructor has N fields"
        out = {(1, 1): [('maybe', self.new())], (1, 2): [('list', self.new())], (0, 2): [('both', self.new(), self.new())]}.get((k, n), [])
        for name in dict.fromkeys(x[1] for x in self.T.own if not self.T.is_class(x[1]) and x[1] != OPEN):
            cs = self.T.data[name][1:]
            if k < len(cs) and len(cs[k][2]) == n: out = out + [('own', name, *(self.new() for _ in self.T.data[name][0]))]
        return out

    # ---- types
    def new(self): self.n += 1; return ('?', self.n)
    def find(self, t):
        while t[0] == '?' and t in self.to: t = self.to[t]
        return t
    def fun(self, f, var):
        """a function type of codes.py as a type of this module; `var` returns
        the type for a type variable
        """
        t = self.type(f[1], var)
        for a in reversed(f[0]): t = ('fun', self.type(a, var), t)
        return t
    def type(self, c, var):
        if c == SILENT: return self.new()  # nothing is known about it
        if c[0] == 'later': t = self.fun(c[1], var); return (*t[:3], 'later') if c[1][0] else t
        if c[0] == 'pure': return ('fun', self.type(c[1], var), self.type(c[2], var))
        if c[0] == 'var': return var(c)
        # the argument for a type variable of a data type, in `fields`
        if c[0] == 'param': return c[1]
        if c[0] == 'own': return ('own', c[1], *(self.type(a, var) for a in c[2]))
        return (c[0], *(self.type(a, var) for a in c[1:]))
    def unify(self, a, b):
        a, b = self.find(a), self.find(b)
        if a == b: return
        if a[0] == '?' or b[0] == '?':
            if a[0] != '?': a, b = b, a
            if self.inside(a, b): raise Clash('a type inside itself')
            self.to[a] = b; return
        if a[0] != b[0] or a[0] != 'fun' and len(a) != len(b) or a[0] in ('var', 'own') and a[1] != b[1]: raise Clash(f'{a[:2]} is not {b[:2]}')
        for x, y in zip(a[1:], b[1:]):
            if isinstance(x, tuple): self.unify(x, y)
    def inside(self, v, t):
        t = self.find(t)
        return t == v or any(isinstance(x, tuple) and self.inside(v, x) for x in t[1:])
    def code(self, t):
        """A type as a code. A type that nothing determines is `unit`, since the
        function is good at every type there.
        """
        t = self.find(t)
        if t[0] == '?': return ('unit',)
        if t[0] == 'var': return t
        if t[0] == 'own': return ('own', t[1], tuple(self.code(x) for x in t[2:]))
        if t[0] != 'fun': return (t[0], *(self.code(x) for x in t[1:]))
        xs = []
        while t[0] == 'fun': xs.append(self.code(t[1])); t = self.find(t[2])
        return ('later', (tuple(xs), self.code(t)))
    def fields(self, t, k):
        "the types of the fields of the K-th constructor"
        if t[0] == 'list': return [t[1], t] if k else []
        if t[0] == 'maybe': return [t[1]] if k else []
        if t[0] == 'both': return [t[1], t[2]]
        if t[0] == 'box': return [t[1]]
        if t[0] != 'own': return []
        cs = self.T.constructors(('own', t[1], tuple(('param', x) for x in t[2:])))
        if k >= len(cs): raise Clash('no such constructor')
        return [self.type(c, lambda c: c) for c in cs[k][1]]

    # ---- the run. A thunk is (expression, environment), or (None, type) if
    # only its type is known; an environment is a linked list, a stack is a
    # tuple with its top first
    def text(self, n):
        # the linker stops at it
        if n not in self.T.linked['core']: raise Clash(f'no text of {n}')
        if n not in self.core:
            self.core[n] = core_of(self.T.linked['core'][n]); found = []
            def loops(e):  # in the order of `loops` in Kit.antt
                if not isinstance(e, list): return
                if e[0] == 'letrec' and e[1][2] == 'no_def': found.append(e[1][1])
                for x in e[1:]: loops(x)
            for i, x in enumerate(passed(self.core[n])):
                self.place.setdefault(id(x), (n, i))
                if x[0] != 'lam': continue
                # the rest of a function after its first k arguments, as for a
                # local function to which GHC gave dictionaries
                x, k = x[1], 1
                while x[0] == 'lam': self.place.setdefault(id(x), (n, (i, k))); x, k = x[1], k + 1
            loops(self.core[n]); self.once |= {id(e) for i, e in enumerate(found) if i in self.T.once.get(n, ())}
        return self.core[n]
    @staticmethod
    def look(env, i):
        while env is not None:
            if env[0] == 'knot':
                defs, _, rest = env[1:]
                if i < len(defs): return (None, env[2][i]) if env[2] else (defs[i], env)
                i -= len(defs); env = rest
            elif i == 0: return env[1]
            else: i -= 1; env = env[2]
        raise Clash('a variable without a place')
    def wait(self, t, u, stack, want): self.waits.append((t, u, stack, want))
    def go(self, u, stack, want):
        e, env = u
        if e is None:  # a value of a known type
            t = self.find(env)
            if not stack: return self.unify(t, want)
            kind, *rest = stack[0]
            if t[0] == '?' and kind == 'arg': self.unify(t, ('fun', self.new(), self.new())); t = self.find(t)
            if t[0] == '?': return self.wait(t, u, stack, want)
            if kind == 'arg':
                if t[0] != 'fun': raise Clash('an argument to something that is not a function')
                self.todo += [((None, t[2]), stack[1:], want), (rest[0], (), t[1])]; return
            if kind == 'field':
                fs = self.fields(t, 0)
                if rest[0] >= len(fs): raise Clash('no such field')
                return self.todo.append(((None, fs[-1 - rest[0]]), stack[1:], want))
            for alt in self.alts(rest[0]):
                if alt[0] == 'alt': self.todo.append(((alt[2], self.bound(rest[1], u, [(None, x) for x in self.fields(t, int(alt[1]))])), stack[1:], want))
                else: self.todo.append(((alt[-2], self.bound(rest[1], u, [])), stack[1:], want))
            return
        h = e[0] if isinstance(e, list) else e
        if not stack and (h in ('lam', 'app', 'con', 'bind') or h == 'top' and self.entered(e[1])) and id(e) in self.place:
            t = self.find(want)
            # a function that is passed on by its name, such as `id`
            if t[0] == '?' and h == 'top' and self.text(e[1])[0] == 'lam': return self.wait(t, u, stack, want)
            # it is needed as a function with outcomes: the run goes into it,
            # and it needs no entry
            if t[0] == 'fun' and t[3:]: self.loose.add(self.place[id(e)])
            elif t[0] == 'fun': self.free(e, env, want)
        if h == 'var': return self.todo.append((self.look(env, int(e[1])), stack, want))
        if not stack and self.find(want)[0] == '?' and h in ('lam', 'con', 'app') and self.ends(e, env): return self.wait(self.find(want), u, stack, want)
        if h == 'top': return self.top(e[1], stack, want)
        if h == 'app': return self.todo.append(((e[1], env), (('arg', (e[2], env)),) + stack, want))
        if h == 'bind': return self.todo.append(((e[2], ('is', (e[1], env), env)), stack, want))
        if h == 'letrec':
            defs, d = [], e[1]
            while isinstance(d, list): defs.append(d[1]); d = d[2]
            # a loop has one type; a definition that does not call itself is
            # entered at each use, since GHC may have made it polymorphic
            ts = [] if id(defs[0]) in self.once else [self.new() for _ in defs]; inner = ('knot', defs, ts, env)
            self.todo += [((d, inner), (), t) for d, t in zip(defs, ts)]
            return self.todo.append(((e[2], inner), stack, want))
        if h == 'case': return self.todo.append(((e[1], env), (('case', e[2], env),) + stack, want))
        if h == 'field':
            if stack and stack[0][0] == 'arg': return self.todo.append((stack[0][1], (('field', int(e[1])),) + stack[1:], want))
            return
        if h == 'lam':
            if not stack:
                t = self.find(want)
                if t[0] != 'fun': raise Clash('a function where none is expected')
                # it is entered together with the enclosing function
                if isinstance(self.place.get(id(e[1]), (0, 0))[1], tuple): del self.place[id(e[1])]
                return self.todo.append(((e[1], ('is', (None, t[1]), env)), (), t[2]))
            if stack[0][0] != 'arg': raise Clash('a function that is taken apart')
            return self.todo.append(((e[1], ('is', stack[0][1], env)), stack[1:], want))
        if h == 'con': return self.con(int(e[1]), stack, want)
        # a number, an operation or an exception: the operands say nothing about
        # the types, and the rest is run for each alternative
        if h == 'op': self.todo += [((x, env), (), self.new()) for x in e[2:4]]
        if h == 'raise' or not stack: return
        t = {'lit_int': ('int',), 'lit_whole': ('whole',)}.get(h) or (('bool',) if h == 'op' and e[1] in ('eq', 'lt') else self.new())
        if stack[0][0] == 'case':
            if t[0] == 'bool': return self.todo.append(((None, t), stack, want))
            for alt in self.alts(stack[0][1]): self.todo.append(((alt[-2], self.bound(stack[0][2], (None, t), [])), stack[1:], want))
    def ends(self, e, env):
        """Whether an expression without pending arguments is a constructor or a
        function, so that it does not show its type.
        """
        n = 0
        while isinstance(e, list) and e[0] == 'app': e = e[1]; n += 1
        return e[0] == 'con' or e[0] == 'lam' and n == 0
    @staticmethod
    def alts(a):
        out = []
        while isinstance(a, list): out.append(a); a = a[-1]
        return out
    @staticmethod
    def bound(env, value, fields):
        env = ('is', value, env)
        for x in fields: env = ('is', x, env)
        return env
    def con(self, k, stack, want):
        xs = []
        while stack and stack[0][0] == 'arg': xs.append(stack[0][1]); stack = stack[1:]
        if stack:
            kind, *rest = stack[0]
            if kind == 'field' and rest[0] < len(xs): return self.todo.append((xs[-1 - rest[0]], stack[1:], want))
            text, env = ['con', str(k)], None
            for j, x in enumerate(xs): text = ['app', text, ['var', str(len(xs) - 1 - j)]]; env = ('is', x, env)
            value = (text, env)
            # the evidence of a coercion has no field: it is bound to the value
            if kind == 'field': return self.todo.append((value, stack[1:], want))
            for alt in self.alts(rest[0]):
                if alt[0] == 'alt' and int(alt[1]) != k: continue
                return self.todo.append(((alt[-2], self.bound(rest[1], value, xs if alt[0] == 'alt' else [])), stack[1:], want))
            return
        t = self.find(want)
        ts = []; it = t
        while it[0] == 'fun': ts.append(it[1]); it = self.find(it[2])
        if it[0] == '?': return self.wait(it, (['con', str(k)], None), tuple(('arg', x) for x in xs), want)
        for x, f in zip([*xs, *((None, a) for a in ts)], self.fields(it, k)): self.todo.append((x, (), f))
    def top(self, n, stack, want):
        T = self.T
        if n == self.name: return self.todo.append(((None, self.fun(T.signature(n)[0], lambda c: c)), stack, want))
        if n in self.instances and len(stack) == 1 and stack[0][0] == 'field': self.alone.add(n)
        if n in self.instances and not stack: self.handed.add(n)
        elif self.entered(n):
            self.by_signature(n, stack, want)
            return self.todo.append(((self.text(n), None), stack, want))
        vs = {}
        f, env = T.signature(n)
        t = self.fun(f, lambda c: vs.setdefault(c, self.new()))
        self.uses.append((n, [vs.setdefault(('var', i), self.new()) for i in range(len(env))]))
        self.todo.append(((None, t), stack, want))

    def free(self, e, env, want):
        """Records a function that is passed on, a part of the definition of N,
        at its first type, with its free variables, each as a name or a type.
        """
        n, i = self.place[id(e)]
        if self.comes_back((e, env)): self.itself.add((n, i))
        if (n, i) in self.passes: return
        # a name or a constructor has no free variables
        self.passes[n, i] = (want, []) if e[0] in ('top', 'con') else None
        if e[0] in ('top', 'con'): return
        if isinstance(i, tuple):
            ps = self.places(e, 0)
            texts = [] if ps is None else [[['text', p, 'x', None] for p in sorted(ps)]]
        else: texts = [free for text, _, free, mark in self.T.args.get(n, []) if self.T.args_core(text, mark) == e]
        for free in texts[:1]:
            # a polymorphic local function has no code: the rest of it after its
            # dictionaries gets the entry
            if any(x[0] == 'typed' and x[3][0] in ('all', '=>') for x in free): return
            vs = []
            for x in free:
                u = self.look(env, int(x[1])); d = self.name_of(u) if x[0] != 'typed' else None
                # a dictionary without a name
                if x[0] not in ('typed', 'text') and d is None and u[0] is not None: return
                if d is None and u[0] is not None: t = self.new(); self.todo.append((u, (), t)); u = (None, t)
                vs.append(('named', int(x[1]), d) if d else ('typed', int(x[1]), x[2] if x[0] in ('typed', 'text') else 'dict', u[1]))
            # The types of the free variables also follow from their uses in the
            # function: run it once more, with only the types in their places.
            for v in vs: env = self.instead(env, v[1], (None, v[3])) if v[0] == 'typed' else env
            self.passes[n, i] = (want, vs); self.todo.append(((e, env), (), want)); return
    def comes_back(self, u):
        """Whether a thunk calls the function whose definition is run, directly,
        through an instance, or through its environment: then it has no value
        yet at other arguments.
        """
        seen, todo = set(), [u]
        while todo:
            e, env = todo.pop()
            if e is None or (id(e), id(env)) in seen: continue
            seen.add((id(e), id(env)))
            names = set(); e = self.methods(e, env, names)
            if any(self.leads_back(n) for n in names | tops(e)): return True
            ps = self.places(e, 0)
            # it takes a constructor apart: use everything in its environment
            while ps is None and env is not None:
                todo += [env[1]] if env[0] == 'is' else [(d, env) for d in env[1]]; env = env[-1]
            todo += [self.look(env, i) for i in ps or ()]
        return False
    def leads_back(self, n):
        if n not in self.back:
            self.back[n] = n == self.name
            if '`$' in n and self.entered(n): self.back[n] = self.back[n] or any(self.leads_back(c) for c in self.T.near.get(n, ()))
        return self.back[n]
    def methods(self, e, env, names, k=0):
        """The expression without the methods that it selects from named
        instances: the names in these methods go into NAMES, and not those of
        the whole instance.
        """
        if not isinstance(e, list): return e
        if e[0] == 'app' and e[1][0] == 'field' and e[2][0] in ('top', 'var') and k is not None:
            d = e[2][1] if e[2][0] == 'top' else self.name_of((['var', str(int(e[2][1]) - k)], env)) if int(e[2][1]) >= k else None
            xs, x = [], self.text(d) if d in self.T.linked['core'] else None
            while x and x[0] == 'app': xs.append(x[2]); x = x[1]
            if x and x[0] == 'con' and int(e[1][1]) < len(xs): names |= tops(xs[int(e[1][1])]); return ['raise']
        # the Core does not say how many variables it binds
        if e[0] in ('alt', 'letrec'): k = None
        return [e[0], *(self.methods(x, env, names, None if k is None else k + (e[0] == 'lam' or e[0] in ('bind', 'case') and j == 1)) for j, x in enumerate(e[1:]))]
    def places(self, e, k):
        """The free variables of an expression inside K binders. None if it
        takes a constructor apart, since the Core does not say how many
        fields that binds.
        """
        if not isinstance(e, list): return set()
        if e[0] == 'var': return {int(e[1]) - k} if int(e[1]) >= k else set()
        if e[0] in ('alt', 'letrec'): return None
        parts = [(x, k + (e[0] == 'lam' or e[0] == 'bind' and j == 1 or e[0] == 'case' and j == 1)) for j, x in enumerate(e[1:])]
        got = [self.places(x, d) for x, d in parts]
        return None if None in got else set().union(*got)
    def instead(self, env, i, u):
        """An environment with another thunk at one place; if the place is
        inside or after a loop, the environment stays as it is.
        """
        if env is None or env[0] == 'knot': return env
        return ('is', u, env[2]) if i == 0 else ('is', env[1], self.instead(env[2], i - 1, u))
    def name_of(self, u, steps=50):
        """The name that a thunk without arguments evaluates to, computed as by
        `is_name` of Run.antt: a dictionary.
        """
        stack = ()
        while steps and u[0] is not None:
            e, env = u; steps -= 1
            if e[0] == 'var': u = self.look(env, int(e[1]))
            elif e[0] == 'top' and not stack: return e[1]
            elif e[0] == 'top': u = (self.text(e[1]), None)
            elif e[0] == 'app' and e[1][0] == 'field': u = (e[2], env); stack = (int(e[1][1]),) + stack
            elif e[0] == 'app' and stack:
                xs = []
                while e[0] == 'app': xs.append(e[2]); e = e[1]
                if e[0] != 'con' or stack[0] >= len(xs): return None
                u = (xs[stack[0]], env); stack = stack[1:]
            else: return None
        return None

    def functions(self):
        """The functions that are passed on: for each the function whose
        definition it is in, its place there, the code of its type, and its
        free variables in the form of `frees` of skeleton.py.
        """
        out = []
        for (n, i), it in reversed(self.passes.items()):
            if it is None: continue
            c = self.code(it[0])
            if c[0] == 'later': out.append((n, i, c[1], [v if v[0] == 'named' else (*v[:3], self.code(v[3])) for v in it[1]]))
        return out
    def by_signature(self, n, stack, want):
        """Uses the type of an entered function for its arguments, and for its
        result if no argument waits for it: an expression such as a literal
        does not show its type.
        """
        if n not in self.T.sigs: return
        t = self.T.general.get(n, self.T.sigs[n]) if self.general else self.T.sigs[n]; args, env = [], variables(t, [])
        def code(x):  # a part without a code says nothing, such as `Addr#`
            try: return self.T.code(x, env)
            except Refused: return SILENT
        while t[0] in ('all', '=>', '->'): args += [SILENT] if t[0] == '=>' else [code(t[1])] if t[0] == '->' else []; t = t[2]
        f = (args, code(t))
        if (n, id(stack[0][1][0]) if stack and stack[0][0] == 'arg' else 0) in self.typed: return
        self.typed.add((n, id(stack[0][1][0]) if stack and stack[0][0] == 'arg' else 0))
        vs = {}; t = self.fun(f, lambda c: vs.setdefault(c, self.new()))
        # Only types that are fully known are used: at an open type, a use or a
        # function that is passed on would be recorded at a type that is not its
        # own.
        while stack and stack[0][0] == 'arg' and t[0] == 'fun':
            if t[1][0] != 'fun' and self.known(t[1]): self.todo.append((stack[0][1], (), t[1]))
            t, stack = t[2], stack[1:]
        if not stack and self.known(t): self.unify(t, want)
    def known(self, t):
        t = self.find(t); return t[0] != '?' and all(self.known(x) for x in t[1:] if isinstance(x, tuple))
    def at(self, n, open_=False):
        """The codes for the type variables of a callee, one tuple for each of
        its uses, in their order; None for a use with an unknown type, unless
        `open_`.
        """
        return list(dict.fromkeys(tuple(map(self.code, ts)) if open_ or all(map(self.known, ts)) else None for m, ts in self.uses if m == n))

def in_the_way(T, name, instances, entered):
    """Of these INSTANCES of GHC's library, those that get no entry in the table
    of NAME, since it would do harm. NAME selects a method directly from
    such an instance, as `sum` passes `+` to `foldr`, which needs a function
    with a value at each argument; and either NAME passes the instance to no
    callee, or the methods of its class may throw, such as those of `Num`. If
    the types do not fit, there are none.
    """
    r = Infer(T, name, T.signature(name)[0], lambda n: entered(n) or n in instances, instances)
    return set() if r.why else {n for n in r.alone if n not in r.handed or head_of(T.sigs[n])[1][1].split(':')[-1] in LATER}

def takers(T, name, files):
    """Of FILES, the names with a file, those that are given a function that
    calls NAME. Such a function has a value only at smaller arguments, which
    the clause of NAME cannot express, so each of them has to be printed with
    `partial`. None: that is not enough, as where a dictionary or a local
    loop is given such a function, or the run does not show it.
    """
    was = T.partial; files = [f for f in files if f != name]
    def left(partial):
        T.partial = [*was, *partial]; r = Infer(T, name, T.signature(name)[0], lambda n: n not in files); return None if r.why else r.itself
    try:
        if (all_ := left(files)) is None and not any(name in tops(T.args_core(text, mark)) for text, _, _, mark in T.args.get(name, [])): return []
        if all_ != set(): return None
        if left([]) == set(): return []
        return [f for f in files if f not in was and left([x for x in files if x != f]) != set()]
    finally: T.partial = was
