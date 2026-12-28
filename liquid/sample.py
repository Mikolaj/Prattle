#!/usr/bin/env python3
"""Makes the sample of the converted examples for the tier `ci`: the lines of
tests/tiers.list between the two remarks that name this script.

usage: python3 -I sample.py [write]

Without an argument it prints the lines. With `write` it puts them into
tests/tiers.list; the planted case `sample` of convert.py is red if other
lines are there.

The sample follows a rule, so that no choice is made by hand. For each folder
of list.tsv, with right and wrong modules separate, it takes the module
with at most TEN examples whose address, REPOSITORY/FILE, has the smallest
SHA-256.

Some modules are left out, so that the tier needs nothing that `make.sh
fetch` gets, and takes about a quarter of an hour of one CPU:

- the modules of a repository that states no license, which the kit does not
have;

- those that import, directly or through one of their modules, one of
FETCHED, a package that is not installed by what `cabal test` needs
(`prettyprinter` is, by `tasty` and `optparse-applicative`);

- those of LATE. For these the survey of the functions, which programs.py
runs, did not finish within its 120 s, or they took more than 30 s for other
reasons.

The modules of a folder with a dot in its name are left out too, since the
test program takes the dot for the end of a word.
"""
import collections, hashlib, os, re, sys
here = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, here); os.environ.setdefault('MADE', f'{here}/../made')
import gather
TIERS = f'{here}/../tests/tiers.list'; TEN = 10
BEGIN, END = '# by liquid/sample.py: one module of each folder of examples, right and wrong ones apart\n', '# up to here by liquid/sample.py\n'

FETCHED = re.compile(r'Data\.(Vector|Hashable)\b|Text\.PrettyPrint\.ANSI\.Leijen'); LATE = ('verified_string_matching/', 'co-liquid/src/Paper/Section3.hs', 'liquidhaskell/tests/benchmarks/popl18/nople/pos/Fibonacci.hs')

def ready(m):
    """whether GHC has, without `fetch`, all that this module imports"""
    mods = gather.closure(*m.split('/', 1)); names = {n for n, _ in mods}; return not any(FETCHED.match(i) and i not in names for _, f in mods for i in gather.imports(gather.plain(f)[1]))

def sample():
    free = {l.split('\t')[0] for l in open(f'{here}/sources.tsv').read().split('\n')[1:] if l and l.split('\t')[4] != 'none stated'}; kinds, size, named = {}, collections.Counter(), set()
    for l in open(f'{here}/list.tsv').read().split('\n')[1:]:
        if not l: continue
        _, right, repo, path, name = l.split('\t')[:5]; m = f'{repo}/{path}'; size[m] += 1
        if name != '*': named.add(m)
        if repo in free and '.' not in os.path.dirname(m): kinds.setdefault((os.path.dirname(m), right), []).append(m)
    chosen = {next((m for m in sorted(ms, key=lambda m: hashlib.sha256(m.encode()).hexdigest()) if size[m] <= TEN and not m.startswith(LATE) and ready(m)), None) for ms in kinds.values()} - {None}
    # for a wrong module without a name nothing is run on the machine, and a
    # word that matches no test is red
    return ''.join(f'ci liquid-{k}.{m.split(".")[0]}\n' for m in sorted(chosen) for k in ['property'] + ['program'] * (m in named))

def there():
    """the lines that tiers.list has now, or None"""
    m = re.search(re.escape(BEGIN) + '(.*?)' + re.escape(END), open(TIERS).read(), re.S); return m and m[1]

if __name__ == '__main__':
    if sys.argv[1:] == ['write']:
        s, old = open(TIERS).read(), there()
        if old is None: sys.exit(f'tests/tiers.list does not have the two lines {BEGIN}{END}')
        s = s.replace(BEGIN + old + END, BEGIN + sample() + END); open(TIERS, 'w').write(s)
    else: print(sample(), end='')
