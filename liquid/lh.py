"""Reads a module that is annotated for Liquid Haskell, without running or type
checking anything: its annotations, and its definitions at the left margin.

A module is untrusted text. This script only splits it up; use `python3 -I`.
"""
import re

NAME = r"(?:\([^\s()a-zA-Z0-9]+\)|(?:[A-Z][\w']*\.)*(?:[a-z_][\w']*|[-!#$%&*+./<=>?@\\^|~:]+))"
SIG = re.compile(rf"(?:asserts?\s+)?({NAME}(?:\s*,\s*{NAME})*)\s*(?:::|\u2237)\s*(.*)", re.S)
WORDS = """LIQUID reflect measure data type predicate assume qualif invariant instance inline axiomatize lazy class infix infixr infixl decrease relational ignore automatic-instances
embed rewriteWith rewrite newtype stratified autosize define expression lazyvar ple fail include opaque-reflect private-reflect using Local Decrease Strict inductive Lazy LAZYVAR bound
Bound assert asserts type""".split()

def read(path):
    raw = open(path, 'rb').read()
    try: text = raw.decode()
    except UnicodeDecodeError: text = raw.decode('latin-1')
    text = text.replace('\r\n', '\n').expandtabs(8)
    if path.endswith('.lhs'):
        if '\\begin{code}' in text:
            text = '\n'.join(re.findall(r'(?ms)^\\begin\{code\}[^\n]*\n(.*?)^\\end\{code\}', text))
        else: text = '\n'.join(' ' + l[1:] if l.startswith('>') else '' for l in text.split('\n'))
        # each `>` has a blank after it
        if not re.search(r'(?m)^\S', text): text = re.sub(r'(?m)^  ', '', text)
    return text

def split(text):
    """(annotations as (column, text), including those after `--`, which get a
    mark; the program without comments and annotations)
    """
    notes, code, i, n = [], [], 0, len(text)
    def blank(a, b): code.append(re.sub(r'[^\n]', ' ', text[a:b]))
    while i < n:
        c = text[i]
        if text.startswith('{-@', i):
            j = text.find('@-}', i); j = n if j < 0 else j
            notes.append((i - text.rfind('\n', 0, i) - 1, text[i + 3:j], False)); blank(i, min(n, j + 3)); i = j + 3
        elif text.startswith('{-', i):
            depth, j = 1, i + 2
            while j < n and depth:
                if text.startswith('{-', j): depth += 1; j += 2
                elif text.startswith('-}', j): depth -= 1; j += 2
                else: j += 1
            blank(i, j); i = j
        elif text.startswith('--', i) and re.match(r'--+(?![!#$%&*+./<=>?@\\^|~:])', text[i:i + 80]) and not (i and text[i - 1] in '!#$%&*+./<=>?@\\^|~:'):
            j = text.find('\n', i); j = n if j < 0 else j
            notes += [(0, m[1], True) for m in re.finditer(r'\{-@(.*?)@-\}', text[i:j])]
            blank(i, j); i = j
        elif c == '"':
            j = i + 1
            while j < n and text[j] != '"' and text[j] != '\n' or j < n and text[j] == '\n' and text[j - 1] == '\\': j += 2 if text[j] == '\\' else 1
            code.append(text[i:j + 1]); i = j + 1
        elif c == "'" and (m := re.match(r"'(\\[^']+|\\'|[^\\'\n])'", text[i:i + 14])) and not re.match(r"[\w']", text[i - 1:i]): code.append(m[0]); i += len(m[0])
        else: code.append(c); i += 1
    return notes, ''.join(code)

def parts(text):
    """the declarations in one annotation. A new one begins where a line starts
    in the column of the first word, with a keyword or a signature
    """
    lines = text.split('\n'); first = next((l for l in lines if l.strip()), '')
    own_line = first is not lines[0]; col = len(first) - len(first.lstrip()) if own_line else 4 + len(text) - len(text.lstrip()) - 1
    out = []
    for i, l in enumerate(lines):
        l = re.sub(r'(^|\s)(--|//)(\s.*|$)', '', l)
        if not l.strip(): continue
        at = len(l) - len(l.lstrip()) + (0 if i else 3); s = l.strip()
        if not out or (at == col and i and (SIG.match(s) or s.split()[0] in WORDS or re.fullmatch(NAME, s) and any(re.match(r'(::|\u2237)', n.strip()) for n in lines[i + 1:i + 2]))): out.append(s)
        else: out[-1] += '\n' + s
    return out

def bare(name):
    name = name.strip()
    if name.startswith('('): return name[1:-1].strip()
    m = re.match(r"(?:[A-Z][\w']*\.)+(.+)$", name)
    return m[1] if m else name

EMPTY = re.compile(r"(?m)^data[ \t]+([A-Z][\w']*)((?:[ \t]+[a-z][\w']*)*)[ \t]*$(?=(?:\n[ \t]*)*(?:\n\S|\Z))")
def inhabited(code):
    """a data type without a constructor stands for any type. It gets three
    values here, since no test can draw a value of an empty type
    """
    return EMPTY.sub(lambda m: f'data {m[1]}{m[2]} = {m[1]}_1 | {m[1]}_2 | {m[1]}_3', code)

class Module:
    """Its fields:

      notes   (kind, names, text) for each declaration in an annotation, where
              the kind is its keyword or 'sig'
      marked  the same for those after `--`
      hsig    name -> type, as GHC reads it
      body    name -> the equations
      decls   the texts of the other declarations
    """
    def __init__(self, path):
        # the types that got values
        self.path = path; self.text = read(path); raw, code = split(self.text); self.code = inhabited(code); self.empty = {m[1] for m in EMPTY.finditer(code)}
        # found: the types that GHC found for definitions without a signature
        self.notes, self.marked, self.hsig, self.body, self.decls = [], [], {}, {}, []; self.found = {}
        # the signature that is farthest to the left, and the first of these:
        # the others are for local functions
        self.sigs = {}; at = {}
        for col, t, after in raw:
            for p in parts(t):
                m = SIG.match(p); w = p.split()[0]
                if m and (w not in WORDS or w.startswith('assert')): d = ('sig', [bare(x) for x in re.split(r'\s*,\s*', m[1])], m[2])
                else:
                    names = re.findall(NAME, p[len(w):].split('::')[0]) if w in ('reflect', 'lazy', 'Lazy', 'ignore', 'fail', 'assume', 'ple', 'automatic-instances', 'inline', 'axiomatize', 'measure', 'decrease', 'Decrease') else []
                    # this is an equation of the logic, so no function is taken
                    # on trust
                    if re.match(r'assume\s+reflect\b', p): names = []
                    if re.match(r"[A-Z][\w']*\s*(::|\u2237)", p) and w not in WORDS: w = 'constructor'; names = [p.split()[0]]
                    d = (w.lower() if w in ('Lazy', 'Decrease') else w, [bare(x) for x in names], p[len(w):].strip())
                (self.marked if after else self.notes).append(d)
                if d[0] == 'sig' and not after:
                    for n in d[1]:
                        if n not in at or col < at[n]: at[n] = col; self.sigs[n] = d[2]
        chunks = re.split(r'(?m)^(?=[^\s#])', re.sub(r'(?m)^#.*(\\\n.*)*', '', self.code))
        for c in chunks:
            if not c.strip(): continue
            w = c.split()[0]
            if re.match(r'(data|type|newtype|class|instance|import|module|infix[lr]?|default|deriving|foreign)$', w): self.decls.append(c); continue
            m = SIG.match(c)
            if m and '\n=' not in c:
                for x in re.split(r'\s*,\s*', m[1]): self.hsig[bare(x)] = ' '.join(m[2].split())
                continue
            n = defined(c)
            if n: self.body[n] = self.body.get(n, '') + c
    def named(self, kind): return {n for k, ns, _ in self.notes if k == kind for n in ns}

def arrows(t):
    """a signature of Liquid Haskell as (variables and predicates of `forall`, constraints, arguments, result, metric or None); an argument is (name or '', type)"""
    t = ' '.join(t.replace('\u2192', '->').replace('\u21d2', '=>').split()); metric = None
    if m := re.search(r'/ ?(\[[^\[\]]*(?:\[[^\[\]]*\][^\[\]]*)*\])\s*$', t): metric = m[1]; t = t[:m.start()]
    alls = ''
    while m := re.match(r'\s*forall\b((?:[^.<]|<[^.]*?>|\.(?=\S))*)\.(?!\S*\.\s*\()', t): alls += m[1]; t = t[m.end():]
    out, depth, i, last = [], 0, 0, 0
    while i < len(t):
        c = t[i]
        if c in '([{': depth += 1
        elif c in ')]}': depth -= 1
        elif depth == 0 and t.startswith(('->', '=>'), i): out.append((t[i:i + 2], t[last:i].strip())); i += 2; last = i; continue
        i += 1
    named = lambda a: (m[1], m[2].strip()) if (m := re.match(r"([a-z_][\w']*)\s*:(?!:)\s*(.*)", a)) else ('', a)
    return alls, [a for k, a in out if k == '=>'], [named(a) for k, a in out if k == '->'], t[last:].strip(), metric

def is_theorem(sig, hsig):
    """whether the statement of a definition is in its type alone: the result is
    `Proof`, `()`, a refinement of these, or evidence `Prop (..)`
    """
    result = arrows(sig)[3]; h = re.split(r'->|\u2192', hsig)[-1].strip()
    return bool(re.fullmatch(r'(Proof|\(\s*\))', h) or re.fullmatch(r'(Proof|\(\s*\)|Prop\b.*|\{\s*(v\w*|_)\s*:\s*(Proof|\(\s*\))\s*\|.*\})', result)
                or re.fullmatch(r'\{[^}]*\}', result) and not re.match(r"\{\s*[\w']+\s*:(?!:)", result))

def defined(c):
    "the name that an equation defines, from its left side"
    depth, i, left = 0, 0, c
    for m in re.finditer(r'"(?:\\.|[^"\\])*"|[A-Za-z_][\w\']*#*|[()\[\]{}]|[-!#$%&*+./<=>?@\\^|~:]+|`[\w\'.]+`', c):
        t = m[0]
        if t[0].isalpha() or t[0] == '_': continue
        # a strict or lazy pattern
        if t in '!~' and not c[m.end():m.end() + 1].isspace(): continue
        if t[0] in '([{' and len(t) == 1: depth += 1
        elif t[0] in ')]}' and len(t) == 1: depth -= 1
        elif depth == 0 and t in ('=', '|'): left = c[:m.start()]; break
        elif depth == 0 and t[0] == '`': return t[1:-1]
        elif depth == 0 and t[0] != '"' and t not in ('@', '~', '::', ':', '-') and m.start() > 0: return t
    m = re.match(NAME, left)
    if not m: return None
    # (f . g) x = .., an operator with more arguments
    if left.startswith('(') and not re.match(r'\([^\s()a-zA-Z0-9]+\)', left):
        inner = left[1:].split(')')[0]; o = re.search(r'\s([-!#$%&*+./<=>?@\\^|~:]+|`[\w\']+`)\s', inner)
        return o and o[1].strip('`')
    return bare(m[0])

def renamed(c, name, new):
    """an equation of NAME with another name on its left side, or None"""
    front = name if re.match(r"[\w']+$", name) else f'({name})'
    if c.startswith(front) and not re.match(r"[\w']", c[len(front):len(front) + 1]): return new + c[len(front):]
    depth = 0
    for m in re.finditer(r'"(?:\\.|[^"\\])*"|[A-Za-z_][\w\']*#*|[()\[\]{}]|[-!#$%&*+./<=>?@\\^|~:]+|`[\w\'.]+`', c):
        t = m[0]; depth += (len(t) == 1) * ((t in '([{') - (t in ')]}'))
        if depth == 0 and t in (name, f'`{name}`'): return c[:m.start()] + f'`{new}`' + c[m.end():]
        if depth == 0 and t in ('=', '|'): return None

def cabal_groups(path):
    """reads the cabal file of the test suite: executable -> (source folders,
    modules), without what follows `--`
    """
    out, now, field = {}, None, None
    for l in open(path):
        l = re.sub(r'(^|\s)--.*', '', l.rstrip('\n'))
        if not l.strip(): continue
        if m := re.match(r'executable\s+(\S+)', l): now = m[1]; out[now] = {'dirs': [], 'mods': [], 'off': False}; field = None; continue
        if re.match(r'\S', l): now = None; continue
        if not now: continue
        if m := re.match(r'\s+([\w-]+):\s*(.*)', l): field, rest = m[1].lower(), m[2]
        else: rest = l.strip()
        if re.match(r'(if|else)\b', l.strip()): field = None; continue
        if field == 'buildable' and re.match(r'  buildable:\s*False', l): out[now]['off'] = True
        ws = [w for w in re.split(r'[,\s]+', rest) if w]
        if field == 'hs-source-dirs': out[now]['dirs'] += [w for w in ws if w != 'app']
        if field == 'other-modules': out[now]['mods'] += ws
    return out
