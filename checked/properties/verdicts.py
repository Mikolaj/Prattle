#!/usr/bin/env python3
"""Reports for each property of a module what its tests found and whether it is
proved, and compares this with what its marks expect. properties.sh runs it.

usage: checked/properties/verdicts.py M SAID CODE

SAID is what the test program of MProps printed, and CODE its exit status, or
in words why there is no such program.

A property is *proved* only if AnTT says so now, for the tree Mprops
of MADE. AnTT has to accept the module Proved there, whose theorem
NAME-cannot-fail is about the machine on GHC's Core of the property, and
has to report that this theorem assumes nothing, neither a hole nor an
axiom. That the name is in the file is no proof.

make.sh has to have finished the tree, and the files that the tree was made
from have to be the current ones; otherwise the tree is about something
else. The cache is trusted here; prove.sh checks without it, and also that
the Core is what the linker writes now. For a theorem with the premise
`OrdLaws` the script reports that it holds for an order that obeys the laws
of `Ord`; prove.sh requires a case for it.

A run that reached a limit of time or memory has no answer: it is neither
passed nor failed, neither proved nor refused. The first line of SAID names
the tests of the module, one for each type at which a property is tested, so
that a test that the run did not reach is reported as missing.

A property is a line `p_NAME ::`. A line reports a name `p_NAME` without such
a line, and a module without any property.

Marks, each a line of the comment directly above the property:
  -- not proved: REASON    its proof was given up or not tried; the tree
                           leaves it out
  -- refuted: REASON       it is false, and the tests show it; it stays, so
                           that it is not stated again
  -- refuted, which no test shows: REASON
                           it is false, though the tests pass
  -- no answer: REASON     its tests run out of time or memory

A mark is about the property at all its types: it is enough if one of them is
as the mark says. No mark covers a run that crashed or never began.

A line that is not as the marks expect has `NOT AS EXPECTED` in it. With
ROWS=1 there is a line for each property and not for each test, so that its
name is the same whatever was found: KIND, NAME, passed, failed or none, WHAT
was reported, and, for an expected failure, `expected: REASON`, with tabs
between them. KIND is `property` for the tests and `property-theorem` for the
proof.
"""
import filecmp, glob, json, os, re, subprocess, sys

m, said, ended = sys.argv[1], open(sys.argv[2], errors='replace').read(), int(sys.argv[3]) if sys.argv[3].isdigit() else sys.argv[3]
here = os.path.dirname(os.path.abspath(__file__)); kit = os.path.dirname(here)
made = os.path.realpath(os.environ.get('MADE') or f'{kit}/../made'); tree = f'{made}/trees/{m.lower()}props'; rows = os.environ.get('ROWS') == '1'
says = lambda *command: subprocess.run(command, capture_output=True, text=True, check=True).stdout.strip()
program = says(f'{here}/of.sh', m); marks, REFUTED, HIDDEN = {}, 'refuted', 'refuted, which no test shows'
for b, n in re.findall(r"((?:^--.*\n)*)^(p_[\w']+) ::", text := open(f'{here}/{m}Props.hs').read(), re.M):
    marks[n] = dict(re.findall(rf'(?m)^-- (not proved|{HIDDEN}|{REFUTED}|no answer): (.*)', b))

def no_tree():
    """The reason why no property of the module counts as proved, whatever AnTT
    says.
    """
    src = f'{tree}/antt/src'; other = lambda f, g: not os.path.exists(g) or not filecmp.cmp(f, g, shallow=False)
    if not os.path.exists(f'{tree}/finished') or not os.path.exists(f'{src}/Proved.antt'): return 'make.sh did not finish this tree: run ./make.sh trees'
    for f, at in (f'{m}Props.hs', here), ('Say.hs', here), ('Said.hs', here), (f'{program}.hs', f'{kit}/programs'):
        if other(f'{at}/{f}', f'{tree}/source/{f}'): return f'the tree is of another {f} than that of today'
    # Mono.antt is written separately for each tree
    for f in glob.glob(f'{kit}/../trusted/*.antt') + glob.glob(f'{kit}/tree/*.antt'):
        if (b := os.path.basename(f)) != 'Mono.antt' and other(f, f'{src}/{b}'): return f'the tree has another {b} than the kit'
    if says(f'{kit}/from.sh', tree, *says(f'{here}/texts.sh', f'{m}Props').split('\n')) != open(f'{tree}/from.hands').read().strip(): return 'the tree is of other texts by hand than those of today'

def asked():
    """what AnTT reports for Proved: its exit status, 124 if it ran out of time;
    what the run took on trust without a proof; and each declaration
    """
    antt = os.path.realpath(os.environ.get('ANTT') or f'{kit}/../antt-target/release/antt')
    r = subprocess.run([f'{kit}/on', '-t', os.environ.get('LIMIT') or '600', antt, 'report', 'src/Proved.antt'], cwd=f'{tree}/antt', env=dict(os.environ, ANTT_CACHE_DIR=f'{tree}/cache'), capture_output=True, text=True)
    try: d = json.JSONDecoder().raw_decode(r.stdout[r.stdout.index('{'):])[0]
    except ValueError: return r.returncode or 1, [], {}
    return r.returncode, d['trust']['assumed'], {x['name']: x for x in d['declarations']}

def theorem(n):
    """The verdict on the theorem of a property: passed, failed or none, and the
    words for it.
    """
    x = decls.get(f'{n}-cannot-fail')
    if 'not proved' in marks[n]: return 'failed', 'not proved: ' + marks[n]['not proved']
    if REFUTED in marks[n] or HIDDEN in marks[n]: return 'failed', 'not proved: it is false'
    if none: return 'failed', f'NOT PROVED: {none}'
    if code in (3, 124) or code < 0: return 'none', f'no answer: AnTT met a limit at the theorems of the module, exit {code}'
    if code: return 'failed', f'NOT PROVED: AnTT refuses the theorems of the module, exit {code}'
    if not x: return 'failed', 'NOT PROVED: its theorem is not there'
    if x['status'] != 'admitted' or x['assumed']: return 'failed', f'NOT PROVED: its theorem is {x["status"]}'
    if rests := x['depends_on_holes'] + x.get('depends_on_axioms', []) or assumed: return 'failed', 'NOT PROVED: it assumes ' + ', '.join(rests)
    stated = re.search(rf"(?m)^pub {re.escape(n)}-cannot-fail : (.*(?:\n +.*)*)", open(f'{tree}/antt/src/Proved.antt').read())
    return 'passed', 'proved' + (', for an order that obeys the laws' if '→ OrdLaws ' in ' '.join(stated[1].split()) else '')

none = no_tree(); code, assumed, decls = (0, [], {}) if none or all({'not proved', REFUTED, HIDDEN} & set(k) for k in marks.values()) else asked()
last = (said.strip() or 'it printed nothing').split('\n')[-1][:200]
CUT = ('FAILED', ended) if isinstance(ended, str) else ('no answer', 'the run of the module was out of time') if ended == 124 else ('no answer', 'the run of the module was out of memory') \
    if ended in (137, 251) or ended == 1 and re.search(r'out of memory|[Hh]eap (overflow|exhausted)|[Ss]tack overflow', said) else ('FAILED', f'the test program ended before it, exit {ended}: {last}')
tests = {n: {} for n in marks}
if x := re.search(r'(?m)^tests: (.*)$', said):
    for t in x[1].split(', '): n, _, at = t.partition(' '); tests[n][at and f' {at}'] = CUT
for l in said.split('\n'):
    if x := re.match(rf"{m}\.(p_[\w']+)( at \w+)?: (passed|FAILED|idle|silent|no answer), (.*)", l): tests[x[1]][x[2] or ''] = x[3], x[4].rstrip()
EXPECT = (REFUTED, 'FAILED'), ('no answer', 'no answer')
# the tests print FAILED themselves, or it is set here for a run that crashed
heard = lambda word, more: 'died' if word == 'FAILED' and (word, more) == CUT else word
def missing(n, words):
    if rows: print('property', f'{m}.{n}', 'failed', words, sep='\t')
    else: print(f'{m}.{n}: {words}; NOT AS EXPECTED')
if not marks: missing('none', f'no property is recognised in {m}Props.hs: {ended}')
for n in sorted(set(re.findall(r"(?m)^(p_[\w']+)", text)) - set(marks)): missing(n, f'it has no line `{n} ::`, so it is not tested')
for n, k in marks.items():
    how, words = theorem(n); parts = []; ran = tests[n] or {'': CUT}; met = {heard(*x) for x in ran.values()}; unmet = [x for x, w in EXPECT if x in k and w not in met]
    for at, (word, more) in ran.items():
        why = next((k[x] for x, w in EXPECT if x in k and w == heard(word, more)), None)
        good = word == 'passed' and not unmet or why is not None; parts.append((at.strip(), word, more, why))
        if not rows: print(f'{m}.{n}{at}: {word}, {more}' + (f'; as expected: {why}' if why else '') + ('' if good and how != 'none' else '; NOT AS EXPECTED') + (f'; it is false, which no test shows: {k[HIDDEN]}' if HIDDEN in k else '') + f'; {words}')
    if rows:
        # it passes, although its mark says that the tests refute it
        bad = [p for p in parts if p[1] != 'passed']; denied = REFUTED in unmet and not bad
        of = 'failed' if denied else 'passed' if not bad else 'none' if all(p[1] == 'no answer' for p in bad) else 'failed'
        print('property', f'{m}.{n}', of, '; '.join(f'{at}{": " if at else ""}{word}, {more}' for at, word, more, _ in parts) + ('; but its mark says that the tests show it to be false' if denied else ''), *([f'expected: {bad[0][3]}'] if bad and all(p[3] for p in bad) else []), sep='\t')
        print('property-theorem', f'{m}.{n}', how, words, *([f'expected: {k["not proved"]}'] if 'not proved' in k else ['expected: it is false'] if {REFUTED, HIDDEN} & set(k) else []), sep='\t')
