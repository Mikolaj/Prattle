#!/usr/bin/env python3
"""Finds the texts that say what the verdict on a program means, and checks
whether they are the ones that were accepted. promises.record has a line for
each, `PROGRAM HASH TEXT`. prove.sh runs this script.

usage: texts.py PROGRAM TREE ABOUT REVISION [accept]

TREE is the kit's tree. ABOUT says in words, without a hash, what the verdict
is about. REVISION is a hash of Rattle.

It prints eight characters that stand for all these texts and the
Haskell. Then it prints what is not as it was accepted, and for a new text
the other programs for which it is on record.

It begins with all of main.rt, and follows what is imported there:

- `Rattle.program` is shell/;

- for another crate of ours all its specs/ and lemmas/ count;

- a module `Deep.M` is one of the tree;

- of Rattle's files, each one that a text of ours names has a line, and the
rest is in REVISION.

A Rattle text may name a crate of ours otherwise than in a call `CRATE::f(`,
and that crate may then give it a type. What a clause says about a type
depends on the model and the invariant of the type. So all of the crate's
src/ counts then, and what is named there. A Rattle text that includes
another file by its path has no verdict.

For a module of the tree only the statement counts. This is the part above a
line `-- ---- the proof`, if there is such a line and no word for a statement
comes after it. An import is followed if a name that it brings occurs in
the statement. An argument that an import passes to a module counts if the
statement of that module has the parameter. Where the script is not sure, it
follows.

Last come the texts that write down the Core, from which the module `Program`
is made.
"""
import glob, hashlib, os, re, sys
program, made, about, revision, *accept = sys.argv[1:]; tree = f'{made}/antt/src'; here = os.path.dirname(os.path.abspath(__file__)); kit = os.path.dirname(here); rattle = os.environ['R']
word = r"[^\s(){}⦃⦄,.\[\];]+"; found, seen, odd = {}, {}, []; crates = os.listdir(f'{here}/crates')

def module(name):
    """the file of a module of the tree, and the name under which it is recorded"""
    for d in ('trusted', 'checked/tree'):
        if os.path.exists(f'{kit}/{d}/{name}.antt') and not (name == 'Mono' and os.path.exists(f'{tree}/Own.antt')): return f'{kit}/{d}/{name}.antt', f'{d}/{name}.antt'
    return f'{tree}/{name}.antt', f'{name}.antt, as printed in the tree'

def read(path):
    """the imports of the statement: whether each is `pub`, its module,
    arguments and names; the other words of the statement; the parameters of
    the module
    """
    if path in seen: return seen[path]
    s = open(path).read(); statement, _, proof = s.partition('\n-- ---- the proof')
    if re.search(r'(?m)^\s*(?:abbrev|unfoldable|data|record) pub\b|\bpub\b.*\bType\b', proof): statement = s
    lines, blocks = [l.split('--')[0].rstrip() for l in statement.split('\n')], []
    for l in lines:  # a line that is indented further belongs to the line above
        if blocks and l.strip() and len(l) - len(l.lstrip()) > blocks[-1][0]: blocks[-1][1] += ' ' + l.strip()
        elif l.strip(): blocks.append([len(l) - len(l.lstrip()), l.strip()] if re.match(r'\s*(pub )?(from|use|mod) ', l) else [999, l.strip()])
    imports, words, parameters = [], set(), set()
    for _, b in blocks:
        if m := re.match(r'(pub )?(?:from|use) (?:package\.)?(\S+)(.*?)(?: (?:use|as) (.*))?$', b): imports.append((m[1], m[2], re.findall(word, m[3]), [x.split(' as ')[-1].strip() for x in (m[4] or '*').split(',')]))
        elif re.match(r'mod \S+ .*where$', b): parameters |= {w for g in re.findall(r'[({⦃]([^:(){}⦃⦄]*) :', b) for w in g.split()}
        else: words |= set(re.findall(word, b)); imports += [('pub', x, [], ['*']) for x in re.findall(r'(?:Rattle|Deep)\.[\w.]+', b)]
    while True:
        live = [i for i in imports if i[0] or '*' in i[3] or any(j[1].split('.')[0] in i[3] for j in imports) or any(p in w for n in i[3] for p in n.split('◌') if p for w in words)]; more = set(words)
        for _, m, arguments, _ in live:
            of = module(m[5:])[0] if m[:5] == 'Deep.' and m != 'Deep.Program' else None
            more |= {a for a in arguments if not of or a not in read(of)[2] or a in read(of)[1]}
        if more == words: break
        words = more
    seen[path] = live, words, parameters; return seen[path]

def add(path, name): found[name] = hashlib.sha256(open(path, 'rb').read()).hexdigest()[:16]
def follow(m):
    top, _, rest = m.partition('.')
    if top == 'Deep' and rest.split('.')[0] != 'Program': text(*module(rest.split('.')[0]))
    if top != 'Rattle': return
    crate, *place = rest.split('.'); ours = f'{here}/shell' if crate == 'program' else f'{here}/crates/{crate}'; parts = {'specs': ['specs', 'lemmas'], 'types': ['src']}
    if os.path.isdir(ours): return [text(f, os.path.relpath(f, kit)) for d in parts.get((place + [''])[0], ['src', 'specs', 'lemmas', 'proofs']) for f in sorted(glob.glob(f'{ours}/{d}/**/*', recursive=True)) if os.path.isfile(f)]
    folder = 'examples/zlib/cli' if crate == 'cli' else f'library/{crate}'; add(f'{rattle}/{folder}/{"/".join(place)}.antt', f'Rattle: {folder}/{"/".join(place)}.antt')
def named(path, name):
    """what a Rattle text names, except in comment lines"""
    s = re.sub(r'(?m)^\s*//.*', '', open(path).read()); own = 'program' if name.endswith('/main.rt') else os.path.relpath(path, f'{here}/crates').split('/')[0]
    if re.search(r'#!?\[[^\]]*\bpath\s*=|\binclude\w*\s*!', s): odd.append(f'{name} includes a file by its path, which no list has')
    uncalled = lambda c: re.search(rf'(?<![.\w]){c}\b', re.sub(rf'(?<![.\w]){c}::[a-z_]\w*\(', '(', s))
    return re.findall(r'(?:Rattle|Deep)\.[\w.]+', s) + [f'Rattle.{own}.specs' for _ in re.findall(r'(?<![.\w])specs\.', s)[:1]] + [f'Rattle.{c}.types' for c in crates if uncalled(c)]
def text(path, name):
    if name in found: return
    add(path, name)
    for m in [i[1] for i in read(path)[0]] if path.endswith('.antt') else named(path, name): follow(m)

text(f'{here}/crates/{program}/main.rt', f'rattle/crates/{program}/main.rt')
for f in sorted(os.listdir(f'{kit}/trusted')): add(f'{kit}/trusted/{f}', f'trusted/{f}')
for f in ['core.sh', 'PrintFields.hs'] + [f'versions/{n}.hs' for m in re.findall(r'not proved: that ([\w ]+) does', about) for n in m.split()]: add(f'{kit}/checked/{f}', f'checked/{f}')
found["Rattle's compiler, its logic, its library with all proofs, and the options with which it was proved"] = revision; found[about] = '-'
record = f'{here}/promises.record'; lines = open(record).read().splitlines(); now = [f'{program} {h} {n}' for n, h in found.items()]
was, others = {}, {}
for l in lines:
    p, h, n = (l.split(' ', 2) + ['', ''])[:3]
    if p == program: was.setdefault(n, []).append(h)
    elif h not in ('-', ''): others.setdefault(h, {})[p] = 1
def also(n): return f' (the same text is on record for {", ".join(others[found[n]])})' if found[n] in others else ''
odd += [f'two lines for {n}' for n in was if len(was[n]) > 1] + [f'{n} has changed{also(n)}' for n in found if len(was.get(n, [])) == 1 and was[n] != [found[n]]] + [f'new: {n}{also(n)}' for n in found if n not in was] + [f'no more: {n}' for n in was if n not in found]
print(hashlib.sha256('\n'.join(sorted(now) + [l for l in open(f'{made}/from.program') if not re.search(' (plugin|core.sh)$', l)]).encode()).hexdigest()[:8], '; '.join(odd))
if accept: open(record, 'w').write('\n'.join([l for l in lines if l.split(' ')[0] != program] + now) + '\n')
