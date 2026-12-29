#!/usr/bin/env python3
"""Plants faults, each a row of data, and records what each check of the loop
says about them. It works on copies only: the kit, the printer and the
handwritten parts stay as they are.

usage: faults.py [NAME ...] | seen | plant | printed [NAME ...] | table

  NAME ...            runs the rows of these names, or all rows; `none` is
                      the row without a fault
  seen                says for each row what notices it: AnTT on the proofs
                      made before, the standing test, test.py, make.sh
                      check, linktest.sh; or that this was not run
  plant               only checks that the old text of every row is there
  printed [NAME ...]  for each row that changes how Core is printed, checks
                      whether it changes a printed text; exit 1 if one
                      changes none, since such a row plants nothing
  table               prints the results as a table in Markdown, and the
                      fewest small programs that notice what any of them
                      notices

A row has a name, the part that has the fault, the edits (file, old text,
new text), and `follow`. These are edits of the handwritten parts that make
F, the plain function, say what the faulty reading says, as if F had been
written from the faulty clause. Every occurrence of the old text is replaced,
and there has to be one.

The files are:

- of the kit: PrintCore.hs, Primitives.hs, cuts.core, Link.hs, print.sh;

- the printer, antt2hs.py;

- Fill2.hs and Pay2.hs, which are H', what the printer printed from the plain
functions;

- StringsQ.hs, printed in the same way from the clauses of
programs/Strings.hs, on characters and texts, for a wrong function that has
to come out as `different`;

- the handwritten parts, such as Fill/takeLine.hand.

The checks for each row are:

- the handwritten parts as they are: is a proof made before refused?

- then, with `follow`, both passes, and GHC on the printed functions and on
the facts as claims;

- the standing test on the small programs, Fill and Pay;

- the text of the second round.

`Prims`, the longest test, runs only where Primitives.hs has the fault. The
results go to faults.json.

With PROGRAMS='Strings ..' in the environment only the standing test on these
programs is run. The rows on text need no more, except a row `none` before
them, which takes about three minutes.
"""
import fcntl, glob, hashlib, json, os, re, shutil, subprocess, sys, time
from place import CACHE, CHECKED, GHC_TREE, LOOP, MADE, TRUSTED, here
ONLY = os.environ.get('PROGRAMS', '').split()
# two runs at the same time need two names, and then two values of CPUS
SLOT = os.environ.get('SLOT', '')
sys.path.insert(0, f'{here}/programs')
from programs import STANDING
if none := set(ONLY) - {os.path.basename(f)[:-3] for f, *_ in STANDING}: sys.exit(f'STOP: PROGRAMS: no program {", ".join(sorted(none))} in the standing test')

S, U, L, G, H = 'Primitives.hs', 'cuts.core', 'Link.hs', 'print.sh', 'Forms'
P, A, Q, FL, FF, PP, PC, PF = 'PrintCore.hs', 'antt2hs.py', 'StringsQ.hs', 'Fill/takeLine.hand', 'Fill/fill.hand', 'Pay/pay.hand', 'Pay/change.hand', 'Pay/paid.hand'
TAG = 'DataAlt dc -> ["alt", show (tag dc),'
STRICT = '  strict a = not (exprIsTrivial a) && mightBeUnliftedType (exprType a)'
SWAP = (P, TAG, 'DataAlt dc -> ["alt", show (if dc `elem` [falseDataCon, trueDataCon] then 1 - tag dc else tag dc),')
def wrong(f, ty, by):
    """a fault in StringsQ.hs: the function gets another name, and its old name
    gets a function that changes its result by BY, a function from the first
    argument and the result to a result
    """
    n = ty.count(' -> '); xs = [f'x{i + 1}' for i in range(n)]; return [(Q, f'\n{f}Q :: {ty}\n{f}Q x1', f'\n{f}Q :: {ty}\n{f}Q {" ".join(xs)} = ({by}) x1 ({f}Right {" ".join(xs)})\n\n{f}Right :: {ty}\n{f}Right x1')]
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
    # faults of the text that is printed: the position of the pass, what is
    # refused, the language, and what no form in the programs of the loop shows
    #
    # up to GHC 9.14 nothing can notice the next one: the pass is over before a
    # plugin gets the module, and it is not in the list of the module's passes
    # (`afterSimpleOptimiser` in PrintCore.hs)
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
    ('the library in GHC2024', 'language', [(G, '-X$lang"', '-XGHC2024"')], []),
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
    # a function on characters or texts that is wrong at some of them
    ('the next character', 'text', wrong('plain', 'Natural -> Natural', '\\_ y -> y + 1'), []),
    ('the last character dropped', 'text', wrong('quoted', '[Natural] -> [Natural]', '\\_ y -> init y'), []),
    ('wrong only above 127', 'text', wrong('plain', 'Natural -> Natural', '\\x y -> if x > 127 then 63 else y'), []),
    ('wrong only at one letter', 'text', wrong('vowel', 'Natural -> Bool', '\\x y -> y && x /= 111'), []),
    ('wrong only at the surrogates', 'text', wrong('plain', 'Natural -> Natural', '\\x y -> if x >= 55296 && x < 57344 then 65533 else y'), []),
    ('wrong only above 65535', 'text', wrong('plain', 'Natural -> Natural', '\\x y -> if x > 65535 then 63 else y'), []),
    ('a number that is no character', 'text', wrong('after', 'Natural -> Natural', '\\x y -> if x == 1114111 then 1114112 else y'), []),
    ('wrong only at two empty texts', 'text', wrong('equal', '[Natural] -> [Natural] -> Bool', '\\x y -> y && not (null x)'), []),
    ('two equal texts told apart', 'text', wrong('equal', '[Natural] -> [Natural] -> Bool', '\\x y -> y && null x'), []),
    ('a form of text never recognised', 'text', wrong('minutes', '[Natural] -> Maybe Natural', '\\_ _ -> Nothing'), []),
    # noticed only because the planted pair is lazy: the printer makes a whole
    # result throw, and says at how many tries GHC had a part of it
    ('wrong only where another part throws', 'text', wrong('sized', '[Natural] -> (Natural, Natural)', '\\x y -> (if null x then 5 else fst y, snd y)'), []),
    ('a field that `==` leaves out', 'text', wrong('counted', 'NamedQ -> NamedQ', '\\_ (NamedQ s n) -> NamedQ s (n + 1)'), []),
    ('a character changed over by its lowest byte', 'printer', [(A, 'fromChar c = fromIntegral (fromEnum c)', 'fromChar c = fromIntegral (fromEnum c `mod` 256)')], []),
    ('a text to try is never one that the program gets', 'printer', [(A, "sorted(glob.glob(f'{self.base}/hs/*.texts')) + sorted(glob.glob(f'{self.base}/hs/*.hs'))", '[]')], []),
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

def planted_kit(kit, edits, library=True):
    """makes a copy of the kit with the faults; `edits` has them by file. If
    the printer or its flags have a fault, the library modules of `modules`
    are printed again, unless `library` is false; the other ones are
    links. Returns the modules that are no longer printed: make.sh stops at
    them, and here they keep the old text
    """
    shutil.rmtree(kit, ignore_errors=True); os.makedirs(f'{kit}/made/library')
    for d in 'trusted', 'checked': shutil.copytree(f'{TRUSTED}/../{d}', f'{kit}/{d}', ignore=shutil.ignore_patterns('__pycache__'))
    shutil.copy(f'{TRUSTED}/../make.sh', kit); lost = []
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
    if library and (edits[P] or edits[G]):
        again = f'{kit}/made/again'; subprocess.run([f'{kit}/trusted/print.sh', again, *modules()], env=env, capture_output=True)
        lost = [m for m in modules() if not os.path.exists(f'{again}/{m}.core')]
        for x in ['wired-in', *[f'{m}.{e}' for m in modules() if m not in lost for e in ('core', 'types', 'fields')]]:
            if os.path.lexists(f'{kit}/made/library/{x}'): os.remove(f'{kit}/made/library/{x}')
            if os.path.exists(f'{again}/{x}'): shutil.copy(f'{again}/{x}', f'{kit}/made/library/')
    return lost

def core(kit):
    """the texts that the plugin of a kit prints for the tests and the small
    programs; for a module that is not printed, the message is there instead
    of the text
    """
    out = {}
    for f in [f'{kit}/checked/tests/{t}.hs' for t in TESTS if t != 'Prims'] + [f'{here}/{f}' for f, *_ in STANDING[:3]] + [f'{here}/programs/{H}.hs']:
        m = os.path.basename(f)[:-3]; d = f'{kit}/made/printed/{m}'
        r = subprocess.run([f'{kit}/checked/core.sh', d, f], env=dict(os.environ, KIT=kit, MADE=f'{kit}/made', FLAGS=f'-i{os.path.dirname(f)}:{kit}/trusted:{kit}/checked'), capture_output=True, text=True)
        out[m] = open(f'{d}/build/{m}.core').read() if r.returncode == 0 else r.stdout[:200]
    return out

def printed(names):
    """Checks that a fault of the printer or of its flags changes a text. If it
    changes none it is not a fault, and it then means nothing that no check
    notices it. The tests and the small programs are printed first. Only if
    none of them differs, the library modules of `modules` are printed, up to
    the first one that differs.
    """
    kit = f'{LOOP}/faults{SLOT}/printed'; base = None; bad = 0
    for name, _, edits, _ in FAULTS:
        if name != 'none' and (not any(f in (P, G) for f, *_ in edits) or names and name not in names): continue
        planted_kit(kit, {f: [(a, b) for g, a, b in edits if g == f] for f in TRUST}, library=False); now = core(kit); base = base or now
        differ = [m for m in now if now[m] != base[m]]; where = 'tests and small programs'
        if name != 'none' and not differ:
            where = 'modules of the library'; shutil.rmtree(f'{kit}/again', ignore_errors=True); ms = modules()
            for i in range(0, len(ms), 10):
                if differ: break
                subprocess.run([f'{kit}/trusted/print.sh', f'{kit}/again', *ms[i:i + 10]], env=dict(os.environ, KIT=kit, MADE=f'{kit}/made'), capture_output=True)
                differ = [m for m in ms[i:i + 10] if not os.path.exists(f'{kit}/again/{m}.core') or open(f'{kit}/again/{m}.core').read() != open(f'{MADE}/library/{m}.core').read()]
        if name != 'none': bad += not differ; print(f'{name}: ' + (f'{len(differ)} {where} are printed differently: {" ".join(differ[:4])}' if differ else 'EMPTY: every text is printed as before, so nothing is planted'), flush=True)
        shutil.rmtree(kit, ignore_errors=True)
    return bad

def stops(kit, lost):
    """what make.sh says about the kit: the library modules that are not
    printed, and the first words of each line at which its step `check` stops
    """
    r = subprocess.run([f'{kit}/make.sh', 'check'], env=dict(os.environ, KIT=kit, MADE=f'{kit}/made'), capture_output=True, text=True)
    said = [f'not printed: {" ".join(lost[:3])}'] * bool(lost) + [re.sub(r'\s+', ' ', l)[:60] for l in re.findall(r'(?m)^STOP: (.*)', r.stdout + r.stderr)]
    return f'{len(said)} stops: {"; ".join(said[:4])}' if said else 'nothing, exit 0' if r.returncode == 0 else f'NO ANSWER, exit {r.returncode}: {(r.stdout + r.stderr).strip()[-60:]}'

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

def printed_from():
    """one hash over everything that StringsQ.hs is printed from, though not
    over AnTT: what make.sh made, the scripts that make a tree, and those
    here
    """
    fs = subprocess.run([f'{CHECKED}/madeof.sh'], capture_output=True, text=True, check=True, env=dict(os.environ, MADE=MADE)).stdout.split(); own = [f'{here}/{x}' for x in ('noproof.py', A, 'programs/programs.py', 'programs/Strings.hs')]
    return hashlib.sha256(b''.join(open(f, 'rb').read() for f in [*(os.path.join(f'{CHECKED}/..', x) for x in fs), *own] if os.path.isfile(f))).hexdigest()

def row(name, who, edits, follow):
    began = time.time(); F = f'{LOOP}/faults{SLOT}'; env, out = dict(LOOP=f'{F}/out', CACHE=CACHE, PYTHONPATH=here), {}; kit, printer, hands, w = f'{F}/kit', f'{F}/antt2hs_planted.py', f'{F}/hands', f'{F}/out'; os.makedirs(w, exist_ok=True)
    # computed before anything is read
    of = lambda *fs: [(a, b) for f, a, b in edits if f in fs]; today = printed_from()
    try:
        if of(*TRUST): lost = planted_kit(kit, {f: of(f) for f in TRUST}); env.update(KIT=kit, MADE=f'{kit}/made')
        if of(A): shutil.copy(f'{here}/{A}', printer); plant(printer, of(A)); env['PRINTER'] = printer
        def with_hands(es):
            shutil.rmtree(hands, ignore_errors=True); os.makedirs(hands)
            for p in 'Fill', 'Pay': shutil.copytree(f'{here}/programs/{p}', f'{hands}/{p}')
            for f in {f for f, _, _ in es}: plant(f'{hands}/{f}', [(a, b) for g, a, b in es if g == f])
        own = [e for e in edits if '/' in e[0]]
        for stage, es in ([('as it is', own)] if who != 'text' and not ONLY else []) + ([('F follows', own + follow)] if follow and not ONLY else []):
            with_hands(es)
            for p in 'Fill', 'Pay':
                t = run(dict(env, HANDS=hands, EDIT=json.dumps(of(f'{p}2.hs'))), 'full.py', f'{w}/{p}', p)
                # full.py prints these words last
                out[f'{p}, {stage}'] = dict(re.findall(r'(?m)^([^\n:]+): (.*?)  \[\d+ s\]$', t)) | ({} if 'lines by hand:' in t else {'fault of the script': t.strip()[-300:]})
        if who in ('plugin', 'language', 'primitives', 'cuts', 'linker', 'printer', 'both', 'text', '-'):
            # for these two the Core and the clauses are those of the row
            # without a fault
            strings = [r for r in STANDING if r[0].endswith(f'/{Q[:-4]}.hs')]; again = who in ('printer', 'text')
            # Forms.hs without the groups of functions that differ by a width
            for f, names, o in strings if who == 'text' else STANDING[:3] + [(f, [n for n in ns if not re.search(r'\d$', n)], o) for f, ns, o in STANDING if H in f] + (strings if again or who == '-' else []):
                m = os.path.basename(f)[:-3]
                if ONLY and m not in ONLY: continue
                # only the wrong function
                if who == 'text': names = [n for n in names if any(old.startswith(f'\n{n}Q ::') for _, old, _ in edits)]
                t = run(dict(env, REUSE=f'{F}/none-{m}', EDIT=json.dumps(of(f'{m}Q.hs'))) if again else env, 'noproof.py', f'{w}/{m}-1', f, 'Q', '3000', *names, '--', *o); out[f'standing, {m}'] = {n: t2 for n, t2 in re.findall(r'(?m)^(\w+): ((?:closed|weaker|different|refused): .*)$', t)}
                g = f'{w}/{m}-1/gen/{m}Q.hs'
                if name == 'none': shutil.rmtree(f'{F}/none-{m}', ignore_errors=True); shutil.copytree(f'{w}/{m}-1', f'{F}/none-{m}', symlinks=True); open(f'{F}/none-{m}/made.from', 'w').write(today)
                if m in ('Small', H, Q[:-4]) or not os.path.exists(g): continue
                run(env, 'noproof.py', f'{w}/{m}-2', g, 'Q', '3000', *[n + 'Q' for n in names])
                out[f'second round, {m}'] = texts(g, f'{w}/{m}-2/gen/{m}QQ.hs', names)
                if name == 'none' and set(out[f'second round, {m}'].values()) == {'not printed'}: raise SystemExit(f'STOP: the second round prints nothing for {m}, so no row could be compared with it: `python3 loop/noproof.py {w}/{m}-2 {g} Q 3000 {names[0]}Q` says why')
        if (of(*TRUST) or name == 'none') and not ONLY:
            # if there is no separate kit the tests write into MADE, and so do
            # those of another SLOT
            lock = open(f'{LOOP}/none.lock', 'w'); 'KIT' in env or fcntl.flock(lock, fcntl.LOCK_EX)
            K = env.get('KIT', f'{CHECKED}/..'); out['tests'] = {t: tested(env, K, t) for t in TESTS if t != 'Prims' or of(S) or name == 'none'}
        if of(*TRUST): out['make.sh check'] = stops(kit, lost)
        if of(L): q = subprocess.run([f'{kit}/checked/linktest.sh'], capture_output=True, text=True, env=dict(os.environ, **env)); out['linktest'] = ((q.stdout + q.stderr).strip().split('\n')[-1][:150], q.returncode)
    finally:
        shutil.rmtree(kit, ignore_errors=True)
        if os.path.exists(printer): os.remove(printer)
    # so that `seen` does not say that a check noticed nothing if it was not run
    if ONLY: out['only'] = ONLY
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
        # two programs may have a function of the same name
        st = {(k, n): v for k in r if k.startswith('standing') for n, v in r[k].items()}; ch = {}
        for (k, n), v in st.items():
            if k in base and kind(v) != kind(base[k].get(n, '')): ch.setdefault(kind(v), []).append(n)
        if st: seen[name] = {n for (k, n), v in st.items() if k == 'standing, Small' and k in base and kind(v) != kind(base[k].get(n, ''))}
        cells.append('; '.join(f'{v}: {", ".join(ns) if len(ns) < 5 else str(len(ns)) + " functions"}' for v, ns in ch.items()) or ('nothing' if st else 'not run'))
        # if the row `none` has no text, there is nothing to compare with
        rounds = [k for k in r if k.startswith('second round') and set(base.get(k, {}).values()) - {'not printed'}]
        a = {n for k in rounds for n, v in r[k].items() if v != base[k].get(n)}
        cells.append(', '.join(sorted(a)) + ' differ' if a else 'nothing' if rounds else 'not run')
        o.append(f'| {name} | {cut(cells[0])} | {cut(cells[1])} | {cut(cells[2])} | {cut(cells[3])} | {cut(cells[4])} |')
    print('| Fault | the proofs made before | second pass, F following the fault | GHC on what is printed from F | standing test: verdict changed | text of the second round |\n|---|---|---|---|---|---|'); print('\n'.join(o))
    left = {k: v for k, v in seen.items() if v}; pick = []
    while left: n = max(sorted({x for v in left.values() for x in v}), key=lambda n: sum(n in v for v in left.values())); pick.append(n); left = {k: v for k, v in left.items() if n not in v}
    print('\nenough:', ', '.join(pick), '; noticed by no small program:', '; '.join(k for k, v in seen.items() if not v and k != 'none'))

def seen(got):
    """prints for each row the checks that notice it, compared with the row
    without a fault.

    A check that did not finish notices nothing and is shown as NO ANSWER:
    the scripts died, a test does not have its last line, or a standing test
    has fewer functions.

    A row that nothing notices is UNSEEN if everything possible was
    run. It is NOT SEEN by what was run if something was left out, as with
    PROGRAMS. It is NOT TO BE SEEN if the GHC in GHC_TREE does the same with
    it and without it.

    This function stops if a test of the row without a fault did not finish
    """
    base = got['none']; kind = lambda v: v.split(':')[0]; says = lambda t: t.split(';')[0].split('Error')[0]; whole = lambda r, t: re.search(rf'(^| / ){t}: \d+ tests, ', r['tests'][t])
    if dead := [t for t in base.get('tests', {}) if not whole(base, t)]: sys.exit(f'STOP: in the row `none` these tests did not finish, so nothing can be compared with them: {", ".join(dead)}; run `loop/faults.py none` again')
    by = {n: w for n, w, *_ in FAULTS}; old = subprocess.run([f'{GHC_TREE}/_build/stage1/bin/ghc', '--numeric-version'], capture_output=True, text=True, check=True).stdout.startswith('9.')
    print('| Fault | AnTT, proofs made before | standing test | test.py | make.sh check | linktest |\n|---|---|---|---|---|---|')
    for name, r in got.items():
        proofs = [f'{p}: {k} {v[:40]}' for p in ('Fill', 'Pay') for k, v in r.get(f'{p}, as it is', {}).items() if k in ('first pass', 'the facts, proved', 'second pass', 'one theorem on both Cores', 'fault of the script') and v != base[f'{p}, as it is'].get(k)]
        dead = [f'{p}: {r[f"{p}, as it is"]["fault of the script"][:40]}' for p in ('Fill', 'Pay') if 'fault of the script' in r.get(f'{p}, as it is', {})]; proofs = [p for p in proofs if ': fault of the script ' not in p]
        st = {}
        for k in r:
            if k.startswith('standing'):
                if k not in base: sys.exit(f'{name}: the row `none` has no {k}: run it first, with the same PROGRAMS')
                for n, v in r[k].items():
                    if kind(v) != kind(base[k].get(n, '')): st.setdefault(kind(v), []).append(n)
                if len(r[k]) < len(base.get(k, {})) and by[name] != 'text': dead.append(f'{k}: {len(base[k]) - len(r[k])} functions without a result')
        stand = '; '.join(f'{v}: {" ".join(ns[:3])}{f" and {len(ns) - 3} more" if len(ns) > 3 else ""}' for v, ns in st.items())
        ts = [f'{t} ({says(v)})' for t, v in r.get('tests', {}).items() if says(v) != says(base['tests'].get(t, ''))]
        dead += [t for t in ts if not whole(r, t.split(' ')[0])]; ts = [t for t in ts if whole(r, t.split(' ')[0])]
        # a row on text needs only the program with its function
        ran = [any(k.endswith(', as it is') for k in r), any(k.startswith('standing') for k in r), 'tests' in r]; every = 'only' not in r or by[name] == 'text' and ran[1]
        cells = [c or ('nothing' if ran[i] else 'not run') for i, c in enumerate(['; '.join(proofs[:2]), stand, ', '.join(ts)])] + [r.get('make.sh check', 'not run'), 'fails' if r.get('linktest', ('', 0))[1] else 'nothing' if 'linktest' in r else 'not run']
        if cells[3].startswith('NO ANSWER'): dead.append(f'make.sh check: {cells[3][11:]}'); cells[3] = 'no answer'
        # that it does not compile does not count
        if by[name] == 'text': nobody = 'different' not in st
        else: nobody = name != 'none' and not proofs and not st and not ts and cells[3].startswith(('nothing', 'not run', 'no answer')) and cells[4] != 'fails'
        print(f'| {name}{(" NOT TO BE SEEN below GHC 10.1" if old and name == "the text before the simple optimiser" else " **UNSEEN**" if every else " NOT SEEN by what was run") if nobody else ""}{" NO ANSWER: " + "; ".join(dead).replace("|", "/") if dead else ""} | ' + ' | '.join(re.sub(r'\s+', ' ', c).replace('|', '/') or 'nothing' for c in cells) + ' |')

if __name__ == '__main__':
    path = f'{LOOP}/faults{SLOT}.json'; got = json.load(open(path)) if os.path.exists(path) else {}
    if sys.argv[1:] == ['table']:  # from all runs, the latest one for each row
        for q in sorted(glob.glob(f'{LOOP}/faults*.json'), key=os.path.getmtime): got.update(json.load(open(q)))
        sys.exit(table({n: got[n] for n, *_ in FAULTS if n in got}))
    if sys.argv[1:] == ['seen']:
        for q in sorted(glob.glob(f'{LOOP}/faults*.json'), key=os.path.getmtime): got.update({k: v for k, v in json.load(open(q)).items() if k != 'none' or 'none' not in got})
        for q in glob.glob(f'{LOOP}/faults*.json'): got['none'].setdefault('tests', {}).update({t: v for t, v in json.load(open(q)).get('none', {}).get('tests', {}).items() if t not in got['none'].get('tests', {})})
        sys.exit(seen({n: got[n] for n, *_ in FAULTS if n in got}))
    if sys.argv[1:2] == ['printed']: sys.exit(printed(sys.argv[2:]) > 0)
    if sys.argv[1:] == ['plant']:
        # the texts of the printer are those that the checks loopFill and
        # loopPay leave behind, and StringsQ.hs is the one that the row `none`
        # leaves, with the hash of what it was made from
        unseen = {}
        for name, _, es, follow in FAULTS:
            for f, old, _ in es + follow:
                at = f'{TRUSTED}/{f}' if f in TRUST else f'{here}/{f}' if f == A else f'{LOOP}/test-{f[:-4]}/gen/{f}' if f.endswith('2.hs') else f'{LOOP}/faults{SLOT}/none-{f[:-4]}/gen/{f}' if f == Q else f'{here}/programs/{f}'
                if f.endswith(('2.hs', 'Q.hs')) and not os.path.exists(at): unseen[f] = 'none is there'
                elif f == Q and (not os.path.exists(s := f'{at[:-len(f"gen/{f}")]}made.from') or open(s).read() != printed_from()): unseen[f] = 'the one that is there was made by another version of the kit'
                elif old not in open(at).read(): print('GONE', name, f, old[:60])
        for f, why in sorted(unseen.items()): print(f'CONDITIONAL: {f} was not checked: {why}; it is printed by', '`python3 loop/faults.py none`' if f == Q else f'the check loop{f[:-4]}')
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
        old = got.get(name, {}) if ONLY else {}; got[name] = old | row(name, *rest)
        if old and 'only' not in old: del got[name]['only']
        json.dump(got, open(path, 'w'), indent=1, ensure_ascii=False); print(name, got[name]['seconds'], 's', flush=True)
