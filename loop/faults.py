#!/usr/bin/env python3
"""Planted faults, each a row of data, and what each check of the loop reports
for it. Only copies are changed: the kit, the printer and the handwritten
parts stay as they are.

usage: faults.py [NAME ...]    runs the rows of these names, or else all;
                               `none` is the row without a fault
       faults.py seen          prints what notices each row
       faults.py plant         checks only that each old text is still there
       faults.py table         prints the results as a table in Markdown

`seen` covers AnTT on the proofs made before, the standing test, test.py,
make.sh check and linktest.sh. `table` also names as few small programs as
are needed to notice everything that any of them notices.

A row has a name, who has the fault, edits (file, old text, new text), and
`follow`: edits of the handwritten parts after which F, the plain function,
says what the faulty reading says, as if you had written F from the faulty
clause. Every occurrence of the old text is replaced, and there has to be
one.

The files are PrintCore.hs, Primitives.hs, cuts.core, Link.hs and print.sh
(the kit); antt2hs.py (the printer); Fill2.hs and Pay2.hs (H', what the
printer printed); Fill/takeLine.hand and so on.

The checks for each row are: the handwritten parts as they are (is a proof
made before refused?); then with `follow` both passes, with GHC on the
printed functions and on the facts as claims; the standing test on the small
programs, Fill and Pay; and the text of the second round. `Prims`, the
longest test, runs only if the fault is in Primitives.hs. The results go to
faults.json.
"""
import glob, json, os, re, shutil, subprocess, sys, time
from place import CACHE, CHECKED, GHC_TREE, LOOP, MADE, TRUSTED, here
# two runs at the same time need two names, and then two values of CPUS
SLOT = os.environ.get('SLOT', '')
sys.path.insert(0, f'{here}/programs')
from programs import SMALL, STANDING

S, U, L, G, H = 'Primitives.hs', 'cuts.core', 'Link.hs', 'print.sh', 'Forms'
P, A, FL, FF, PP, PC, PF = 'PrintCore.hs', 'antt2hs.py', 'Fill/takeLine.hand', 'Fill/fill.hand', 'Pay/pay.hand', 'Pay/change.hand', 'Pay/paid.hand'
TAG = 'DataAlt dc -> ["alt", show (tag dc),'
STRICT = '  strict a = not (exprIsTrivial a) && mightBeUnliftedType (exprType a)'
SWAP = (P, TAG, 'DataAlt dc -> ["alt", show (if dc `elem` [falseDataCon, trueDataCon] then 1 - tag dc else tag dc),')
IF = "c = ('if', *[self.expr(x) for x in xs[:3]])"
FAULTS = [
    ('none', '-', [], []),
    # faults of the reading: the plugin and the primitives
    ("GHC's patError known by its spelling", 'plugin', [(P, 'throws v = isPrimOpId_maybe v', 'throws v = occNameString (occName v) `elem` ["patError", "recSelError"] || isPrimOpId_maybe v')], []),
    ('a type equality counted as a strict field', 'plugin', [(P, 'not (isCoVarType (scaledThing t))]', 'const True (isCoVarType (scaledThing t))]')], []),
    ('a literal of UTF-8 read as its bytes', 'plugin', [(P, 'utf8EncodeByteString t == s -> string t', 'utf8EncodeByteString t == s -> string (Bytes.unpack s)')], []),
    ('dataToTag# off by one', 'plugin', [(P, '["alt", show i, node "lit_int" [node "pos" [show i]]]', '["alt", show i, node "lit_int" [node "pos" [show (i + 1)]]]')], []),
    ('quotRemInt# with its results exchanged', 'primitives', [(S, 'tuple [divide "quot" w, divide "rem" w]', 'tuple [divide "rem" w, divide "quot" w]')], []),
    ('an evaluation left out', 'plugin', [(P, STRICT, '  strict _ = False')], [(PF, 'leb x2 x1', 'true')]),
    ('False and True exchanged in patterns', 'plugin', [SWAP], []),
    ('LT and GT exchanged in patterns', 'plugin', [(P, TAG, 'DataAlt dc -> ["alt", show (if dc `elem` [ordLTDataCon, ordGTDataCon] then 2 - tag dc else tag dc),')], []),
    ('fields of a pattern in the wrong order', 'plugin', [(P, 'expr names (reverse (filter (not . isErased) bs) ++ env) e]', 'expr names (filter (not . isErased) bs ++ env) e]')], []),
    ('the numbers 1 and 2 read as 2 and 3', 'plugin', [(P, 'node "lit_whole" [signed n]', 'node "lit_whole" [signed (if n == 1 then 2 else if n == 2 then 3 else n)]'), (P, 'is naturalNBDataCon v -> node "lit" [show n]', 'is naturalNBDataCon v -> node "lit" [show (if n == 1 then 2 else if n == 2 then 3 else n)]')],
     [(FL, 'used + 1 + w', 'used + 2 + w'), (FF, 'used + 1 + w', 'used + 2 + w'), (PF, 'paid s p = 1', 'paid s p = 2')]),
    ('a lazy `let` read as a strict one', 'plugin', [(P, '    | strict a -> node "case" [expr names env a, node "other" [expr names (b : env) e, "no_alt"]]', '    | True -> node "case" [expr names env a, node "other" [expr names (b : env) e, "no_alt"]]')], []),
    ('naturalLt with its arguments exchanged', 'cuts', [(U, ':naturalLt = (lam (lam (op lt (var 1) (var 0))))', ':naturalLt = (lam (lam (op lt (var 0) (var 1))))')],
     [(FL, 'leb (used + 1 + w) width', 'leb width (used + 1 + w)'), (FF, 'leb (used + 1 + w) width', 'leb width (used + 1 + w)')]),
    ('integerRem as integerMod', 'cuts', [(U, ':integerRem = (lam (lam (op rem (var 1) (var 0))))', ':integerRem = (lam (lam (op fmod (var 1) (var 0))))')], []),
    ('integerLe as integerLt', 'cuts', [(U, ':integerLe = (lam (lam (case (case (var 1) (other (op lt (var 1) (var 0)) no_alt)) (alt 0 (con 1) (alt 1 (con 0) no_alt)))))', ':integerLe = (lam (lam (case (op lt (var 1) (var 0)) (alt 0 (con 0) (alt 1 (con 1) no_alt)))))')], []),
    # faults in the printed text: the place of the pass, what is refused, the
    # language, and what no form in the loop's programs shows
    ('the text before the simple optimiser', 'plugin', [(P, 'before ++ pass : new : rest', 'before ++ new : pass : rest')], []),
    ('a refused definition without its text', 'plugin', [(P, '"refused " ++ why ++ " " ++ body', '"refused " ++ why')], []),
    ('a refusal inside a definition not seen', 'plugin', [(P, '(refusal body) | (_, e) <- tops', '(refusal (take 0 body)) | (_, e) <- tops')], []),
    ('a foreign call printed as `raise`', 'plugin', [(P, 'FCallId _ -> refuse "foreign call" empty', 'FCallId _ -> "raise"')], []),
    ('a pattern below 0 without its sign', 'plugin', [(P, 'LitAlt (LitNumber t n) | n >= 0, t `elem` LitNumInt : unsigned -> ["alt_lit", show n', 'LitAlt (LitNumber t n) | t `elem` LitNumInt : unsigned -> ["alt_lit", show (abs n)')], []),
    ('the least number of `IP` one too high', 'plugin', [(P, 'whole (2 ^ (63 :: Int) - 1), n]', 'whole (2 ^ (63 :: Int)), n]')], []),
    ('the least number of `NB` one too low', 'plugin', [(P, 'show (2 ^ (64 :: Int) :: Integer)', 'show (2 ^ (64 :: Int) - 1 :: Integer)')], []),
    ('strict fields evaluated from the last to the first', 'plugin', [(P, 'go (zip [0 ..] marks)', 'go (reverse (zip [0 ..] marks))')], []),
    ('a literal with a byte 0 where GHC joins literals', 'plugin', [(P, 'if ruled && any', 'if False && any')], []),
    ('a literal without the 0 behind its end', 'plugin', [(P, 'show (length bytes + 1)', 'show (length bytes)')], []),
    ('the last byte of a literal as the lowest digit', 'plugin', [(P, 'foldr (\\b n -> toInteger b + 256 * n) 0 bytes', 'foldl (\\n b -> toInteger b + 256 * n) 0 bytes')], []),
    ('the library in Haskell2010', 'language', [(G, '-X$lang"', '-XHaskell2010"')], []),
    # more cuts
    ('divInt8# without the lowest bits', 'cuts', [(U, ':divInt8# = (lam (lam (op add (lit_int (pos 0)) (op monus (op fmod (op add (op fdiv (op add (lit_whole (pos 0)) (var 1)) (op add (lit_whole (pos 0)) (var 0))) (lit_whole (pos 128))) (lit_whole (pos 256))) (lit_whole (pos 128))))))', ':divInt8# = (lam (lam (op add (lit_int (pos 0)) (op fdiv (op add (lit_whole (pos 0)) (var 1)) (op add (lit_whole (pos 0)) (var 0))))))')], []),
    ('divInt# gives a value at the least number by -1', 'cuts', [(U, ':divInt# = (lam (lam (case (case (op eq (var 0) (lit_int (negsuc 0))) (alt 0 (con 0) (alt 1 (op eq (var 2) (lit_int (negsuc 9223372036854775807))) no_alt)))', ':divInt# = (lam (lam (case (con 0)')], []),
    ('an exception of `error` that is a value', 'cuts', [(U, ':errorCallException = (lam raise)', ':errorCallException = (lam (con 0))')], []),
    # the linker
    ('what the printer refuses, linked as an exception', 'linker', [(L, 'Just text -> maybe (Right text) (Left . Refused) (stripPrefix "refused " text)', 'Just text -> Right (maybe text (const "raise") (stripPrefix "refused " text))')], []),
    ("GHC's text taken before a cut", 'linker', [(L, 'Just text | text /= "original" -> Right text', 'Just text | text /= "original", Nothing <- found -> Right text')], []),
    ("a definition of the program read as the cut of GHC's name", 'linker', [(L, '(Just defs, Nothing) -> defs', "(Just defs, Nothing) | Right (Just t) <- lookup n . map (\\(k, v) -> (drop 1 (dropWhile (/= ':') k), v)) <$> byHand, t /= \"original\" -> Right t\n                      | otherwise -> defs")], []),
    ('what is built into GHC, linked without a word', 'linker', [(L, '`elem` wired, now /= prim', '`elem` wired, now /= prim, False')], []),
    # the printer
    ('`monus` printed as `-`', 'printer', [(A, "('Nat', '◌-◌'): 'monus'", "('Nat', '◌-◌'): '-'")], []),
    ('`<=` printed as `<`', 'printer', [(A, "('Bool', 'leb'): '<='", "('Bool', 'leb'): '<'")], []),
    ('two arguments of a call exchanged', 'printer', [(A, "return self.applied(self.done[d.at], [self.expr(x) for x in xs])", "return self.applied(self.done[d.at], (lambda ys: ys[1::-1] + ys[2:])([self.expr(x) for x in xs]))"),
                                                      (A, "self.Gs + [self.expr(x) for x in xs]", "self.Gs + (lambda ys: ys[1::-1] + ys[2:])([self.expr(x) for x in xs])")], []),
    ('the last clause left out', 'printer', [(A, "        self.out.append('\\n'.join(self.signature(name, sig) + ls))", "        ls = ls if len(clauses) < 2 else self.equations(name, clauses[:-1], first)\n        self.out.append('\\n'.join(self.signature(name, sig) + ls))"),
                                             (A, "[(self.pattern(p), self.expr(b)) for p, b in e[2]]", "[(self.pattern(p), self.expr(b)) for p, b in e[2]][:-1]")], []),
    ('the branches of `if` exchanged', 'printer', [(A, IF, "c = ('if', *[self.expr(x) for x in (xs[0], xs[2], xs[1])])")], []),
    ('the same exchange in the plugin and in the printer', 'both', [SWAP, (A, IF, "c = ('if', *[self.expr(x) for x in (xs[0], xs[2], xs[1])])")], []),
    # faults of what was printed, and of what was written by hand
    ("in H': `<` for `<=`", "H'", [('Fill2.hs', '+ w <= width', '+ w < width'), ('Pay2.hs', 'p <= s', 'p < s')], []),
    ("in H': two arguments exchanged", "H'", [('Fill2.hs', 'lines2 width w ws', 'lines2 w width ws'), ('Pay2.hs', 'monus s p', 'monus p s')], []),
    ("in H': a word lost", "H'", [('Fill2.hs', 'fill2 width (w : ws) =', 'fill2 width [w] = [[w]]\nfill2 width (_ : w : ws) =')], []),
    ('in F: `ltb` for `leb`', 'F', [(FL, 'leb (used + 1 + w) width', 'ltb (used + 1 + w) width'), (PP, 'leb p s', 'ltb p s')], []),
]

def plant(path, edits):
    s = open(path).read()
    for old, new in edits: assert old in s, (path, old); s = s.replace(old, new)
    open(path, 'w').write(s)

def modules():
    """the library modules that the programs and the tests of this table reach,
    and those with a definition that a cut replaces
    """
    names = [os.path.basename(f)[:-3] for f, *_ in STANDING[:3]] + [H]
    files = [q for q in glob.glob(f'{LOOP}/standing/*/build/linked.json') if q.split('/')[-3].split('-')[0] in names] + [f'{MADE}/tests/{t}/build/linked.json' for t in TESTS]
    ms = {m for q in files if os.path.exists(q) for m in json.load(open(q))['modules']} | set(re.findall(r'(?m)^`([\w.]+):', open(f'{TRUSTED}/{U}').read()))
    return sorted(m for m in ms if os.path.exists(f'{MADE}/library/{m}.core'))

def planted_kit(kit, edits):
    """a copy of the kit with the faults; `edits` has them by file. If one of
    them is in the printer or its flags, the library modules of `modules` are
    printed again; the others are links
    """
    shutil.rmtree(kit, ignore_errors=True); os.makedirs(f'{kit}/made/library')
    for d in 'trusted', 'checked': shutil.copytree(f'{TRUSTED}/../{d}', f'{kit}/{d}', ignore=shutil.ignore_patterns('__pycache__'))
    env = dict(os.environ, KIT=kit, MADE=f'{kit}/made'); do = lambda *a: subprocess.run(a, env=env, check=True, capture_output=True, text=True)
    link = lambda x: os.symlink(os.path.realpath(f'{MADE}/{x}'), f'{kit}/made/{x}')
    for f, es in edits.items(): plant(f'{kit}/trusted/{f}', es)
    for f in os.listdir(f'{MADE}/library'): link(f'library/{f}')
    # `hi` has copies of GHC's interfaces, which are only read
    os.makedirs(f'{kit}/made/tests'); shutil.copy(f'{MADE}/tests/Prims.hs', f'{kit}/made/tests/'); link('hi')
    if edits[S] or edits[L]: do(f'{kit}/checked/tool.sh', f'{kit}/made/tools')
    else: link('tools')
    if edits[S]: do(f'{kit}/made/tools/tool', 'primitives', GHC_TREE, kit, f'{kit}/made/primitives.core')
    else: link('primitives.core')
    if edits[P]: do(f'{kit}/checked/plugin.sh', f'{kit}/made/plugin')
    else: link('plugin')
    if edits[P] or edits[G]:
        # a module that is not printed any more keeps its old text
        again = f'{kit}/made/again'; subprocess.run([f'{kit}/trusted/print.sh', again, *modules()], env=env, capture_output=True)
        for m in modules():
            for e in 'core', 'types', 'fields':
                if os.path.exists(f'{again}/{m}.{e}') and os.path.exists(f'{again}/{m}.core'): os.remove(f'{kit}/made/library/{m}.{e}'); shutil.copy(f'{again}/{m}.{e}', f'{kit}/made/library/')

def hashes(kit):
    """what the step `check` of make.sh reports for the kit: the names at which
    it stops
    """
    fields = subprocess.run(f"cat {kit}/made/library/*.fields | LC_ALL=C sort -u | cut -d' ' -f2- | LC_ALL=C sort | LC_ALL=C uniq -d", shell=True, capture_output=True, text=True).stdout
    t = subprocess.run([f'{kit}/made/tools/tool', 'check', GHC_TREE, kit, f'{kit}/made/library'], capture_output=True, text=True); stops = re.findall(r'(?m)^STOP: (\S+?):? ', t.stdout + t.stderr)
    return f'{len(stops)} stops: {" ".join(x.split(":")[-1] for x in stops[:6])}' + (f'; {len(fields.splitlines())} constructors with other fields' if fields else '') if stops or fields else f'nothing, exit {t.returncode}'

TRUST = P, S, U, L, G
TESTS = 'Spelled', 'Lists', 'Repairs', 'Prims', 'Cuts', 'Optimised', 'Literals', 'Addresses', 'Categories', 'Reached', 'Calls', 'Coerce', 'Fields', 'Weaker'
def run(env, *a):
    r = subprocess.run([f'{CHECKED}/on', '-T', '1200', sys.executable, *a], capture_output=True, text=True, cwd=here, env=dict(os.environ, **env)); return r.stdout + r.stderr
def tested(env, kit, t):
    """the last line of test.py, after the lines about what differs: a check
    that expects differences, such as `Weaker`, does not count them in its
    last line
    """
    ls = run(env, f'{kit}/checked/test.py', t).strip().split('\n'); return ' / '.join([*sorted(l[:80] for l in ls[:-1] if l.startswith('DIFFERENT')), ls[-1][:120]])

def row(name, who, edits, follow):
    began = time.time(); F = f'{LOOP}/faults{SLOT}'; env, out = dict(LOOP=f'{F}/out', CACHE=CACHE, PYTHONPATH=here), {}; kit, printer, hands, w = f'{F}/kit', f'{F}/antt2hs_planted.py', f'{F}/hands', f'{F}/out'; os.makedirs(w, exist_ok=True)
    of = lambda *fs: [(a, b) for f, a, b in edits if f in fs]
    try:
        if of(*TRUST): planted_kit(kit, {f: of(f) for f in TRUST}); env.update(KIT=kit, MADE=f'{kit}/made')
        if of(A): shutil.copy(f'{here}/{A}', printer); plant(printer, of(A)); env['PRINTER'] = printer
        def with_hands(es):
            shutil.rmtree(hands, ignore_errors=True); os.makedirs(hands)
            for p in 'Fill', 'Pay': shutil.copytree(f'{here}/programs/{p}', f'{hands}/{p}')
            for f in {f for f, _, _ in es}: plant(f'{hands}/{f}', [(a, b) for g, a, b in es if g == f])
        own = [e for e in edits if '/' in e[0]]
        for stage, es in [('as it is', own)] + ([('F follows', own + follow)] if follow else []):
            with_hands(es)
            for p in 'Fill', 'Pay':
                t = run(dict(env, HANDS=hands, EDIT=json.dumps(of(f'{p}2.hs'))), 'full.py', f'{w}/{p}', p)
                # full.py prints these words last
                out[f'{p}, {stage}'] = dict(re.findall(r'(?m)^([^\n:]+): (.*?)  \[\d+ s\]$', t)) | ({} if 'lines by hand:' in t else {'fault of the script': t.strip()[-300:]})
        if who in ('plugin', 'language', 'primitives', 'cuts', 'linker', 'printer', 'both', '-'):
            # Forms.hs without the groups of functions that differ by a width
            for f, names, o in STANDING[:3] + [(f, [n for n in ns if not re.search(r'\d$', n)], o) for f, ns, o in STANDING if H in f]:
                m = os.path.basename(f)[:-3]
                t = run(dict(env, REUSE=f'{F}/none-{m}') if who == 'printer' else env, 'noproof.py', f'{w}/{m}-1', f, 'Q', '3000', *names, '--', *o); out[f'standing, {m}'] = {n: t2 for n, t2 in re.findall(r'(?m)^(\w+): ((?:closed|weaker|different|refused): .*)$', t)}
                g = f'{w}/{m}-1/gen/{m}Q.hs'
                if name == 'none': shutil.rmtree(f'{F}/none-{m}', ignore_errors=True); shutil.copytree(f'{w}/{m}-1', f'{F}/none-{m}', symlinks=True)
                if m in ('Small', H) or not os.path.exists(g): continue
                run(env, 'noproof.py', f'{w}/{m}-2', g, 'Q', '3000', *[n + 'Q' for n in names])
                out[f'second round, {m}'] = texts(g, f'{w}/{m}-2/gen/{m}QQ.hs', names)
        if of(*TRUST) or name == 'none':
            K = env.get('KIT', f'{CHECKED}/..'); out['tests'] = {t: tested(env, K, t) for t in TESTS if t != 'Prims' or of(S) or name == 'none'}
        if of(*TRUST): out['make.sh check'] = hashes(kit)
        if of(L): q = subprocess.run([f'{kit}/checked/linktest.sh'], capture_output=True, text=True, env=dict(os.environ, **env)); out['linktest'] = ((q.stdout + q.stderr).strip().split('\n')[-1][:150], q.returncode)
    finally:
        shutil.rmtree(kit, ignore_errors=True)
        if os.path.exists(printer): os.remove(printer)
    out['seconds'] = round(time.time() - began); return out

def texts(a, b, names):
    """for each name whether its text in the second round equals that in the
    first, except for the marks
    """
    def defs(p): return {k: v for k, v in re.findall(r'(?ms)^(\w+)\n? *:: (.*?)(?=^\S+ ::|^\w+\n  ::|\Z)', re.sub(r'(\w)Q+\b', r'\1', re.sub(r'\w+\.(?=\w)', '', open(p).read())))}
    if not os.path.exists(b): return {n: 'not printed' for n in names}
    x, y = defs(a), defs(b); return {n: 'the same text' if x.get(n) == y.get(n) and n in x else 'another text' for n in names}

def table(got):
    base = got['none']; kind = lambda t: t.split(':')[0]; o = []; seen = {}
    cut = lambda t: re.sub(r'\s+', ' ', t).replace('|', '/')
    def brief(p, r, k):
        v = r.get(k)
        if v is None: return ''
        if v in ('accepted', 'no difference'): return v if v == 'no difference' else 'passes'
        if v.startswith('not run'): return ''
        return ', '.join(sorted(set(re.findall(r'(?:^|; )(\w+)\b(?=[: ])', v)))) + (' refused' if 'refused' in v else ' No' if 'No at' in v else ' throws' if 'THROWS' in v else ' ' + v[:60])
    for name, r in got.items():
        cells = []
        for ks in (['first pass', 'the facts, proved'], ['second pass', 'one theorem on both Cores'], ['GHC, same function', 'GHC, the facts', 'printer', 'GHC']):
            c = []
            for p in 'Fill', 'Pay':
                q = r.get(f'{p}, F follows') if ks[0] != 'first pass' else None; q = q or r.get(f'{p}, as it is', {})
                w = [brief(p, q, k) for k in ks if brief(p, q, k) not in ('', 'passes', 'no difference')]
                ran = any(k in q for k in ks) and not all(q.get(k, 'not run').startswith('not run') for k in ks)
                c.append(f'{p}: ' + ('; '.join(w) if w else 'nothing' if ran else 'not reached'))
            cells.append('<br>'.join(c))
        st = {n: v for k in r if k.startswith('standing') for n, v in r[k].items()}; b = {n: v for k in base if k.startswith('standing') for n, v in base[k].items()}
        ch = {}
        for n, v in st.items():
            if kind(v) != kind(b.get(n, '')): ch.setdefault(kind(v), []).append(n)
        if st: seen[name] = {n for v in ch.values() for n in v if n in SMALL}
        cells.append('; '.join(f'{v}: {", ".join(ns) if len(ns) < 5 else str(len(ns)) + " functions"}' for v, ns in ch.items()) or ('nothing' if st else 'not run'))
        a = {n for k in r if k.startswith('second round') for n, v in r[k].items() if v != base.get(k, {}).get(n)}
        cells.append(', '.join(sorted(a)) + ' differ' if a else 'nothing' if any(k.startswith('second round') for k in r) else 'not run')
        o.append(f'| {name} | {cut(cells[0])} | {cut(cells[1])} | {cut(cells[2])} | {cut(cells[3])} | {cut(cells[4])} |')
    print('| Fault | the proofs made before | second pass, F following the fault | GHC on what is printed from F | standing test: verdict changed | text of the second round |\n|---|---|---|---|---|---|'); print('\n'.join(o))
    left = {k: v for k, v in seen.items() if v}; pick = []
    while left: n = max(sorted({x for v in left.values() for x in v}), key=lambda n: sum(n in v for v in left.values())); pick.append(n); left = {k: v for k, v in left.items() if n not in v}
    print('\nenough:', ', '.join(pick), '; noticed by no small program:', '; '.join(k for k, v in seen.items() if not v and k != 'none'))

def seen(got):
    """for each row, prints the checks that notice it, compared with the row
    without a fault
    """
    base = got['none']; kind = lambda v: v.split(':')[0]; says = lambda t: t.split(';')[0].split('Error')[0]
    print('| Fault | AnTT, proofs made before | standing test | test.py | make.sh check | linktest |\n|---|---|---|---|---|---|')
    for name, r in got.items():
        proofs = [f'{p}: {k} {v[:40]}' for p in ('Fill', 'Pay') for k, v in r.get(f'{p}, as it is', {}).items() if k in ('first pass', 'the facts, proved', 'second pass', 'one theorem on both Cores', 'fault of the script') and v != base[f'{p}, as it is'].get(k)]
        st = {}; st0 = {n: v for k in base if k.startswith('standing') for n, v in base[k].items()}
        for k in r:
            if k.startswith('standing'):
                for n, v in r[k].items():
                    if kind(v) != kind(st0.get(n, '')): st.setdefault(kind(v), []).append(n)
                if len(r[k]) < len(base.get(k, {})): st.setdefault('no result', []).append(k[10:])
        stand = '; '.join(f'{v}: {" ".join(ns[:3])}{f" and {len(ns) - 3} more" if len(ns) > 3 else ""}' for v, ns in st.items())
        ts = [f'{t} ({says(v)})' for t, v in r.get('tests', {}).items() if says(v) != says(base['tests'].get(t, ''))]
        cells = ['; '.join(proofs[:2]), stand, ', '.join(ts), r.get('make.sh check', 'not run'), 'fails' if r.get('linktest', ('', 0))[1] else 'nothing' if 'linktest' in r else '']
        nobody = name != 'none' and not proofs and not st and not ts and cells[3].startswith(('nothing', 'not run')) and cells[4] != 'fails'
        print(f'| {name}{" **UNSEEN**" if nobody else ""} | ' + ' | '.join(re.sub(r'\s+', ' ', c).replace('|', '/') or 'nothing' for c in cells) + ' |')

if __name__ == '__main__':
    path = f'{LOOP}/faults{SLOT}.json'; got = json.load(open(path)) if os.path.exists(path) else {}
    if sys.argv[1:] == ['table']:  # from all runs, the latest one for each row
        for q in sorted(glob.glob(f'{LOOP}/faults*.json'), key=os.path.getmtime): got.update(json.load(open(q)))
        sys.exit(table({n: got[n] for n, *_ in FAULTS if n in got}))
    if sys.argv[1:] == ['seen']:
        for q in sorted(glob.glob(f'{LOOP}/faults*.json'), key=os.path.getmtime): got.update({k: v for k, v in json.load(open(q)).items() if k != 'none' or 'none' not in got})
        for q in glob.glob(f'{LOOP}/faults*.json'): got['none']['tests'].update({t: v for t, v in json.load(open(q)).get('none', {}).get('tests', {}).items() if t not in got['none']['tests']})
        sys.exit(seen({n: got[n] for n, *_ in FAULTS if n in got}))
    if sys.argv[1:] == ['plant']:
        # the files that the printer writes are where the checks loopFill and
        # loopPay leave them
        unseen = set()
        for name, _, es, follow in FAULTS:
            for f, old, _ in es + follow:
                at = f'{TRUSTED}/{f}' if f in TRUST else f'{here}/{f}' if f == A else f'{LOOP}/test-{f[:-4]}/gen/{f}' if f.endswith('2.hs') else f'{here}/programs/{f}'
                if f.endswith('2.hs') and not os.path.exists(at): unseen.add(f)
                elif old not in open(at).read(): print('GONE', name, f, old[:60])
        for f in sorted(unseen): print('CONDITIONAL:', f, 'was not looked at: no check has printed it yet')
        sys.exit(print(len(FAULTS), 'rows') or 0)
    # ONLY=MODULE: for rows that were run, adds this test to their results
    if os.environ.get('ONLY'):
        F = f'{LOOP}/faults{SLOT}'; os.makedirs(F, exist_ok=True)
        for q in glob.glob(f'{LOOP}/faults*.json'): got.update({k: v for k, v in json.load(open(q)).items() if k not in got})
        for name, _, es, _ in FAULTS:
            if name not in sys.argv[1:] or name not in got: continue
            kit = f'{F}/kit'
            if name != 'none': planted_kit(kit, {f: [(a, b) for g, a, b in es if g == f] for f in TRUST})
            env = {} if name == 'none' else dict(KIT=kit, MADE=f'{kit}/made'); t = os.environ['ONLY']
            got[name]['tests'][t] = tested(env, env.get('KIT', CHECKED + '/..'), t); shutil.rmtree(kit, ignore_errors=True)
            json.dump(got, open(path, 'w'), indent=1, ensure_ascii=False); print(name, got[name]['tests'][t], flush=True)
        sys.exit()
    for name, *rest in FAULTS:
        if sys.argv[1:] and name not in sys.argv[1:]: continue
        got[name] = row(name, *rest); json.dump(got, open(path, 'w'), indent=1, ensure_ascii=False); print(name, got[name]['seconds'], 's', flush=True)
