#!/usr/bin/env python3
"""Runs one kind of tests over one program of scenarios/. scenarios.sh calls it
and says what the kinds are.

usage: scenarios/scenarios.py examples|own|wrong|property NAME OUT

A name about which a run says nothing gets a verdict too, from the way in
which the run ended. `end NAME` is printed last, together with all rows.
"""
import json, os, re, subprocess, sys

what, m, out = sys.argv[1:]; kit = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); harness = f'{kit}/checked/properties'
top = os.environ['SCENARIOS']; here = f'{top}/{m}'; kind = what if what in ('examples', 'own') else f'scenario-{what}'
ghc = (os.environ.get('GHC_TREE') or f'{kit}/../ghc') + '/_build/stage1/bin/ghc'; rows = {}
SEEDS, COUNT = (os.environ.get('SEEDS') or '72 5').split(), os.environ.get('COUNT') or '1000'
read = lambda f: open(f).read()
flat = lambda s, n=400: ' '.join(s.split())[:n]
named = lambda f: re.findall(r"(?m)^(p_[\w']+) ::", read(f))
def write(f, s): os.makedirs(os.path.dirname(f), exist_ok=True); open(f, 'w').write(s)
def row(name, verdict, words, reason=''): rows[f'{m}.{name}'] = [verdict, flat(words, 1500)] + [f'expected: {reason}'] * bool(reason)
def run(*command, **more):
    r = subprocess.run([f'{kit}/checked/on', *command], stdout=subprocess.PIPE, stderr=subprocess.STDOUT, stdin=subprocess.DEVNULL, text=True, errors='replace', env=os.environ | more); return r.returncode, r.stdout
def why(said): return flat(said[max(0, said.find('error')):] or 'it printed nothing')
def ended(code, said):
    """the verdict of a test that a run did not reach"""
    if code in (124, 137, 251) or code == 1 and re.search('out of memory|[Hh]eap|[Ss]tack overflow', said): return 'none', 'the run was out of time or memory'
    return 'failed', f'the run ended before it, exit {code}: {flat((said.strip() or "it printed nothing").splitlines()[-1], 200)}'

def tests(folder, limit, stop=lambda refused: False, count=COUNT):
    """tests the properties in this folder over the program there. Returns why
    GHC refuses them, or None; and for each seed how the run ended and what
    it said about each property at each type
    """
    r = subprocess.run([f'{harness}/test.sh', out, f'{m}Props', folder, folder], stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, errors='replace')
    if r.returncode: return why(r.stdout), []
    found = []
    for seed in SEEDS:
        code, said = run('-t', '200', f'{out}/{m}Props', seed, str(count), limit, MEMORY='1048576')
        found += [(seed, code, said, re.findall(rf"(?m)^{m}\.(p_[\w']+)(?: at \w+)?: (passed|FAILED|idle|silent|no answer), (.*)", said))]
        if stop({p for p, word, _ in found[-1][3] if word == 'FAILED'}): break
    return None, found

def examples():
    parts = [b.split('\n    =\n') for b in re.findall(r'(?m)((?:^    .*\n)+)', read(f'{here}/wish.txt') + '\n')]; es = [[' '.join(l.strip() for l in x.strip().split('\n')) for x in p] for p in parts if len(p) == 2]
    if not es: return row('none', 'failed', 'no example in the wish: a call, a line with only `=`, and the answer, each indented by four blanks')
    write(f'{out}/Main.hs', f'''module Main (main) where
import {m}
import qualified Control.Exception as E
import qualified System.Timeout as T
main :: IO ()
main = mapM_ example_ [{", ".join(f"({i}, ({a}) == ({b}), show ({a}))" for i, (a, b) in enumerate(es, 1))}]
example_ :: (Int, Bool, String) -> IO ()
example_ (i, same, ours) = do
  r <- T.timeout 10000000 (E.try (E.evaluate (if same then "same" else let t = take 300 ours in length t `seq` t)))
  putStrLn (show i ++ "\\t" ++ case r of {{ Nothing -> "late"; Just (Left e) -> "throws " ++ concat (take 1 (lines (show (e :: E.SomeException)))); Just (Right t) -> t }})
''')
    code, said = run(ghc, '-XGHC2024', '-package-env', '-', '-O0', '-dynamic', '-w', '-v0', f'-i{here}', '-outputdir', out, '-o', f'{out}/main', f'{out}/Main.hs')
    bad = code and ('failed', f'GHC refuses it: {why(said)}')
    # it has no splice, so GHC would not link it again after a library has moved
    # (harness.sh)
    if not code: code, said = run('-t', '60', f'{out}/main'); os.remove(f'{out}/main')
    got = dict(l.split('\t', 1) for l in said.splitlines() if re.match(r'\d+\t', l))
    for i, (a, b) in enumerate(es, 1):
        x = got.get(str(i)); row(f'example{i}', *(bad or ended(code, said) if x is None else ('passed', '') if x == 'same' else ('none', 'no answer within 10 s') if x == 'late' else ('failed', f'{a} is {b} in the wish, and the program returns {x}')))

def property_():
    refused, found = tests(here, '5')
    for p in named(f'{here}/{m}Props.hs'):
        said = [('failed', f'GHC refuses the module: {refused}')] if refused else []
        for seed, code, text, xs in found:
            mine = [({'passed': 'passed', 'no answer': 'none'}.get(w, 'failed'), f'{w}, {more}') for n, w, more in xs if n == p] or [ended(code, text)]
            said += [(v, f'seed {seed}: {words}') for v, words in mine]
        worst = next(v for v in ('failed', 'none', 'passed') if v in dict(said)); row(p, worst, '; '.join(words for v, words in said if v == worst))

def wrong():
    versions = [v for v in json.load(open(f'{top}/wrong.json')) if v['module'] == m]
    if not versions: row('none', 'failed', 'no wrong version in wrong.json')
    for v in versions:
        n, p, d = v['point'], v.get('refused_by'), f'{out}/{v["point"]}'; s = read(f'{here}/plain/{m}.hs' if v.get('base') == 'plain' else f'{here}/{m}.hs'); lost = None
        for old, new in v['edits']:
            if s.count(old) != 1: lost = lost or f'no such place in the program, or more than one: {old}'
            s = s.replace(old, new)
        if lost or not v['edits']: row(n, 'failed', lost or 'nothing is changed'); continue
        if bool(p) == bool(v.get('passes')) or p and p not in named(f'{here}/{m}Props.hs'): row(n, 'failed', f'its line has to name either a property in `refused_by` or a reason in `passes`: {p}'); continue
        write(f'{d}/{m}.hs', s); write(f'{d}/{m}Props.hs', read(f'{here}/{m}Props.hs')); refused, found = tests(d, '1', lambda ps: p in ps, v.get('tests') or COUNT)
        by = sorted({x for _, _, _, xs in found for x, w, _ in xs if w == 'FAILED'}); ends = [ended(c, t) for _, c, t, _ in found if c not in (0, 3)]; late = [x for _, _, _, xs in found for x, w, _ in xs if w == 'no answer']
        if refused: row(n, 'failed', f'GHC refuses it: {refused}')
        elif by and not p: print(f'note: {m}.{n} is refused, and has the mark: {v["passes"]}', file=sys.stderr); row(n, 'passed', f'refused by {" ".join(by)}: {v["says"]}')
        elif p in by: row(n, 'passed', f'refused by {" ".join(by)}: {v["says"]}')
        elif by: row(n, 'failed', f'refused by {" ".join(by)} and not by {p}: {v["says"]}')
        elif ends and ends[0][0] == 'failed': row(n, *ends[0])
        elif ends or late: row(n, 'none', 'the runs are out of time or memory' + f', at {late[0]}' * bool(late))
        else: row(n, 'failed', f'PASSES ALL: {v["says"]}', v.get('passes'))
    # the executable of the last version: the next run starts with another
    # version
    if os.path.exists(f'{out}/{m}Props'): os.remove(f'{out}/{m}Props')

def own():
    s, props = read(f'{here}/{m}.hs'), read(f'{here}/{m}Props.hs'); code = re.sub(r'(?m)--.*$|\bhiding *\([^)]*\)', '', props); ps = named(f'{here}/{m}Props.hs')
    # the program becomes the module POriginal. The properties import P, which
    # has the functions that they name in a form that records its calls and can
    # be changed
    head = re.search(rf'(?m)^module {m}\b([\s\S]*?)\bwhere', s); listed = re.findall(r"[\w']+", re.sub(r'--.*', '', head[1]))
    fs = list(dict.fromkeys(f for l in re.findall(r"(?m)^([a-z_][\w', ]*?)\s*::", s) for f in re.split(r' *, *', l) if (not listed or f in listed) and re.search(rf"(?<![\w']){re.escape(f)}(?![\w'])", code)))
    marks = [[x.strip() for x in l.split(' | ')] for l in read(f'{top}/free.list').splitlines() if l and l[0] != '#']; seen = {}
    write(f'{out}/{m}Original.hs', s[:head.start()] + f'module {m}Original' + s[head.start() + len(f'module {m}'):]); originals = ', '.join(f"'O.{f}" for f in fs)
    instances = lambda ns: f'concat <$> sequence [mapM reify [{ns}] >>= \\is -> instancesFor [t | VarI _ t _ <- is]]'
    write(f'{out}/{m}.hs', f'''{{-# LANGUAGE TemplateHaskell #-}}
module {m} ({", ".join(fs + ["changed_" + f for f in fs])}, module {m}Original) where
import {m}Original hiding ({", ".join(fs)})
import qualified {m}Original as O
import Prelude (concat, mapM, sequence, (<$>), (>>=))
import Language.Haskell.TH (Info (..), reify)
import Some (instancesFor)
import Own (changes)

{instances(originals)}

changes [{originals}]
''')
    quoted = ', '.join(f"'{p}" for p in ps); write(f'{out}/Main.hs', f'''{{-# LANGUAGE TemplateHaskell #-}}
module Main (main) where
import {m}Props
import {m} hiding (main)
import Check (properties)
import Own
import Some (instancesFor)
import Language.Haskell.TH (Info (..), reify)

{instances(quoted)}

main :: IO ()
main = own [{", ".join("changed_" + f for f in fs)}] $(properties [{quoted}])
''')
    # here a digit of a text can also become the next digit. The Some.hs of the
    # harness does not have this, since the new value is not smaller, and the
    # tests of a property need smaller ones
    some, there = re.subn(r'(?m)^  less c = \[d \| d <- "abA "', '''  less c = [succ c | c >= '0', c < '9'] ++ [d | d <- "abA "''', read(f'{harness}/harness/Some.hs')); assert there == 1; write(f'{out}/Some.hs', some)
    db = subprocess.run([f'{harness}/db.sh', ghc], capture_output=True, text=True, check=True).stdout.strip()
    code, said = run(ghc, '-XGHC2024', '-package-env', '-', '-XMultiWayIf', '-package-db', db, '-package', 'QuickCheck', '-package', 'template-haskell', '-O0', '-w', '-v0', '-dynamic', '-rtsopts', '-with-rtsopts=-M2500m',
                     f'-i{out}:{harness}/harness:{here}:{kit}/trusted:{harness}', '-outputdir', out, '-o', f'{out}/{m}', f'{out}/Main.hs')
    bad = code and ('failed', f'GHC refuses it: {why(said)}'); slow = float(os.environ.get('SLOW') or 1); budget = float(os.environ.get('BUDGET') or 100)
    if not code: code, said = run('-t', str(10 * budget), f'{out}/{m}', os.environ.get('CASES') or '4000', str(budget * slow))
    write(f'{out}/said', said); lines = [l.split('\t') for l in said.splitlines()]; refuses = {l[1]: l[2] for l in lines if l[0] == 'program' and len(l) == 3}
    for p in ps:
        x = next((l[2:] for l in lines if l[:2] == ['property', p] and len(l) == 4), None)
        row(p, *(bad or ('failed', f'it refuses the program itself at {refuses[p]}') if bad or p in refuses else x or ended(code, said)))
    for f in fs:
        mark = lambda rule: next((r for at, x, r in marks if at == f'{m}.{f}' and x == rule), None)
        seconds = [(l[2], l[3]) for l in lines if l[:2] == ['second', f] and len(l) == 4]; x = next((l[2:] for l in lines if l[:2] == ['function', f] and len(l) == 5), None); seen[f] = {r for r, _ in seconds}
        if bad or not x: row(f, *(bad or ended(code, said))); continue
        tried, all_, words = int(x[0]), int(x[1]), x[2]; in_time = f'{tried} of {all_} rules tried'; wants = [mark(r) for r, _ in seconds] + [mark('time')] * (tried < all_)
        if seconds: row(f, 'failed', f'{in_time}, and {len(seconds)} give another function with all the properties: ' + '; '.join(f'{r}: {w}' for r, w in seconds), all(wants) and '; '.join(wants))
        elif not all_: row(f, 'none', f'there is no rule for its types; {words}')
        elif tried < all_: row(f, 'none', f'{in_time}, and none of them gives another function with all the properties; {words}', wants[0] or '')
        else: row(f, 'passed', f'none of {all_} rules gives another function with all the properties; {words}')
    for at, x, r in marks:
        if at.split('.')[0] == m and not bad and x != 'time' and x not in seen.get(at.split('.', 1)[1], ()): print(f'note: free.list has {at} | {x}, which no function has any more', file=sys.stderr)

{'examples': examples, 'own': own, 'wrong': wrong, 'property': property_}[what]()
os.write(1, ''.join('\t'.join([kind, n, *r]) + '\n' for n, r in sorted(rows.items())).encode() + f'end {m}\n'.encode())
