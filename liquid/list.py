#!/usr/bin/env python3
"""Writes the frozen list of examples of Liquid Haskell, list.tsv, from clones
of the repositories in sources.tsv.

usage: python3 -I list.py CLONES

CLONES has one folder for each repository, at the commit that sources.tsv
names. That file is written by hand.

These count as examples: a function or theorem at the left margin with an
explicit signature in `{-@ .. @-}` and with a program below it, in a module
that Liquid Haskell accepts; and a module or function that Liquid Haskell has
to reject.
"""
import hashlib, os, re, subprocess, sys
here = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, here)
import lh
CLONES = os.path.abspath(sys.argv[1])

# the groups of the test suite, by the names that it uses. Left out are
# parser-pos, parsing-errors, names-*, name-resolution-pos, import-cli, errors,
# Diff, typed-holes, plugin-package-pos and refcore, which each test a stage of
# the tool (its parser, its scopes, its messages), and benchmark-text, which the
# suite does not build.
UNIT = 'unit-pos-1 unit-pos-2 unit-pos-3 unit-pos-4 unit-pos-5 basic-pos absref-pos class-pos datacon-pos measure-pos ple-pos reflect-pos relational-pos rankN-pos terminate-pos pattern-pos typeclass-pos'.split()
WRONG = 'unit-neg basic-neg absref-neg class-neg datacon-neg measure-neg ple-neg reflect-neg relational-neg terminate-neg typeclass-neg'.split()
PAPERS = {'benchmark-esop2013': 'esop13', 'benchmark-icfp15-pos': 'icfp15', 'benchmark-icfp15-neg': 'icfp15', 'prover-nople-pos': 'popl18', 'prover-nople-neg': 'popl18', 'prover-ple-pos': 'popl18',
          'prover-foundations': 'foundations', 'benchmark-cse230': 'cse230', 'benchmark-stitch-lh': 'stitch', 'benchmark-bytestring': 'bytestring', 'benchmark-vector-algorithms': 'vector-algorithms'}
WRONG_PAPERS = {'benchmark-icfp15-neg', 'prover-nople-neg'}
# refused, though the suite does not mark it: it imports a module that is
# refused first, so the suite never reaches it. x - 1 is not a valid second part
# of a pair whose first part is x
REFUSED = {('liquidhaskell', 'tests/datacon/neg/Data02.hs', 'test4')}
# the heads of these files name another repository, or say that the text is by
# another author, and no license for them is known here
NO_LICENSE = {('liquidhaskell', f'tests/{f}.hs') for f in ('pos/WBL0', 'datacon/neg/Date', 'pos/StackMachine', 'neg/Revshape', 'pos/ZipSO', 'pos/BinarySearch')}
NOT_EXAMPLES = re.compile(r'(^|/)(ProofCombinators|Setup|Main|Doctest|Listing|ExampleKvServer|Test)\.hs$')

def modules():
    "(body, right or wrong, repository, path inside it)"
    lhs = f'{CLONES}/liquidhaskell/tests'; groups = lh.cabal_groups(f'{lhs}/tests.cabal')
    for g, body in [(g, 'suite') for g in UNIT + WRONG] + list(PAPERS.items()):
        for m in groups[g]['mods']:
            f = next((f'{d}/{m.replace(".", "/")}{e}' for d in groups[g]['dirs'] for e in ('.hs', '.lhs') if os.path.exists(f'{lhs}/{d}/{m.replace(".", "/")}{e}')), None)
            if f: yield body, 'wrong' if g in WRONG or g in WRONG_PAPERS else 'right', 'liquidhaskell', f'tests/{f}'
            else: print(f'no file for {g} {m}', file=sys.stderr)
    def walk(repo, sub, body, skip=None):
        for r, ds, fs in os.walk(f'{CLONES}/{repo}/{sub}'):
            ds[:] = sorted(d for d in ds if d not in ('.git', 'old', 'todo'))
            for f in sorted(fs):
                p = os.path.relpath(f'{r}/{f}', f'{CLONES}/{repo}')
                if f.endswith(('.hs', '.lhs')) and not (skip and re.search(skip, p)): yield body, 'right', repo, p
    yield from walk('liquidhaskell-tutorial', 'src', 'tutorial')
    yield from walk('verified_string_matching', 'src', 'haskell17')
    yield from walk('EquationalReasoningInLiquidHaskell', 'src', 'haskell18')
    yield from walk('RTick', '.', 'popl20')
    yield from walk('co-liquid', 'src/Paper', 'haskell22-co')
    yield from walk('propositional-equality', '.', 'haskell22-eq')
    yield from walk('cbcast-lh', 'lib', 'ifl22')
    yield from walk('liquid-meta', 'src', 'popl24')

def squeezed(s): return re.sub(r'\s+', '', s)
def digest(s): return hashlib.sha256(s.encode()).hexdigest()[:10]
def stub(body):
    """whether the right side is only `undefined` or an error"""
    sides = re.findall(r'(?m)(?<![=<>!/:|&.+*-])=(?![=<>&|])\s*([^\n]*(?:\n\s+[^\n]*)*)', body)
    return bool(sides) and all(re.fullmatch(r'(undefined|error\s+"[^"]*"|\(error\s+"[^"]*"\))\s*(where\s*)?', s.strip()) for s in sides)

def spoken_of(M, t):
    """the programs of the module that a statement names, and those that they
    name in turn
    """
    out, todo = {}, [t]
    while todo:
        for w in set(re.findall(r"[A-Za-z_][\w']*|[-!#$%&*+./<=>?@\\^|~:]+", todo.pop())):
            if w in M.body and w not in out: out[w] = M.body[w]; todo.append(M.body[w])
    return ''.join(out[w] for w in sorted(out))

def main():
    rows, seen, left, none = [], {}, {}, 0
    def out(why): left[why] = left.get(why, 0) + 1
    for body, right, repo, path in modules():
        if NOT_EXAMPLES.search(path): out('a module of the tool or of a build'); continue
        if (repo, path) in NO_LICENSE: out('a module whose license is not here'); continue
        M = lh.Module(f'{CLONES}/{repo}/{path}'); text = squeezed(re.sub(r'\bmodule\b.*?\bwhere\b', '', M.code, count=1, flags=re.S) + ''.join(t for _, _, t in M.notes))
        # the suite marks each module that has to be rejected with an option in
        # the module
        right = 'wrong' if any(k == 'LIQUID' and 'expect-' in t for k, _, t in M.notes) else 'right'
        if right == 'wrong':
            h = digest(text)
            if h in seen: out('a wrong module with the text of another'); continue
            seen[h] = 1; rows.append((body, 'wrong', repo, path, '*', 'module', digest(open(M.path, 'rb').read().decode('latin-1')))); continue
        # the tutorial lists what it leaves to its readers in comments at the
        # head of a lesson, `-- {-@ ignore F @-}`: Liquid Haskell refuses these
        # until they are solved
        marked = {n for k, ns, _ in M.notes + M.marked if k == 'fail' for n in ns} | {n for k, ns, _ in M.marked if k == 'ignore' for n in ns} | {n for r, p, n in REFUSED if (r, p) == (repo, path)}; ignored = M.named('ignore'); sigs = {}
        relational = [t for k, _, t in M.notes if k == 'relational']
        for t in relational:
            a = re.match(r'\s*(\S+)\s*~\s*(\S+)', t); rows.append((body, 'right', repo, path, a[1] + '~' + a[2], 'relational', digest(squeezed(t))))
        for k, ns, t in M.notes:
            if k == 'sig':
                for n in ns: sigs.setdefault(n, t)
        assumed = M.named('assume')
        for n in sorted(marked - set(sigs)): 
            if n in M.body: sigs[n] = ''
        got = 0
        for n, t in sigs.items():
            if n not in M.body: out('a signature without a definition at the left margin'); continue
            if n in assumed: out('assumed'); continue
            if stub(M.body[n]): out('the program is `undefined` or an error'); continue
            if n in ignored and n not in marked: out('Liquid Haskell is told to ignore it'); continue
            kind = 'theorem' if lh.is_theorem(t, M.hsig.get(n, '')) else 'function'
            # for a theorem the program is what its statement is about, not its
            # proof: with and without automation it is one example
            h = digest(n + squeezed(t) + squeezed(M.body[n] if kind == 'function' else spoken_of(M, t)))
            if h in seen: out('the same name, signature and program as another'); continue
            seen[h] = 1; got += 1
            rows.append((body, 'wrong' if n in marked else 'right', repo, path, n, kind, h))
        none += not got and not relational
    with open(f'{here}/list.tsv', 'w') as f:
        f.write('body\tright\trepository\tfile\tname\tkind\tdigest\n')
        for r in rows: f.write('\t'.join(r) + '\n')
    print(f'{len(rows)} examples; {none} modules of right programs without an example')
    for w, n in sorted(left.items(), key=lambda x: -x[1]): print(f'left out: {n}: {w}')
    table = {}
    for r in rows: table.setdefault(r[0], {}).setdefault((r[1], r[5]), []).append(r)
    for b, t in table.items(): print(b, {f'{k[0]} {k[1]}': len(v) for k, v in sorted(t.items())}, 'modules', len({r[3] for v in t.values() for r in v}))
main()
