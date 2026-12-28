"""Extracts the plain Haskell of an example of Liquid Haskell: its module
without annotations, with the modules that it imports, in a separate
folder. Also makes the input of Translate.hs for them.

Modules are read from originals/, and those of a repository that states no
license from CLONES. They are untrusted text: nothing here runs any of it.
"""
import glob, os, re, shutil
import lh
here = os.path.dirname(os.path.abspath(__file__)); ORIGINALS = f'{here}/originals'
CLONES = os.path.abspath(os.environ.get('CLONES') or os.environ['MADE'] + '/clones')
GLASGOW = 'CPP, MagicHash, UnboxedTuples, ScopedTypeVariables, BangPatterns, RankNTypes, ExistentialQuantification, DeriveDataTypeable, ForeignFunctionInterface, UnliftedFFITypes, FlexibleInstances, FlexibleContexts'

def memo(f):
    kept = {}
    def g(*a):
        if a not in kept: kept[a] = f(*a)
        return kept[a]
    return g

@memo
def module(path): return lh.Module(path)
@memo
def folder(repo): return next((d for d in (f'{ORIGINALS}/{repo}', f'{CLONES}/{repo}') if os.path.isdir(d)), None)
def under(d, name): return f'{d}/{name.replace(".", "/")}.hs'

# ---- files that are pieces of a module, which includes them

INCLUDE = re.compile(r'^#\s*include\s+"([^"]+\.hs)"')
def found(root, path, name):
    """the file that an `#include` refers to, relative to the folder of the file
    that includes it or to `src`
    """
    return next((os.path.normpath(p) for p in (f'{os.path.dirname(path)}/{name}', f'src/{name}', 'src/' + re.sub(r'^(\.\./)+', '', name)) if os.path.exists(f'{root}/{p}')), None)

def included(root, path):
    """the .hs files that a file includes, whatever the conditions around the
    `#include` are
    """
    return [q for l in lh.read(f'{root}/{path}').split('\n') if (m := INCLUDE.match(l)) and (q := found(root, path, m[1]))]

def pieces(repo, path):
    """all files that make up a module"""
    root = folder(repo); out, todo = [], [main_of(repo, path)]
    while todo:
        p = todo.pop()
        if p not in out: out.append(p); todo += included(root, p)
    return out

@memo
def main_of(repo, path):
    """the module that a file belongs to: the file itself, or the first one in
    its folder `src` that includes it
    """
    root = folder(repo); head = lambda p: re.search(r'(?m)^\s*module\s+[A-Z]', lh.split(lh.read(f'{root}/{p}'))[1])
    if head(path) or not path.startswith('src/'): return path
    for f in sorted(os.listdir(f'{root}/src')):
        if f.endswith('.hs') and head(f'src/{f}'):
            todo, seen = [f'src/{f}'], set()
            while todo:
                p = todo.pop()
                if p not in seen: seen.add(p); todo += included(root, p)
            if path in seen: return f'src/{f}'
    return path

@memo
def source(repo, path):
    """the file with the text of the module that PATH belongs to: the original
    file, or, if it includes others, a file that is written here and has
    their texts in it
    """
    root, main = folder(repo), main_of(repo, path)
    if not included(root, main): return f'{root}/{main}'
    known, out = set(), []
    def go(p):
        on = []
        for l in lh.read(f'{root}/{p}').split('\n'):
            if m := re.match(r'#\s*(ifdef|ifndef|else|endif|define)\b\s*(\w*)', l):
                if m[1] in ('ifdef', 'ifndef'): on.append((m[2] in known) == (m[1] == 'ifdef'))
                elif m[1] == 'else': on[-1] = not on[-1]
                elif m[1] == 'endif': on.pop()
                elif all(on): known.add(m[2])
            # a name that is defined as empty expands to nothing
            elif all(on) and l.strip() not in known:
                if (m := INCLUDE.match(l)) and (q := found(root, p, m[1])): go(q)
                # also a line that includes a file which is missing from the
                # repository: GHC will report it
                else: out.append(l)
    go(main); to = f'{os.environ["MADE"]}/liquid/joined/{repo}/{main}'; os.makedirs(os.path.dirname(to), exist_ok=True); open(to, 'w').write('\n'.join(out)); return to

def shims(): return [f'{folder("liquidhaskell")}/{d}/' for d in ('liquid-prelude/src', 'liquid-parallel/src', 'liquid-finfield/src')] + [f'{here}/shims/']

# ---- a module

def plain(path):
    """returns the extensions that a module asks for, and its text without
    annotations and comments; the text exports all that the module defines,
    in addition to what it exported before
    """
    t = lh.read(path); raw = open(path, errors='replace').read()
    if path.endswith('.lhs') and re.search(r'(?m)^ +\\begin\{code\}', raw): t = '\n'.join(re.findall(r'(?ms)^ *\\begin\{code\}[^\n]*\n(.*?)^\\end\{code\}', raw))
    asked = re.findall(r'\{-#\s*LANGUAGE\s+([^#]*)#-\}', t); options = ' '.join(re.findall(r'\{-#\s*OPTIONS_GHC([^#]*)#-\}', t))
    if '-fglasgow-exts' in options: asked.append(GLASGOW)
    if '-cpp' in options: asked.append('CPP')
    asked += re.findall(r'-X(\w+)', options)
    code = re.sub(r'\n{3,}', '\n\n', re.sub(r'(?m)[ \t]+$', '', lh.inhabited(lh.split(t)[1]))).strip('\n') + '\n'
    # otherwise the preprocessor would join the next line to it
    code = re.sub(r'(?m)^(infix[^\n]*\\)$', r'\1 --', code)
    if m := HEAD.search(code): code = code[:m.start()] + f'module {m[1]} (module {m[1]}, {m[2].strip()}\n  ) where' + code[m.end():]
    return [w for a in asked for w in re.split(r'[,\s]+', a) if w], canonical(code)

HEAD = re.compile(r'(?m)^[ \t]*module\s+([\w.]+)\s*\(((?:[^()]|\((?:[^()]|\([^()]*\))*\))*)\)\s*where')

def canonical(t):
    """a version of GHC may refuse an instance of `Monad` that defines `return`:
    the definition is deleted, or it becomes that of `pure` where this is
    `undefined`
    """
    # the program has a class of this name
    if re.search(r'(?m)^class\b[^\n]*\bMonad\b', t): return t
    for m in list(re.finditer(r'(?m)^instance\b[^\n]*\bMonad\b[^\n]*where[^\n]*\n(?:[ \t{][^\n]*\n|[ \t]*\n)*', t)):
        d = re.search(r'(?m)^([ \t]+)return\b(?!\s*::)([^\n]*\n(?:\1[ \t]+[^\n]*\n)*)', m[0])
        if d: t = t.replace(m[0], m[0].replace(d[0], '')); t = re.sub(r'(?m)^([ \t]+)pure\s*=\s*(undefined|return)[ \t]*\n', lambda x: d[0].replace('return', 'pure', 1), t, count=1)
    return t

IMPORT = re.compile(r'(?m)^import\s+(?:safe\s+)?(qualified\s+)?(?:"[^"]*"\s+)?([A-Z][\w.]*)(\s+qualified\b)?(?:\s+as\s+([A-Z][\w.]*))?(?:\s+(hiding)\b)?((?:[^\n]*\n[ \t]+)*[^\n]*)')
def imports(code): return [m[2] for m in IMPORT.finditer(code)]
def words(t): return ' '.join(re.sub(r'[()]', '', w) for w in re.findall(r"[\w']+(?:\.[\w']+)*|\([^\w\s(),]+\)", t))

def places(repo, path):
    """(the name of a module in the program, the folders in which its imports
    are looked for)
    """
    root, path = folder(repo), main_of(repo, path); m = re.search(r'(?m)^\s*module\s+([\w.]+)', module(source(repo, path)).code); stem = os.path.splitext(path)[0]; n = (m[1] if m else os.path.basename(stem)).replace('.', '/')
    base = f'{root}/' + (stem[:-len(n)] if stem.endswith(n) else os.path.dirname(path) + '/')
    out = [base] + [f'{root}/tests/benchmarks/popl18/lib/'] * (repo == 'liquidhaskell') + [f'{root}/src/'] * os.path.isdir(f'{root}/src') + [f'{root}/liquid-vector/src/'] * ('vector-algorithms' in path) + shims()
    return m[1] if m else 'M' + re.sub(r'\W', '_', os.path.basename(stem)), out

def closure(repo, path):
    """[(name, file)] for a module and for those that it imports, without those
    of libraries; the module itself is first
    """
    name, where = places(repo, path); todo, seen = [(source(repo, path), name)], {}
    while todo:
        f, n = todo.pop(0)
        if n in seen: continue
        seen[n] = f
        for i in imports(plain(f)[1]):
            q = next((p + i.replace('.', '/') + e for p in where for e in ('.hs', '.lhs') if os.path.exists(p + i.replace('.', '/') + e)), None)
            if q and (not q.endswith('/Prelude.hs') or 'Liquid/Prelude' in q): todo.append((q, i))
    return list(seen.items())

def gather(repo, path, d):
    """writes a module and those that it imports into d; returns its name and
    [(name, file)] with the main one first, or None and a reason
    """
    mods = closure(repo, path); base = places(repo, path)[1][0]
    if os.path.isdir(f'{base}include'): shutil.copytree(f'{base}include', f'{d}/include')
    if os.path.isdir(f'{base}cbits'): shutil.copytree(f'{base}cbits', f'{d}/cbits')
    for n, f in mods:
        asked, code = plain(f)
        if {'TemplateHaskell', 'QuasiQuotes'} & set(asked): return None, 'Template Haskell'
        if not re.search(r'(?m)^\s*module\s+[A-Z]', code): code = f'module {n} where\n{code}'
        to = under(d, n); os.makedirs(os.path.dirname(to), exist_ok=True); open(to, 'w').write(code); open(to + '.asked', 'w').write(', '.join(asked))
    return mods[0][0], mods

def planted(d, old, new):
    """replaces OLD, which has to occur once, in the program that is in d;
    returns the reason if it cannot
    """
    fs = [f for f in glob.glob(f'{d}/**/*.hs', recursive=True) if old in open(f).read()]; n = sum(open(f).read().count(old) for f in fs)
    if n != 1: return f'the text to change is there {n} times'
    s = open(fs[0]).read(); open(fs[0], 'w').write(s.replace(old, new))

# ---- the input of Translate.hs

def assumptions(mods):
    """the annotations that Liquid Haskell has for modules of libraries: [(name,
    file)]. Those for the Prelude and for GHC's modules apply to each program
    """
    root = f'{folder("liquidhaskell")}/src'; used = {i for _, f in mods for i in imports(module(f).code)} | {'Prelude'}; out = []
    for f in sorted(glob.glob(f'{root}/**/*_LHAssumptions.hs', recursive=True)):
        n = os.path.relpath(f, root)[:-len('_LHAssumptions.hs')].replace('/', '.')
        if n in used or n.startswith('GHC.'): out.append((f'{n}_LHAssumptions', f))
    return out

def fixities(t):
    for m in re.finditer(r'(?m)\binfix([lr]?)\s*(\d?)\s+([^\n{}@]+)', t):
        for o in re.split(r'\s*,\s*', m[3].strip()): yield m[1], m[2], o.strip('` ()')

DATA = re.compile(r'(data|newtype)\s+(?:\([^)]*\)\s*=>\s*|[A-Z]\w*\s+\w+\s*=>\s*)?([A-Z][\w\']*)((?:\s+(?:[a-z_][\w\']*|\([a-z]\w*\s*::[^()]*\)))*)\s*=')
def written_eq(mods):
    """whether the program has a handwritten instance of `Eq` for one of its
    types: `==` may then tell fewer values apart than `=` of the logic
    """
    out = False
    for n, f in mods:
        if n.startswith('Language.Haskell.Liquid'): continue
        M = module(f); inst = [c for c in M.decls if re.match(r'instance\b[^\n]*\bEq\b', c)]
        out = out or any((m := DATA.match(c)) and any(re.search(rf"\bEq\b[^\n]*(?<![\w']){m[2]}(?![\w'])", i) for i in inst) for c in M.decls)
    return out

def waived(M, name):
    """what the property claims about this program although the annotations of
    the module do not: that it terminates, or that it has a case for each
    argument
    """
    flags = ' '.join(t for k, _, t in M.notes if k == 'LIQUID'); of = lambda *ks: any(k in ks and name in ns for k, ns, _ in M.notes); out = []
    if re.search(r'--no-?termination', flags) and not re.search(r'--(total-Haskell|fullcheck)', flags) or of('lazy'): out.append('that it ends')
    if '--no-totality' in flags: out.append('that it has a case for each argument')
    checked = re.findall(r'--(?:checks|check-var)=(\S+?)["\s]', flags + ' ')
    if of('assume', 'ignore', 'fail') or checked and name not in checked: out = ['that its program meets the signature']
    return out

def records(mods):
    """a line with tabs for each annotation and each declaration of the modules,
    starting with the main module
    """
    out = []; one = lambda t: re.sub(r'\s*\n\s*', '\1', re.sub(r'\t', ' ', t.strip()))
    def aliases(n, M):
        for k, ns, t in M.notes:
            # `assume reflect f as g` adds nothing here: in the logic f is g,
            # but the program runs f, so f stays, and convert.py says what is
            # assumed about it
            if k in ('type', 'predicate', 'expression') and '=' in t: out.append(f'alias\t{n}\t{"type" if k == "type" else "term"}\t' + one(t))
    for n, f in mods:
        M = module(f); have = set(M.body); out.append(f'module\t{n}'); aliases(n, M)
        for c in M.decls:
            w = c.split()[0]
            if fam := re.match(r'(?:type|data)\s+(?:family|instance)\s+([A-Z][\w\']*)', c): out.append(f'odd\t{n}\t{fam[1]}')
            elif w in ('data', 'newtype'): out.append(f'hdata\t{n}\t' + one(c[len(w):])); have |= {x.strip('()') for l in re.findall(r"[{,]\s*((?:(?:[a-z_][\w']*|\([^\w\s()]+\))\s*,\s*)*(?:[a-z_][\w']*|\([^\w\s()]+\)))\s*::", c) for x in re.split(r'\s*,\s*', l)}
            elif w == 'type': out.append(f'htype\t{n}\t' + one(c[4:]))
            elif w == 'class':
                have |= {x.strip('()') for l in re.findall(r"(?m)^\s+((?:[a-z_][\w']*|\([^\w\s()]+\))(?:\s*,\s*(?:[a-z_][\w']*|\([^\w\s()]+\)))*)\s*::", c) for x in re.split(r'\s*,\s*', l)}
            # the declarations of the program go first, since an annotation
            # takes precedence over them
            elif w.startswith('infix'): out += [f'fix\t{n}\t{s or "n"}\t{p or 9}\t{o}' for s, p, o in fixities(c)]
        for k, ns, t in M.notes:
            if k in ('data', 'newtype'): out.append(f'data\t{n}\t' + one(t))
            if k == 'constructor' and (o := next((d[2] for c in M.decls if (d := re.match(r"(data|newtype)\s+(?:[^=\n]*=>\s*)?([A-Z][\w']*)", c)) and re.search(rf"(?<![\w']){re.escape(ns[0])}(?![\w'])", c.split(d[2], 1)[1])), None)): out.append(f'constructor\t{n}\t{o}')
            # no premise is needed for a size not being below 0
            if k == 'invariant' and not re.fullmatch(r"\{\s*(\w+)\s*:[^|]*\|\s*\(?\s*(\(?\w+ \1\)?\s*>=\s*0|0\s*<=\s*\(?\w+ \1\)?)\s*\)?\s*\}", t.strip()): out.append(f'invariant\t{n}\t{one(t)}')
            if k == 'measure' and '::' in t: out += [f'measure\t{n}\t{x}\t{one(t)}' for x in ns]
            if k in ('class', 'instance') and (m := re.match(r"measure\s+([\w']+)\s*::\s*(.*)", t, re.S)): out.append(f'{k[0]}measure\t{n}\t{m[1]}\t{one(m[2])}')
            # as in Liquid Haskell, where `infix` associates to the left
            if k.startswith('infix'): out += [f'fix\t{n}\t{s or "l"}\t{p or 9}\t{o}' for s, p, o in fixities(f'{k} {t}')]
        for c in M.decls:
            if m := re.match(r'instance\s+(?:[^=\n]*=>\s*)?(?:[A-Z]\w*\.)*([A-Z]\w*)\s+([A-Z][\w\']*|\[\]|\([A-Z][\w\' ]*\))\s*(where|$)', c): out.append(f'inst\t{m[1]}\t{m[2]}')
        out += [f'type\t{n}\t{x}\t{one(t)}' for x, t in {**M.found, **M.hsig}.items()] + [f'values\t{n}\t' + ' '.join(sorted(have))]
        for m in IMPORT.finditer(M.code):
            some = m[6].strip().startswith('('); out.append(f'import\t{n}\t{m[2]}\t{m[4] or m[2]}\t{"qualified" if m[1] or m[3] else "open"}\t{("hiding" if m[5] else "only") if some else "all"}\t{words(m[6]) if some else ""}')
        if h := HEAD.search(M.code): out.append(f'exports\t{n}\t' + ' '.join(['module:' + x for x in re.findall(r'\bmodule\s+([\w.]+)', h[2])] + words(re.sub(r'\bmodule\s+[\w.]+', '', h[2])).split()))
    if written_eq(mods): out.append('equality')
    for n, f in assumptions(mods): out.append(f'module\t{n}'); aliases(n, module(f))
    return out
