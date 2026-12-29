#!/usr/bin/env python3
"""Reports for each property of a module what its tests found and whether it is
proved, and compares this with what its marks expect. properties.sh runs it.

usage: checked/properties/verdicts.py M SAID CODE

SAID is what the test program of MProps printed, and CODE its exit status, or
in words why there is no such program.

A property is *proved* only if AnTT says so now, for the tree Mprops of
MADE. AnTT has to accept the module Stated there, whose theorem NAME-stated
is what stated.py says about the machine on GHC's Core of the property,
and has to report that this theorem assumes nothing, neither a hole nor an
axiom. That a name is in a file is no proof.

make.sh has to have finished the tree with the current printer and library,
the files that the tree was made from have to be the current ones, and
its modules must not have been changed since; otherwise the tree is about
something else. The cache is trusted here; prove.sh checks without it, and
also that the Core is what the linker writes now. A theorem that requires
more than a value of each argument holds under a condition, which stated.py
reports: it is counted separately from those that are proved.

A run that reached a limit of time or memory has no answer: it is neither
passed nor failed, neither proved nor refused. The first line of SAID names
the tests of the module, one for each type at which a property is tested, so
that a test that the run did not reach is reported as missing.

A property is `idle` if its text, together with that of the helpers that it
uses, has more than one premise, `==>`: the harness counts premises by their
place in a run, so one that is never true could be hidden by another. A
property with a premise that no test reached is `idle` too. The harness
cannot count a premise that is written as an arm `is True` of a `case` or
an `if`, beside an arm that says more than `is False`. If such a property
passes, a note follows its verdict.

A property is a line `p_NAME ::`. A line reports a name `p_NAME` without such
a line, a function that gives a `Say` and is neither named like this nor used
by a property, and a module without any property.

Marks, each a line of the comment directly above the property:
  -- not proved: REASON    its proof was given up or not tried; the tree
                           leaves it out
  -- refuted: REASON       it is false, and the tests show it; it stays, so
                           that it is not stated again
  -- refuted, which no test shows: REASON
                           it is false, though the tests pass
  -- no answer: REASON     its tests run out of time or memory

A mark is about the property at all its types: it is enough if one of them
is as the mark says. No mark covers a run that crashed or never began. `no
answer` covers only the property at which the run of the module reached a
limit of time or of memory, or was killed (exit 137, which is taken for a
lack of memory), and not those after it.

A line that is not as the marks expect has `NOT AS EXPECTED` in it. With
ROWS=1 there is a line for each property and not for each test, so that its
name is the same whatever was found: KIND, NAME, passed, failed or none, WHAT
was reported, and, for an expected failure, `expected: REASON`, with tabs
between them. KIND is `property` for the tests and `property-theorem` for the
proof.
"""
import filecmp, glob, json, os, re, subprocess, sys
import stated

m, said, ended = sys.argv[1], open(sys.argv[2], errors='replace').read(), int(sys.argv[3]) if sys.argv[3].isdigit() else sys.argv[3]
here = os.path.dirname(os.path.abspath(__file__)); kit = os.path.dirname(here)
made = os.path.realpath(os.environ.get('MADE') or f'{kit}/../made'); tree = f'{made}/trees/{m.lower()}props'; rows = os.environ.get('ROWS') == '1'
says = lambda *command: subprocess.run(command, capture_output=True, text=True, check=True).stdout.strip()
marks, REFUTED, HIDDEN = {}, 'refuted', 'refuted, which no test shows'
for b, n in re.findall(r"((?:^--.*\n)*)^(p_[\w']+) ::", text := open(f'{here}/{m}Props.hs').read(), re.M):
    marks[n] = dict(re.findall(rf'(?m)^-- (not proved|{HIDDEN}|{REFUTED}|no answer): (.*)', b))

def no_tree():
    """The reason why no property of the module counts as proved, whatever AnTT
    says.
    """
    src = f'{tree}/antt/src'; other = lambda f, g: not os.path.exists(g) or not filecmp.cmp(f, g, shallow=False)
    if not os.path.exists(f'{tree}/finished') or not os.path.exists(f'{src}/Proved.antt'): return 'make.sh did not finish this tree: run ./make.sh trees'
    if os.environ.get('OLD'): return f'{os.environ["OLD"]}: run ./make.sh'
    if x := says(f'{kit}/from.sh', 'compare', f'{tree}/from.program', tree, f'{here}/{m}Props.hs'): return f'the tree was made from another {x} than the current one'
    # Mono.antt is written separately for each tree
    for f in glob.glob(f'{kit}/../trusted/*.antt') + glob.glob(f'{kit}/tree/*.antt'):
        if (b := os.path.basename(f)) != 'Mono.antt' and other(f, f'{src}/{b}'): return f'the tree has another {b} than the kit'
    if x := says(f'{kit}/from.sh', 'compare', f'{tree}/from.hands', tree, *says(f'{here}/texts.sh', f'{m}Props').split('\n')): return f'the tree was made from other handwritten files than the current ones: {x}'
    if not os.path.exists(f'{src}/Stated.antt') or open(f'{src}/Stated.antt').read() != theorems().text: return 'the tree has another Stated.antt than properties/stated.py writes now'
    if x := says(f'{kit}/from.sh', 'compare', f'{tree}/modules.sums', tree, 'modules'): return f'the modules of the tree are not those that make.sh left there: {x}'

def theorems():
    """the theorems of the tree, from stated.py"""
    if m not in read: read[m] = stated.Tree(tree, says(f'{here}/wanted.sh', f'{m}Props').split())
    return read[m]

def asked():
    """The result of AnTT for Stated: its exit status, 124 if it was out
    of time; the names that the run assumed without a proof; and each
    declaration.
    """
    antt = os.path.realpath(os.environ.get('ANTT') or f'{kit}/../antt-target/release/antt')
    r = subprocess.run([f'{kit}/on', '-t', os.environ.get('LIMIT') or '600', antt, 'report', 'src/Stated.antt'], cwd=f'{tree}/antt', env=dict(os.environ, ANTT_CACHE_DIR=f'{tree}/cache'), capture_output=True, text=True)
    try: d = json.JSONDecoder().raw_decode(r.stdout[r.stdout.index('{'):])[0]
    except ValueError: return r.returncode or 1, [], {}
    return r.returncode, d['trust']['assumed'], {x['name']: x for x in d['declarations']}

def theorem(n):
    """The verdict on the theorem of a property: passed, failed or none, and the
    words for it.
    """
    x = decls.get(f'{n}-stated')
    if 'not proved' in marks[n]: return 'failed', 'not proved: ' + marks[n]['not proved']
    if REFUTED in marks[n] or HIDDEN in marks[n]: return 'failed', 'not proved: it is false'
    if none: return 'failed', f'NOT PROVED: {none}'
    if code in (3, 124) or code < 0: return 'none', f'no answer: AnTT met a limit at the theorems of the module, exit {code}'
    if code: return 'failed', f'NOT PROVED: AnTT refuses the theorems of the module, exit {code}'
    if not x or n not in theorems().conditions: return 'failed', 'NOT PROVED: its theorem is not there'
    if x['status'] != 'admitted' or x['assumed']: return 'failed', f'NOT PROVED: its theorem is {x["status"]}'
    if rests := x['depends_on_holes'] + x.get('depends_on_axioms', []) or assumed: return 'failed', 'NOT PROVED: it assumes ' + ', '.join(rests)
    asks = '; '.join(theorems().conditions[n])
    return 'passed', 'proved' if not asks else f'CONDITIONAL: {asks}' if rows else f'proved, under a condition: {asks}'

unproved = all({'not proved', REFUTED, HIDDEN} & set(k) for k in marks.values()); read = {}; none = None if unproved else no_tree(); code, assumed, decls = (0, [], {}) if none or unproved else asked()
last = (said.strip() or 'it printed nothing').split('\n')[-1][:200]
CUT = ('FAILED', ended) if isinstance(ended, str) else ('no answer', 'the run of the module was out of time') if ended == 124 else ('no answer', 'the run of the module was out of memory') \
    if ended in (137, 251) or ended == 1 and re.search(r'out of memory|[Hh]eap (overflow|exhausted)|[Ss]tack overflow', said) else ('FAILED', f'the test program ended before it, exit {ended}: {last}')
tests = {n: {} for n in marks}; order = [t.partition(' ') for x in re.findall(r'(?m)^tests: (.*)$', said)[:1] for t in x.split(', ')]
for n, _, at in order: tests[n][at and f' {at}'] = CUT
for l in said.split('\n'):
    if x := re.match(rf"{m}\.(p_[\w']+)( at \w+)?: (passed|FAILED|idle|silent|no answer), (.*)", l): tests[x[1]][x[2] or ''] = x[3], x[4].rstrip()
EXPECT = (REFUTED, 'FAILED'), ('no answer', 'no answer'); DENIES = {REFUTED: 'the tests show it to be false', 'no answer': 'its tests have no answer'}
# the property that was being tested when the run of the module ended
stopped = next((n for n, _, at in order if tests[n][at and f' {at}'] is CUT), None)
# the word is from the tests, or it is about a run that ended before this
# property
heard = lambda n, word, more: 'died' if (word, more) == CUT and (word == 'FAILED' or n != stopped) else word
def missing(n, words):
    if rows: print('property', f'{m}.{n}', 'failed', words, sep='\t')
    else: print(f'{m}.{n}: {words}; NOT AS EXPECTED')
if not marks: missing('none', f'no property is recognised in {m}Props.hs: {ended}')
for n in sorted(set(re.findall(r"(?m)^(p_[\w']+)", text)) - set(marks)): missing(n, f'it has no line `{n} ::`, so it is not tested')
def again(b):
    """How many more premises a definition has than occur in its text. A local
    function with premises, in its text or through another local function,
    may be used at more than one place, and each further use counts.
    """
    heads = list(re.finditer(rf"(?m)(?:^ +(?:(?:where|let) +)?|\b(?:where|let) +|; *)(?!(?:where|let|in)\b)([a-z_][\w']*)(?: +[^\s=|]+)* +[=|](?!{OPS})", b)); its = {}
    for x, end in zip(heads, [x.start() for x in heads[1:]] + [len(b)]): its[x[1]] = its.get(x[1], '') + ' ' + re.split(r'\bin\b', b[x.end():end])[0]
    times = lambda n, t: len(re.findall(rf"(?<![\w'.]){re.escape(n)}(?![\w'])", t)); has = dict.fromkeys(its, 0)
    for _ in its: has = {n: t.count('==>') + sum(has[m] * times(m, t) for m in its if m != n) for n, t in its.items()}
    return sum(has[n] * max(0, times(n, b) - times(n, its[n]) - sum(x[1] == n for x in heads) - 1) for n in its)
def level(b, i, j):
    """The places of B from I to J that are outside the brackets that open
    there, and the end of this part: J, or the place where a bracket closes
    that was open before I.
    """
    deep, places = 0, set()
    for k in range(i, j):
        if b[k] in ')]}':
            if not deep: return places, k
            deep -= 1
        elif b[k] in '([{': deep += 1
        elif not deep: places.add(k)
    return places, j
def arms(b, i, j):
    """The start and the end of each arm of the case or the if from I to J; an
    empty list if it is another expression.
    """
    i = re.compile(r'\s*').match(b, i).end(); places, j = level(b, i, j)
    if b[i:i + 1] == '(' and not b[(end := level(b, i + 1, j)[1]) + 1:j].strip(): return arms(b, i + 1, end)
    words = [m for m in re.compile(r"(?<![\w'])(?:case|of|if(?=\s*\|)|if|then|else)(?![\w'])").finditer(b, i, j) if m.start() in places]
    if not words or words[0].start() != i or words[0][0] not in ('case', 'if'): return []
    # the words that belong to this expression, and not to a case or an if
    # inside it
    bar = re.compile(r'if\s*(?=\|)').match(b, i); at = {}; open_ = 0
    for m in words[1:]:
        if m[0] == words[0][0] and not re.match(r'if\s*\|', b[m.start():j]): open_ += 1
        elif m[0] in (('of',) if words[0][0] == 'case' else ('then', 'else')):
            if not open_: at.setdefault(m[0], m)
            elif m[0] != 'then': open_ -= 1
        if 'of' in at or 'else' in at: break
    if words[0][0] == 'if' and not bar: return [(at['then'].end(), at['else'].start()), (at['else'].end(), j)] if len(at) == 2 else []
    if not bar and not at: return []
    i = bar.end() if bar else re.compile(r'\s*').match(b, at['of'].end()).end()
    if b[i:i + 1] == '{': i += 1; lines = r'(?!)'
    else: col = i - b.rfind('\n', 0, i) - 1; lines = rf'\n {{{col}}}(?=\S)'; j = min([j, *(m.start() for m in re.compile(rf'\n {{0,{col - 1}}}(?=\S)').finditer(b, i, j))] if col else [j])
    places, j = level(b, i, j); cuts = [i, *(m.start() for m in re.compile(rf';|{lines}|(?<!{OPS[:-1]})\|(?!{OPS[:-1]})').finditer(b, i, j) if m.start() in places), j]
    return [(to, y) for x, y in zip(cuts, cuts[1:]) if (to := next((m.end() for m in re.compile(r'->').finditer(b, x, y) if m.start() in places), 0))]
def ends(b, i, j):
    """The expressions that can be the result of the one from I to J: for a case
    or an if, those of its arms.
    """
    return [e for a in it for e in ends(b, *a)] if (it := arms(b, i, j)) else [' '.join(b[i:j].split()).strip('() ')]
def says_true(b):
    """Whether a case or an if has an arm `is True`, and beside it an arm that
    says more than `is True` or `is False`.
    """
    for m in re.finditer(r"(?<![\w'])(?:case|if)(?![\w'])", b):
        # it ends with its line and the lines that are indented more, and before
        # a `then` or an `else` of an enclosing if
        deep = len(re.search(r'(?m)^( *)\S?.*\Z', b[:m.end()])[1]); places, j = level(b, m.start(), len(b)); open_ = 0
        for x in re.compile(rf"(?<![\w'])(?:if(?!\s*\|)|then|else)(?![\w'])|[;,]|(?<![\w'])(?:where|in)(?![\w'])|\n {{0,{deep}}}(?=\S)(?!(?:then|else)\b|(?!\|\s){OPS})").finditer(b, m.start(), j):
            if x.start() not in places: continue
            if x[0] == 'if': open_ += 1
            elif x[0] in ('then', 'else') and open_: open_ -= x[0] == 'else'
            elif x[0] in ('then', 'else') or m[0] == 'if': j = x.start(); break
        them = [ends(b, *a) for a in arms(b, m.start(), j)]
        if ['is True'] in them and {e for es in them for e in es} - {'is True', 'is False'}: return True
    return False
# each begins at the margin
blocks = re.split(r'\n(?=\S)', re.sub(r'(?m)(?<!\S)--.*$|\{-[\s\S]*?-\}', '', text)); gives, uses = [], {}
# for each function the number of premises in its text, and the names that it
# uses, each as often as it occurs
arrows, calls, true_in, OPS = {}, {}, set(), r"[!#$%&*+./<=>?@\\^|~:-]+"
for b in blocks:
    # of the same length as before, for the columns
    b = re.sub(r"""(?<![\w'])'(?:[^'\\\n]|\\[^\n]+?)'|"(?:[^"\\]|\\.)*\"""", lambda x: '"' + ' ' * (len(x[0]) - 2) + '"', b)
    if x := re.match(r"([a-z_][\w', ]*?)\s*::([\s\S]*)", b): gives += [n for n in re.split(r'\s*,\s*', x[1]) if re.search(r'\bSay\s*$', x[2])]
    elif ws := re.findall(rf"[\w']+|{OPS}", b):
        # a function that is defined in infix form
        infix = re.match(rf"[\w']+\s*(?:`([\w']+)`|((?!(?:=|\||::|@)(?!{OPS})){OPS}))", b)
        n = infix[1] or infix[2] if infix else next((w for w in ws if w != '!'), ws[0]); uses.setdefault(n, set()).update(ws); true_in |= {n} if says_true(b) else set(); arrows[n] = arrows.get(n, 0) + ws.count('==>') + again(b); calls.setdefault(n, []).extend(ws)
def premises(n, on_the_way=()):
    """How many premises the definition of N has, including those of a helper
    for each use of it.
    """
    return arrows.get(n, 0) + sum(premises(x, (*on_the_way, n)) for x in calls.get(n, ()) if x in calls and x != n and x not in on_the_way)
def reached(todo):
    "these functions and all that they use"
    seen, todo = set(), list(todo)
    while todo:
        if (n := todo.pop()) not in seen: seen.add(n); todo += uses.get(n, ())
    return seen
used = reached(n for n in uses if n.startswith('p_') or n == 'instance')
for n in gives:
    if not n.startswith('p_') and n not in used: missing(n, 'it gives a Say, and is neither called p_.. nor used by a property, so it is not tested')
for n, k in marks.items():
    k_ = premises(n)
    if k_ == 1: tests[n] = {at: ('idle', f'no test met its premise; {x[1]}') if x[0] == 'passed' and 'premise met in ' not in x[1] else x for at, x in tests[n].items()}
    if k_ > 1: tests[n] = {at: x if x[0] == 'FAILED' else ('idle', f'it has {k_} premises, and it is not known which of them the tests met; {x[0]}, {x[1]}') for at, x in (tests[n] or {'': CUT}).items()}
    how, words = theorem(n); parts = []; ran = tests[n] or {'': CUT}; met = {heard(n, *x) for x in ran.values()}; unmet = [x for x, w in EXPECT if x in k and w not in met]
    for at, (word, more) in ran.items():
        why = next((k[x] for x, w in EXPECT if x in k and w == heard(n, word, more)), None)
        if word == 'passed' and reached([n]) & true_in: more += '; note: it has an arm `is True`, and it is not known how many tests reached only that arm'
        good = word == 'passed' and not unmet or why is not None; parts.append((at.strip(), word, more, why))
        if not rows: print(f'{m}.{n}{at}: {word}, {more}' + (f'; as expected: {why}' if why else '') + ('' if good and how != 'none' else '; NOT AS EXPECTED') + (f'; it is false, which no test shows: {k[HIDDEN]}' if HIDDEN in k else '') + f'; {words}')
    if rows:
        # it passes at a type, and at no type is it as this mark says
        bad = [p for p in parts if p[1] != 'passed']; excused = all(p[3] for p in bad); denied = excused and len(bad) < len(parts) and unmet
        of = 'failed' if denied else 'passed' if not bad else 'none' if all(p[1] == 'no answer' for p in bad) else 'failed'
        print('property', f'{m}.{n}', of, '; '.join(f'{at}{": " if at else ""}{word}, {more}' for at, word, more, _ in parts) + (f'; but its mark says that {" and ".join(DENIES[x] for x in unmet)}' if denied else ''), *([f'expected: {bad[0][3]}'] if bad and excused and not denied else []), sep='\t')
        print('property-theorem', f'{m}.{n}', how, words, *([f'expected: {k["not proved"]}'] if 'not proved' in k else ['expected: it is false'] if {REFUTED, HIDDEN} & set(k) else []), sep='\t')
