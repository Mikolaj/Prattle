#!/usr/bin/env python3
"""Checks that each module of the library was printed in the language in which
GHC built it. GHC's interface files do not say the language, but they have
the type of every definition, and print.sh has GHC compile each module again,
which leaves an interface too. So every name that is in both interfaces has
to have the same declaration in both, with all foralls and kinds.

It also compares what the cabal files require of GHC for these libraries
beyond the language with fields.record, since print.sh has only some of it,
copied by hand. It ends with 1 if something differs.

usage: language.py [FOLDER [MODULE..]]

FOLDER has the .hi files that print.sh left, by default MADE/work/o.
"""
import os, re, subprocess, sys
from concurrent.futures import ThreadPoolExecutor
here = os.path.dirname(os.path.abspath(__file__)); kit = here + '/..'; made = os.path.abspath(os.environ.get('MADE') or f'{kit}/made'); tree = os.environ.get('GHC_TREE') or f'{kit}/../ghc'
folder = sys.argv[1] if sys.argv[1:] else f'{made}/work/o'; units = os.listdir(f'{made}/hi'); ghc = f'{tree}/_build/stage1/bin/ghc'; bad = 0
if not os.path.isdir(folder): sys.exit(f'STOP: there is no {folder}, which make.sh creates when it prints the library: delete MADE/stamps/library and run make.sh')
def declarations(f):
    """name -> its declaration, without what the optimiser adds: for the names
    that the module exports, for its types and classes, and for its instances
    """
    r = subprocess.run([f'{kit}/checked/on', ghc, '--show-iface', f, '-dppr-cols=1000000', '-fprint-explicit-foralls', '-fprint-explicit-kinds', '-fprint-explicit-runtime-reps'], capture_output=True, text=True)
    if r.returncode: return None
    out = {}; exports = set(re.findall(r'[^\s{}|,]+', re.search(r'(?ms)^exports:\n(.*?)^\S', r.stdout)[1]))
    for block in re.split(r'(?m)^[0-9a-f]{32}\n', r.stdout)[1:]:
        # rules and warnings follow the last declaration, without indentation
        ls = [l for l in block.split('\n') if l.startswith('  ')]
        for i, l in enumerate(block.split('\n')):
            if l and not l.startswith('  '): ls = block.split('\n')[:i]; break
        text = re.sub(r"\['GHC\.Internal\.Types\.\w+\]", '', ' '.join(l.strip() for l in ls if not re.match(r'  \[[A-Z]', l))); text = re.sub(r'\s+', ' ', re.split(r' Unfolding: | \{- ', text)[0]).strip()
        m = re.match(r'(?:type|newtype|data|class|type family|data family|pattern|axiom) .*? (?=::|=|where)|(\S+) ::', text); name = m[1] or m[0] if m else text[:60]
        if name in exports or not re.match(r'\S+ ::', text) or text.endswith(' DFunId'): out[name] = text
    return out
mods = sys.argv[2:] or sorted(f[:-3] for f in os.listdir(folder) if f.endswith('.hi'))
def one(m):
    # the file names in these two packages up to 9.12, as in
    # trusted/PrintNames.hs
    f = m.replace('.', '/'); older = {'ghc-prim': f.replace('GHC/Internal/', 'GHC/'), 'ghc-bignum': f.replace('GHC/Internal/Bignum/', 'GHC/Num/')}
    theirs = next((p for u in units if os.path.exists(p := f'{made}/hi/{u}/{older.get(u, f)}.hi')), None)
    if not theirs or not os.path.exists(f'{folder}/{m}.hi'): return m, None, None
    return m, declarations(theirs), declarations(f'{folder}/{m}.hi')
count = [0, 0, 0]
with ThreadPoolExecutor(len((os.environ.get('CPUS') or '0').split(','))) as pool:
    for m, a, b in pool.map(one, mods):
        if a is None or b is None: print('NOT COMPARED:', m); bad += 1; continue
        both = [n for n in a if n in b]; diff = [n for n in both if a[n] != b[n]]; count[0] += 1; count[1] += len(both); count[2] += len(diff)
        for n in diff[:3]: print(f'ANOTHER TYPE: {m} | GHC built {a[n][:200]} | printed {b[n][:200]}')
        if len(diff) > 3: print(f'   and {len(diff) - 3} more of {m}')
        bad += len(diff)
asked = []
for u in ('ghc-internal', 'ghc-prim', 'ghc-bignum', 'transformers', 'containers'):
    for f in (f'{tree}/libraries/{u}/{u}.cabal', f'{tree}/libraries/{u}/{u}.cabal.in', f'{tree}/libraries/{u}/{u}/{u}.cabal'):
        if not os.path.exists(f): continue
        ls = re.sub(r'(?m)--.*$', '', open(f).read()).split('\n')
        for i, l in enumerate(ls):
            k = re.match(r'(\s*)(default-language|default-extensions|ghc-options|cpp-options)\s*:(.*)', l, re.I)
            if k: j = i + 1; vs = k[3].split()
            else: continue
            while j < len(ls) and (not ls[j].strip() or len(ls[j]) - len(ls[j].lstrip()) > len(k[1])): vs += ls[j].split(); j += 1
            under = next((x.strip() for x in reversed(ls[:i]) if x.strip() and len(x) - len(x.lstrip()) < len(k[1])), '')
            asked.append(f'{u} | {k[2].lower()} | {" ".join(vs).strip(",")} | under {under}')
        break
version = subprocess.run([ghc, '--numeric-version'], capture_output=True, text=True, check=True).stdout.strip()
known = [l.split(' | only ')[0] for l in open(f'{here}/fields.record').read().splitlines() if l and l[0] != '#' and l.partition(' | only ')[2] in ('', version)]
for l in asked:
    if l not in known: print('NEW, check whether print.sh has to pass it to GHC:', l); bad += 1
for l in known:
    if l not in asked: print('GONE from the cabal files:', l); bad += 1
print(f'language: {count[0]} modules, {count[1]} declarations in both, {count[2]} with another type; {len(asked)} fields of cabal files; {"as expected" if not bad else f"{bad} NOT AS EXPECTED"}'); sys.exit(bad > 0)
