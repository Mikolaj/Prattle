#!/usr/bin/env python3
"""The wrong neighbours of our cuts and rows: checks whether Cuts, Prims and
Reached refuse each of them, except for those of known.list.

usage: near.py [FOLDER]

FOLDER is a kit whose checked/ is tested, by default the one that this file
is in. MADE has tests/Prims.hs, which `make.sh primitives` writes.

About 600 likely mistakes in our cuts and rows are here as Haskell functions,
each with an input that shows it. Three language models wrote Near1.hs to
Near3.hs, each only from the types and the meanings and without seeing the
kit or the other files. Mine.hs has some more, for what `Prims.hs` leaves
out.

In GHC each of them replaces its function once, everywhere in our test
modules. Then some outcome has to differ from the one with GHC's function; a
value, an exception and non-termination count as different.

known.list has those that pass, with the reason, and the cuts and rows for
which none was written. The exit status is 1 if another one passes, if a
known one is refused, if one does not differ from GHC where its author says
so, or if a cut or a row has no neighbour. The machine is not run: this tests
the inputs, not the cuts.
"""
import os, re, resource, subprocess, sys, time
began = time.time(); here = os.path.dirname(os.path.abspath(__file__)); kit = os.path.abspath(sys.argv[1]) if sys.argv[1:] else f'{here}/../..'; made = os.environ.get('MADE') or f'{kit}/made'
on = f'{here}/../../checked/on'; GHC = f"{os.environ.get('GHC_TREE') or here + '/../../../ghc'}/_build/stage1/bin/ghc"; build = f'{made}/neighbours'; os.makedirs(build, exist_ok=True)
nears = [f'{here}/{f}.hs' for f in ('Near1', 'Near2', 'Near3', 'Mine')]; text = lambda f: open(f).read()
# passes NUMBER.FUNCTION OPERATION WHY, or none - NAME WHY
known = [l.rstrip('\n').split('\t') for l in open(f'{here}/known.list') if l[0] != '#']
box = {'Int#': 'I#', 'Word#': 'W#', 'Char#': 'C#'} | {f'{s}{w}#': f'{s[0]}{w}#' for s in ('Int', 'Word') for w in (8, 16, 32, 64)}
types, place = {}, {}
for f in ('cuts.names', 'rows.names'):
    for l in open(f'{here}/{f}'):
        if ' :: ' in l:
            n, t = l.rstrip('\n').split(' :: ', 1)
            if f == 'cuts.names': m, n = n.rsplit('.', 1); place[n] = 'GHC.Internal.CString' if n.startswith('unpack') else m
            types[n] = t
SPECIAL = ('seq', 'coerce', 'raise#', 'tagToEnum#', 'dataToTagSmall#', 'dataToTagLarge#')
# (number, stranger, function, operation, why, arguments, wrong, right)
found = []
for s, f in enumerate(nears, 1):
    x = text(f); open(f'{build}/Near{s}.hs', 'w').write(re.sub(r'^module Near where', f'module Near{s} where', x, count=1, flags=re.M))
    for l in x.splitlines():
        if l.startswith('-- @'):
            p = [x.strip() for x in l[4:].split(' | ')]
            if p[1] != 'none': assert len(p) == 6, l; found.append((len(found) + 1, s, *p))
def used(n): return n in types and n not in SPECIAL
def call(q, n): return f'({q}.{n})' if not n[0].isalpha() else f'{q}.{n}'
def split(t):
    t = re.sub(r'^forall [\w ]+\. ', '', t); t = re.sub(r'^\(.*?\) => |^\w+ a b => ', '', t); return t.split(' -> ')
def lift(t, x): return f'({box[t]} {x})' if t in box else f'(bytes {x})' if t == 'Addr#' else x
def parts(r): return [x.strip() for x in r[2:-2].split(',')]
def switch(n, body):
    *args, r = split(types[n]); xs = [f'x{i}' for i in range(len(args))]; name = n if n[0].isalpha() else f'({n})'; out = [f'{name} :: {types[n]}', f'{name} {" ".join(xs)} = case me of']
    for k, s, fn, *_ in body:
        c = f'Near{s}.{fn} ' + ' '.join(lift(t, x) for t, x in zip(args, xs))
        if r in box: e = f'case {c} of {box[r]} r -> r'
        elif r.startswith('(#'): e = f'case {c} of ({", ".join(lift(t, v) for t, v in zip(parts(r), "pq"))}) -> (# p, q #)'
        else: e = c
        out.append(f'  {k} -> {e}')
    return '\n'.join(out + [f'  _ -> {"P.seq" if n == "seq" else call("G", n)} {" ".join(xs)}', ''])
def ghcs(n):
    *args, r = split(types[n]); xs = [f'x{i}' for i in range(len(args))]; c = f'{call("G", n)} {" ".join(xs)}'
    e = f'{box[r]} ({c})' if r in box else f'case {c} of (# p, q #) -> ({", ".join(lift(t, v) for t, v in zip(parts(r), "pq"))})' if r.startswith('(#') else c
    pats = ' '.join(f'({box[t]} {x})' if t in box else x for t, x in zip(args, xs))
    if args[0] == 'Addr#': return f'g_{ident(n)} l = {call("G", n)} (address l)\n'
    return f'g_{ident(n)} {pats} = {e}\n'
order = {n: i for i, n in enumerate(types)}
# up to 9.12 the packages ghc-prim and ghc-bignum had some of these modules,
# under their earlier names
def home(m):
    return m if os.path.exists(f"{made}/hi/ghc-internal/{m.replace('.', '/')}.hi") else m.replace('GHC.Internal.Bignum.', 'GHC.Num.').replace('GHC.Internal.', 'GHC.')
def ident(n): return str(order[n])
lost = [f for f in found if f[3] not in types]; assert not lost, lost
ops = sorted({f[3] for f in found if used(f[3])}, key=order.get)
PRAGMA = '{-# LANGUAGE GHC2024, MagicHash, UnboxedTuples #-}\n{-# OPTIONS_GHC -Wno-deprecations #-}\n'
homes = {m: home(m) for m in sorted(set(place.values()) | {'GHC.Exts', 'GHC.Internal.Prim'}) if 'GeneralCategory' not in m}; older = [m for m in homes if m != 'GHC.Exts' and homes[m] != m]
imports = ''.join(f'import {m} qualified as G\n' for m in homes.values()) + 'import Own qualified as G\n'
common = 'import GHC.Exts (Int (..), Int#, Word (..), Word#, Char (..), Char#, Addr#, isTrue#, indexWord8OffAddr#, (+#))\nimport GHC.Exts (Int8#, Int16#, Int32#, Int64#, Word8#, Word16#, Word32#, Word64#)\nimport GHC.Int (Int8 (..), Int16 (..), Int32 (..), Int64 (..))\nimport GHC.Word (Word8 (..), Word16 (..), Word32 (..), Word64 (..))\nimport Numeric.Natural (Natural)\n'
open(f'{build}/Me.hs', 'w').write(PRAGMA + 'module Me where\nimport System.Environment\nimport System.IO.Unsafe\nimport Foreign\nimport GHC.Ptr\n' + common + '''me :: Int
me = unsafePerformIO (maybe 0 read <$> lookupEnv "NEAR")
{-# NOINLINE me #-}
bytes :: Addr# -> [Word8]
bytes a = go 0# where go i = case W8# (indexWord8OffAddr# a i) of { 0 -> [0]; w -> w : go (i +# 1#) }
address :: [Word8] -> Addr#
address l = case unsafePerformIO (newArray (if 0 `elem` l then l else l ++ [0])) of Ptr a -> a
{-# NOINLINE address #-}
''')
open(f'{build}/Own.hs', 'w').write(PRAGMA + '''-- Two functions that GHC.Internal.Word does not export, by the instance of Bits that uses them.
module Own where
import Data.Bits qualified as B
import GHC.Exts
import GHC.Word
shiftLWord64#, shiftRLWord64# :: Word64# -> Int# -> Word64#
shiftLWord64# x i = case B.shiftL (W64# x) (I# i) of W64# r -> r
shiftRLWord64# x i = case B.shiftR (W64# x) (I# i) of W64# r -> r
''')
def names(l): return ', '.join(n if n[0].isalpha() else f'({n})' for n in l)
open(f'{build}/Switch.hs', 'w').write(PRAGMA + f'module Switch ({names(ops + ["seq"])}) where\nimport Prelude hiding (seq)\nimport Prelude qualified as P\nimport Me\n' + common.replace(', (+#)', '') + imports + ''.join(f'import Near{s} qualified\n' for s in range(1, len(nears) + 1)) + '\n'.join(switch(n, [f for f in found if f[3] == n]) for n in ops + ['seq']))
def at(o): return 'out $ (`asTypeOf` (0 :: Int)) ' if o in ('seq', 'noinline') else 'out '
open(f'{build}/Check.hs', 'w').write(PRAGMA + 'module Check where\nimport Prelude hiding (undefined)\nimport Lift\nimport Me (address)\n' + common.replace(', (+#)', '').replace(', Char (..)', ', Char (C#)').replace('import Numeric.Natural (Natural)\n', '') + imports + ''.join(f'import Near{s} qualified\n' for s in range(1, len(nears) + 1))
  + ''.join(ghcs(n) for n in ops) + 'g_seq :: a -> b -> b\ng_seq x y = Prelude.seq x y\n' + 'check :: IO ()\ncheck = do\n' + ''.join(f'  do {{ a <- {at(o)}(Near{s}.{fn} {a}); b <- {at(o)}(g_{"seq" if o == "seq" else ident(o)} {a}); putStrLn ("{k}\\t" ++ a ++ "\\t" ++ b) }}\n' for k, s, fn, o, w, a, x, y in found))
class Text:
    """a test module of ours in which GHC's functions are replaced; each text to
    replace has to be there
    """
    def __init__(self, path): self.path, self.s = path, text(path)
    def sub(self, old, new):
        if self.s.count(old) != 1: sys.exit(f'STOP: {os.path.basename(self.path)} has {self.s.count(old)} times, and not once: {old}')
        self.s = self.s.replace(old, new)
c = Text(f'{kit}/checked/tests/Cuts.hs'); mine = names([n for n in ops if n in place])
for l in [l for l in c.s.splitlines() if l.startswith('import ')]:
    m = re.match(r'import (\S+)(?: \((.*)\))?$', l)
    if m[1] in ('GHC.Num.Integer', 'GHC.Num.Natural'): c.sub(l + '\n', f'import {m[1]} hiding ({mine})\n')
    elif m[1] == 'Data.Bits': c.sub(l + '\n', 'import Shim\n')
    elif m[2]:
        keep = [x for x in re.findall(r'(?:\(\S+\)|[\w#]+(?: \(\.\.\))?)', m[2]) if x.strip('()') not in ops or x.strip('()') not in place]
        c.sub(l + '\n', f'import {m[1]} ({", ".join(keep)})\n' if keep else '')
c.sub('module Cuts where\n', f'module Cuts where\nimport Switch ({mine})\nimport Lift qualified\n')
c.sub('endless = up 0 where up n = if n < 0 then n else up (n + 1)', 'endless = Lift.endless'); c.sub('endlessN = up 1 where up n = if n == 0 then n else up (n + 1)', 'endlessN = Lift.endless')
c.sub('short n = fromInteger (integerRem n 1000000007)', 'short n = I# (integerToInt# (integerRem n 1000000007))')
c.sub('fromIntegral ((0 :: Natural) * undefined)', 'fromIntegral (naturalMul 0 undefined)'); c.sub('fromIntegral (undefined * (0 :: Natural))', 'fromIntegral (naturalMul undefined 0)'); c.sub('fromInteger (0 * undefined)', 'fromInteger (integerMul 0 undefined)')
c.sub('map fromEnum "a\\233"', 'map fromEnum (unpackCString# "a\\233"#)')
p = Text(f'{made}/tests/Prims.hs'); rowsmine = names([n for n in ops if n not in place]); p.sub('import GHC.Exts\n', f'import GHC.Exts hiding ({rowsmine})\nimport Switch ({rowsmine})\n')
r = Text(f'{kit}/checked/tests/Reached.hs')  # for `seq` alone
r.sub('module Reached where\n', 'module Reached where\nimport Prelude hiding (seq)\nimport Switch (seq)\nimport Lift qualified\n'); r.s = re.sub(r'(import GHC\.Exts \([^\n]*?)seq, ', r'\1', r.s); r.s = re.sub(r'\n where endless = up 0 where .*', '\n where endless = Lift.endless', r.s)
for t, n in ((c, 'Cuts'), (p, 'Prims'), (r, 'Reached')): open(f'{build}/{n}.hs', 'w').write(t.s)
assert all(n in ops for n in ('shiftL#', 'shiftRL#', 'iShiftL#', 'shiftLWord64#', 'shiftRLWord64#'))
open(f'{build}/Shim.hs', 'w').write(PRAGMA + '''-- The library's shifts written over, so that they reach the neighbours: GHC.Internal.Bits, .Word and .Int have these texts.
module Shim (Bits (..)) where
import Data.Bits qualified as B
import GHC.Exts hiding (shiftL#, shiftRL#, iShiftL#)
import GHC.Int
import GHC.Word
import Switch (shiftL#, shiftRL#, iShiftL#, shiftLWord64#, shiftRLWord64#)
class Bits a where { shiftL, shiftR, rotateL :: a -> Int -> a }
instance Bits Word where { shiftL (W# x) (I# i) = W# (shiftL# x i); shiftR (W# x) (I# i) = W# (shiftRL# x i); rotateL = B.rotateL }
instance Bits Word8 where { shiftL (W8# x) (I# i) = W8# (wordToWord8# (shiftL# (word8ToWord# x) i)); shiftR (W8# x) (I# i) = W8# (wordToWord8# (shiftRL# (word8ToWord# x) i)); rotateL = B.rotateL }
instance Bits Word32 where { shiftL (W32# x) (I# i) = W32# (wordToWord32# (shiftL# (word32ToWord# x) i)); shiftR (W32# x) (I# i) = W32# (wordToWord32# (shiftRL# (word32ToWord# x) i)); rotateL = B.rotateL }
instance Bits Word64 where { shiftL (W64# x) (I# i) = W64# (shiftLWord64# x i); shiftR (W64# x) (I# i) = W64# (shiftRLWord64# x i); rotateL = B.rotateL }
instance Bits Int where { shiftL (I# x) (I# i) = I# (iShiftL# x i); shiftR = B.shiftR; rotateL = B.rotateL }
instance Bits Int8 where { shiftL (I8# x) (I# i) = I8# (intToInt8# (iShiftL# (int8ToInt# x) i)); shiftR = B.shiftR; rotateL = B.rotateL }
instance Bits Int64 where { shiftL = B.shiftL; shiftR = B.shiftR; rotateL = B.rotateL }
''')
tests = [(m, t) for m, f in (('Cuts', c.s), ('Prims', p.s), ('Reached', r.s)) for t in dict.fromkeys(re.findall(r'\b(?:t_\w+|each_\w+)\b', f)) if m != 'Reached' or t == 'each_seq']
open(f'{build}/Main.hs', 'w').write('module Main where\nimport Lift (outcome)\nimport System.Environment\nimport Check\nimport Cuts qualified\nimport Prims qualified\nimport Reached qualified\nimport Control.Monad\ne, r :: String -> [Int] -> IO ()\ne n x = do { v <- mapM (outcome show) x; putStrLn (n ++ " " ++ unwords v) }\nr n x = do { v <- outcome show x; putStrLn (n ++ " " ++ v) }\nmain :: IO ()\nmain = getArgs >>= \\a -> if a == ["check"] then check else do\n' + ''.join(f'  {"e" if t.startswith("each_") else "r"} "{t}" {m}.{t}\n' for m, t in tests))
open(f'{build}/Lift.hs', 'w').write(text(f'{here}/Lift.hs'))
if subprocess.run([on, GHC, '-package-env', '-', '-package', 'ghc-internal', *(['-package', 'ghc-prim', '-package', 'ghc-bignum'] if older else []), '-w', '-v0', '-O0', '-XGHC2024', '-i', f'-i{build}', '-outputdir', f'{build}/o', '-o', f'{build}/near', f'{build}/Main.hs']).returncode: sys.exit('STOP: it does not compile')
def run(k, *a):
    q = subprocess.run([on, '-t', '60', f'{build}/near', *a], env=os.environ | {'NEAR': str(k)}, capture_output=True); return q.stdout.decode(errors='replace').splitlines(), q.returncode
base, code = run(0); assert code == 0, code
base = {l.split(' ', 1)[0]: l for l in base}; assert set(base) == {t for _, t in tests}, set(base) ^ {t for _, t in tests}
got, code = run(0, 'check'); assert code == 0, (code, got[-1:])
got = {int(l.split('\t')[0]): l.split('\t')[1:] for l in got}; table = []
for k, s, fn, o, why, a, x, y in found:
    ours, ghc = got[k]; lines, code = run(k); seen = [l.split(' ', 1)[0] for l in lines if base.get(l.split(' ', 1)[0]) != l] + ([f'exit {code}'] if code else [])
    table.append((f'{s}.{fn}', o, ours != ghc, seen, why, a, ours, ghc))
with open(f'{build}/table.txt', 'w') as f: f.write(''.join('\t'.join([n, o, str(d), ' '.join(seen) or 'PASSES', *rest]) + '\n' for n, o, d, seen, *rest in table))
bad = 0; may = {(k[1], k[2]) for k in known if k[0] == 'passes'}; nobody = {k[2] for k in known if k[0] == 'none'}
def fault(*x): global bad; bad += 1; print(*x)
for n, o, differs, seen, why, a, ours, ghc in table:
    if not differs: fault('NO MISTAKE:', n, o, 'gives what GHC gives at', a)
    if not seen and (n, o) not in may: fault('PASSES:', n, o, '|', why, '| at', a, '|', ours, 'and in GHC', ghc)
    if seen and (n, o) in may: fault('REFUSED NOW:', n, o, 'by', seen[0], ': take its line out of known.list')
for k in may - {(n, o) for n, o, *_ in table}: fault('GONE:', *k, 'of known.list')
asked = {f[3] for f in found}
cuts = [m[1] for m in re.finditer(r'(?m)^`[^ ]*?:(\S+) = (?!original )', text(f'{kit}/trusted/cuts.core'))]; rows = [l.split(' | ')[:2] for l in text(f'{kit}/trusted/primitives.rows').splitlines() if l[:2] != '--' and l.strip()]
for n in cuts:
    if n not in asked and n not in nobody: fault('NO NEIGHBOUR: the cut', n)
for scheme, ns in rows:
    if not asked & set(ns.split()) and scheme.strip() not in nobody: fault('NO NEIGHBOUR: the row', scheme, '|', ns[:60])
passing = sum(not t[3] for t in table)
print(f'neighbours: {len(table)} for {len(set(cuts) & asked)} cuts and {sum(bool(asked & set(ns.split())) for _, ns in rows)} rows, {len(table) - passing} refused, {passing} pass, {len(may)} of them known; {"as expected" if not bad else f"{bad} NOT AS EXPECTED"}; {time.time() - began:.0f} s')
sys.exit(bad > 0)
