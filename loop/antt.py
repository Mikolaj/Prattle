"""Parses the surface text of AnTT into trees. It has a lexer, the layout rule,
and a parser for the part of the language in which plain functions and
statements are written. Used by antt2hs.py.

The meaning of a name (its definition, its type here) is not guessed: `antt
tokens` reports it, and each name keeps it.

A tree is a tuple of one of these forms. An operator is `app` of `◌+◌`:

  ('var', name, at)
  ('num', n, at)
  ('app', f, [arg..])
  ('lam', [pattern..], e)
  ('let', pattern, e, body)
  ('elim', e or None, [(pattern, e)..])
  ('tuple', [e..])
  ('proj', e, field)
  ('pi' or 'sigma', name, type, body, implicit)
  ('arrow', a, b)
  ('times', [a..])
  ('list', [e..])

`at` is (file, line, column); `File.sem` has what antt says about this place.
"""
import glob, hashlib, json, os, re, subprocess

from place import ANTT, CACHE, ON

class Refused(Exception):
    pass

LEX = re.compile(r'(?P<skip>\s+|--(?=[\s-]|$)[^\n]*|--[^\n]*|\{-.*?-\})|(?P<b>[(){}⦃⦄;,])|(?P<proj>(?<=[^\s(\[{,;])\.[0-9]+|(?<=[^\s(\[{,;])\.(?=[^\s.]))|(?P<dot>\.)|(?P<w>[^\s(){}⦃⦄.;,]+)', re.S)
OPS = {'^': (75, 'r'), '→': (0, 'r'), '↔': (0, 'n'), '⊎': (1, 'r'), '∨₁': (1, 'r'), '×': (2, 'r'), '≡': (4, 'n'), '≢': (4, 'n'), '∙': (30, 'r'), '||': (30, 'l'), '&&': (35, 'l'),
       '≤': (50, 'n'), '<': (50, 'n'), '≤ℤ': (50, 'n'), '<ℤ': (50, 'n'), '+': (65, 'l'), '-': (65, 'l'), '+ℤ': (65, 'l'), '-ℤ': (65, 'l'), '++': (65, 'l'), '∷': (67, 'r'),
       '*': (70, 'l'), '/': (70, 'l'), '%': (70, 'l'), '*ℤ': (70, 'l'), '/ℤ': (70, 'l'), '%ℤ': (70, 'l'), '⇒': (5, 'r'), '∉': (50, 'n'), '∈': (50, 'n')}
# the libraries of a project: a name that is written in full begins with one of
# them
ROOTS = {'Deep', 'Prim', 'RattleIntegers', 'std', 'native'}
MARKS = {'pub', 'abbrev', 'unfoldable', 'instance', 'pattern'}

def lex(text):
    out, line, start = [], 1, 0
    for m in LEX.finditer(text):
        s, k = m.group(0), m.lastgroup
        if k != 'skip': out.append((s, k, line, m.start() - start + 1, m.end()))
        n = s.count('\n')
        if n: line += n; start = m.start() + s.rindex('\n') + 1
    return out

class Parser:
    "one item of a file: a list of tokens"
    def __init__(self, toks, file): self.t, self.i, self.file = toks, 0, file
    def peek(self, k=0): return self.t[self.i + k][0] if self.i + k < len(self.t) else None
    def at(self): x = self.t[min(self.i, len(self.t) - 1)]; return (self.file, x[2], x[3])
    def fail(self, why): f, l, c = self.at(); raise Refused(f'{f}:{l}:{c}: {why}: {" ".join(x[0] for x in self.t[self.i:self.i + 6])}')
    def take(self, s=None):
        if self.i >= len(self.t) or s is not None and self.peek() != s: self.fail(f'`{s}` expected')
        self.i += 1; return self.t[self.i - 1][0]
    def close(self, a, b):
        """the position of the bracket that closes the one here"""
        d, j = 0, self.i
        while j < len(self.t):
            s = self.t[j][0]; d += (s in '({⦃[') - (s in ')}⦄]') if s in ('(', '{', '⦃', '[', ')', '}', '⦄', ']') else 0
            if d == 0: return j
            j += 1
        self.fail('a bracket that is not closed')

    def binder(self):
        """(x y : A), {x : A}, ⦃x : A⦄: names, type, implicit; None if there
        is no such group here
        """
        if self.peek() not in ('(', '{', '⦃'): return None
        end, d, colon = self.close(0, 0), 0, None
        for j in range(self.i + 1, end):
            s = self.t[j][0]; d += (s in ('(', '{', '⦃', '[')) - (s in (')', '}', '⦄', ']'))
            if s == ':' and d == 0: colon = j; break
            if s in ('=', 'λ', 'let', 'elim') and d == 0: return None
        if colon is None: return None
        implicit = self.peek() != '('; names = [x[0] for x in self.t[self.i + 1:colon]]
        self.i = colon + 1; ty = self.expr(); self.i = end + 1
        return names, ty, implicit

    def expr(self, least=0):
        s = self.peek()
        if s == 'λ':
            self.take(); ps = []
            while self.peek() != '.':
                b = self.binder()
                if b: ps += [('var', x, self.at()) for x in b[0]]
                else: ps.append(self.atom())
            self.take(); return ('lam', ps, self.expr())
        if s == 'let':
            self.take(); p = self.expr(5); ty = None
            if self.peek() == ':': self.take(); ty = self.expr(1)
            self.take('='); e = self.expr(); self.take('in'); return ('let', p, e, self.expr(), ty)
        if s == 'unfold':
            while self.take() != 'in': pass
            return self.expr()
        save = self.i; b = self.binder()
        if b and self.peek() in ('→', '×'):
            sign = self.take(); right = self.expr(0 if sign == '→' else 2)
            for x in reversed(b[0]): right = ('pi' if sign == '→' else 'sigma', x, b[1], right, b[2])
            left = right
            if sign == '→': return left
        elif b and self.peek() in ('(', '{', '⦃'):  # `(x : A) (y : B) → ..`
            right = self.expr(0)
            for x in reversed(b[0]): right = ('pi', x, b[1], right, b[2])
            return right
        else: self.i = save; left = self.application()
        while (o := self.peek()) in OPS and self.i < len(self.t):
            p, side = OPS[o]
            if p < least: break
            at = self.at(); self.take()
            right = self.expr(p + (side != 'r'))
            if o == '→': left = ('arrow', left, right)
            elif o == '×': left = ('times', [left] + (right[1] if right[0] == 'times' else [right]))
            else: left = ('app', ('var', f'◌{o}◌', at), [left, right])
        return left

    def application(self):
        if self.peek() == '¬': at = self.at(); self.take(); return ('app', ('var', '¬◌', at), [self.application()])
        f, xs = self.atom(), []
        while True:
            s = self.peek()
            # an implicit argument, or levels
            if s in ('{', '⦃'): self.i = self.close(0, 0) + 1; continue
            if s in ('λ', 'let', 'elim', 'unfold'): xs.append(self.expr(100)); break
            if s is None or s in OPS or s in (')', '}', '⦄', ']', ',', ';', '=', ':', '|', '↦', '.', 'in', 'as', 'where', '∥', '∥₁'): break
            xs.append(self.atom())
        return ('app', f, xs) if xs else f

    def atom(self):
        at, s = self.at(), self.peek()
        if s == 'elim': e = self.elim()
        elif s in ('λ', 'let', 'unfold'): return self.expr()
        elif s == '(':
            self.take()
            if self.peek() == ')': self.fail('an empty tuple')
            xs = [self.expr()]
            while self.peek() == ',': self.take(); xs.append(self.expr())
            self.take(')'); e = ('paren', xs[0]) if len(xs) == 1 else ('tuple', xs)
        elif s == '[':
            self.take(); xs = []
            while self.peek() != ']':
                xs.append(self.expr())
                if self.peek() == ',': self.take()
            self.take(); e = ('list', xs)
        # the one value of `Unit`, as `antt shown` writes it
        elif s == 'record' and self.peek(1) == '{' and self.peek(2) == '}': self.i += 3; e = ('tuple', [])
        elif s is None or s in (')', '}', ']', ',', ';', '=', ':', '|', '↦', 'record', 'do', '∥', '@', 'where'): self.fail('no form for this')
        elif re.fullmatch(r'0x[0-9a-fA-F_]+|[0-9][0-9_]*', s): self.take(); e = ('num', int(s.replace('_', ''), 16 if s[:2] == '0x' else 10), at)
        else:
            self.take()
            # `Deep.Own.item`, written where the file also defines a name
            # `item`: this is one name, at the position of its first letter
            if s in ROOTS:
                while self.peek() == '.' and self.t[self.i][1] == 'proj': self.take(); s = self.take()
            e = ('var', s, at)
        while self.i < len(self.t) and self.t[self.i][1] == 'proj':
            s = self.take()
            e = ('proj', e, s[1:] if len(s) > 1 else self.take())
        return e

    def elim(self):
        self.take('elim'); e = None
        if self.peek() != '[': e = self.atom()
        if self.peek() == 'as': self.take(); self.atom()
        self.take('['); alts = []
        while self.peek() != ']':
            if self.peek() == '|': self.take(); continue
            p = self.expr(); self.take('↦'); alts.append((p, self.expr()))
        self.take(); return ('elim', e, alts)

def bare(e):
    """removes the marks for parentheses, which the parser needs only for `×`"""
    if not isinstance(e, tuple): return [bare(x) for x in e] if isinstance(e, list) else e
    if e[0] == 'paren': return bare(e[1])
    if e[0] == 'times': return ('times', [bare(x) for x in e[1]])
    if e[0] in ('var', 'num'): return e
    return tuple(bare(x) for x in e)

class Def:
    """a definition: its name, its type, its clauses ([patterns], e, [local
    definitions]) and the scopes that it is in
    """
    def __init__(self, name, ty, at, params, scope): self.name, self.ty, self.at, self.params, self.scope = name, ty, at, params, scope; self.clauses, self.data = [], None

class File:
    "a file: its definitions, by name and by line, and what antt says at each place"
    files = {}
    @classmethod
    def of(cls, path):
        path = os.path.abspath(path)
        if path not in cls.files: cls.files[path] = cls(path)
        return cls.files[path]

    def __init__(self, path):
        # `header`: the parameters of the whole file, such as those of `mod
        # EqMap (Vars : ℕ → Type 0) .. where`
        self.path, self.text, self.defs, self.lines, self.header = path, open(path).read(), {}, {}, []
        self.toks = lex(self.text); self.sem = {}; self._sem = False
        for m in re.finditer(r'(?m)^\s*(infix[lr]?) (\d+) (.*)$', self.text):
            for o in re.findall(r'(?<!\S)◌(\S+)◌(?!\S)', m[3]): OPS.setdefault(o, (int(m[2]), m[1][5:] or 'n'))
        rows = {}
        for t in self.toks: rows.setdefault(t[2], []).append(t)
        self.block([rows[k] for k in sorted(rows)], [], (), self.defs, True)

    def meaning(self, at):
        if not self._sem:
            # the answer also has places in the files that this one imports
            near = ''.join(open(f).read() for f in sorted(glob.glob(f'{os.path.dirname(self.path)}/*.antt')))
            self._sem = True; key = hashlib.sha256(f'{ANTT} {os.stat(ANTT).st_mtime_ns} {self.path} {self.text} {near}'.encode()).hexdigest()[:24]; os.makedirs(CACHE, exist_ok=True)
            kept = f'{CACHE}/tokens-{key}.json'
            if not os.path.exists(kept):
                root = os.path.dirname(self.path)
                while not os.path.exists(f'{root}/antt-project.json') and root != '/': root = os.path.dirname(root)
                # `tokens` has no option for the memory of its terms: it takes a
                # quarter of the address space, which is limited to 8 GiB here
                # if MEMORY leaves no room for more
                less = ['sh', '-c', 'ulimit -v 8388608; exec "$0" "$@"'] if int(os.environ.get('MEMORY') or 4194304) < 4194304 else []
                r = subprocess.run([ON, *less, ANTT, 'tokens', self.path], cwd=root, env=dict(os.environ, ANTT_CACHE_DIR=f'{CACHE}/cache'), capture_output=True, text=True)
                if not r.stdout.startswith('{'): raise Refused(f'antt tokens {self.path}: {r.stderr[:300]}')
                if any(d['kind'] in ('ResourceLimit', 'Internal') for d in json.loads(r.stdout)['diagnostics']): raise Refused(f'antt tokens {self.path}: it met a limit or stopped early, so its output is incomplete: run it with more MEMORY (checked/on)')
                open(kept, 'w').write(r.stdout)
            for t in json.load(open(kept))['tokens']: self.sem[t['line'], t['column']] = t
        return self.sem.get(at[1:])

    def block(self, rows, params, scope, defs, top=False):
        """the items of a block of lines, which all start in the same column"""
        if not rows: return
        col = rows[0][0][3]; items = []
        for r in rows:
            # a line that only closes brackets belongs to what is before it
            if r[0][3] <= col and r[0][0] not in (')', ']', '}'): items.append([r])
            else: items[-1].append(r)
        last = None
        for it in items:
            toks = [t for r in it for t in r]; words = [t[0] for t in toks]; k = 0
            while words[k:] and words[k] in MARKS: k += 1
            if not words[k:]: continue
            head = words[k]
            if head in ('from', 'use', 'infix', 'infixl', 'infixr', 'unfolding', 'open', 'axiom', 'ruleset', 'package', 'deriving'): continue
            if head == 'mutual': self.block([r for r in it[1:]], params, scope, defs); continue
            if head in ('mod', 'module'):
                w = words.index('where') if 'where' in words else None
                if w is None: continue
                p = Parser(toks[k + 2:w], self.path); mine = []
                while p.i < len(p.t):
                    if p.peek() == '{' and p.binder_absent(): p.i = p.close(0, 0) + 1; continue
                    b = p.binder()
                    if b is None: p.i = p.close(0, 0) + 1; continue
                    mine += [(x, bare(b[1]), b[2]) for x in b[0]]
                if top and it[-1][0][2] <= toks[w][2]: self.header = mine; continue
                self.block([r for r in it if r[0][2] > toks[w][2]], params + mine, scope + ((toks[0][2], toks[0][3]),), defs); continue
            if head in ('data', 'record'): last = self.data(toks[k:], params, scope, defs); continue
            try: last = self.item(toks[k:], params, scope, defs, last)
            except Refused as e:
                n = toks[k][0]; d = defs.setdefault(n, Def(n, None, (self.path, toks[k][2], toks[k][3]), params, scope)); d.clauses = str(e); self.lines[toks[k][2], n] = d; last = d

    def data(self, toks, params, scope, defs):
        name = toks[1][0]; d = Def(name, None, (self.path, toks[1][2], toks[1][3]), params, scope); d.data = []
        defs[name] = d; self.lines[toks[1][2], name] = d; d.kind = toks[0][0]
        p = Parser(toks[2:], self.path); d.vars = []
        while p.peek() != 'where':
            if p.peek() is None: return d
            b = p.binder() if p.peek() == '(' else None
            if b: d.vars += b[0]
            else: p.i += 1
        rest = toks[2 + p.i + 1:]; rows = {}
        for t in rest: rows.setdefault(t[2], []).append(t)
        rows = [rows[k] for k in sorted(rows)]; items = []
        for r in rows:
            if r[0][3] <= rows[0][0][3]: items.append(list(r))
            else: items[-1] += r
        for it in items:
            it = [t for t in it if t[0] not in ('pub', 'instance')]
            j = [t[0] for t in it].index(':') if ':' in [t[0] for t in it] else None
            if j is None: d.data = None; return d
            try: ty = bare(Parser(it[j + 1:], self.path).expr())
            except Refused as e: d.data = str(e); return d
            for t in it[:j]:
                c = Def(t[0], ty, (self.path, t[2], t[3]), params, scope); c.of = d; d.data.append((t[0], ty)); self.lines[t[2], t[0]] = c
        return d

    def item(self, toks, params, scope, defs, last):
        p = Parser(toks, self.path); d, colon = 0, None
        for j, t in enumerate(toks):
            s = t[0]; d += (s in ('(', '{', '⦃', '[')) - (s in (')', '}', '⦄', ']'))
            if d == 0 and s == '=': break
            if d == 0 and s == ':': colon = j; break
        if colon is not None:
            name = toks[0][0]; out = Def(name, None, (self.path, toks[0][2], toks[0][3]), params, scope)
            defs[name] = out; self.lines[toks[0][2], name] = out; p.i = colon + 1
            try: out.ty = bare(p.expr())
            except Refused as e: out.clauses = str(e)
            return out
        left = bare(p.expr(5)); p.take('=')
        head, pats = (left[1], left[2]) if left[0] == 'app' else (left, [])
        if last is None or last.name != head[1]:
            last = defs.get(head[1])
            if last is None: raise Refused(f'{self.path}:{toks[0][2]}: a clause without a signature: {head[1]}')
        body = bare(p.expr()); local = {}
        if p.peek() == 'where':
            rest = toks[p.i + 1:]; rows = {}
            for t in rest: rows.setdefault(t[2], []).append(t)
            self.block([rows[k] for k in sorted(rows)], [], scope + (('local', toks[0][2]),), local); p.i = len(toks)
        if p.i < len(toks): p.fail('what is left over')
        if isinstance(last.clauses, list): last.clauses.append((pats, body, local, (self.path, toks[0][2])))
        return last

def _absent(self):
    end = self.close(0, 0); return ':' not in [t[0] for t in self.t[self.i:end]]
Parser.binder_absent = _absent

def text_type(s):
    """a type that antt shows, as a tree; None if there is no form for it"""
    if not s: return None
    s = s.split(' -- under')[0]; s = re.sub(r'^\([\w.]+\) ', '', s)
    try:
        p = Parser(lex(s), '(shown)')
        if ':' in [t[0] for t in p.t[:2]]: p.i = 2
        return bare(p.expr())
    except (Refused, IndexError): return None
