#!/usr/bin/env python3
"""Has AnTT compute each clause that is still `?clause` in
DIR/antt/src/MODULE.antt, inserts it, and checks the file.

usage: checked/clause.py DIR MODULE [again]

`again`: recomputes all clauses, which is needed after a change of a type, a
table or an `ok`.

The lemma is `NAME-is .. → LEFT ≡ ?clause`, an `unfolding` line, and
`NAME-is .. = refl`. Where the clause of a lambda is `gives E`, its plain
function is E, which replaces `?plain`; the same is done where all tests of
the clause end in a `gives`. A name that is in no `use` line is imported if
exactly one module of the tree has it.
"""
import json, os, re, shutil, subprocess, sys
from codes import unfinished, waits

base, name = sys.argv[1].rstrip('/'), sys.argv[2]; kit = os.path.dirname(os.path.abspath(__file__))
path = f'{base}/antt/src/{name}.antt'; text = first_text = open(path).read()
antt = [f'{kit}/on', '-t', '900', os.path.realpath(os.environ.get('ANTT') or f'{kit}/../antt-target/release/antt')]
env = dict(os.environ, ANTT_CACHE_DIR=os.path.realpath(f'{base}/cache'))

def check(folder='antt', cache='cache'):
    r = subprocess.run(antt + ['check', '--allow-holes', '-j', '1', *(['--no-advice'] if folder == 'shown' else []), f'src/{name}.antt'], cwd=f'{base}/{folder}',
                       env=dict(env, ANTT_CACHE_DIR=os.path.realpath(f'{base}/{cache}')), capture_output=True, text=True)
    if r.returncode == 124: print(f'{name}: a time limit was reached'); sys.exit(124)
    return r.returncode, r.stdout + r.stderr

# The clause is printed from a copy of the tree in which the arithmetic of
# integers does not unfold, so that `x +ℤ pos 1` stays as it is.
# The copy proves nothing: its output is checked over the real tree.
SHUT = ['eqb_ℤ', 'ltb_ℤ', 'magnitude', '◌%ℤ◌', '◌*ℤ◌', '◌+ℤ◌', '◌-ℤ◌', '◌/ℤ◌']
shown_text = ''
def shown(text):
    global shown_text
    text = re.sub(r'(?m)^from RattleIntegers.Integer use\s+(.*(?:\n    .*)*)', lambda m: 'from RattleIntegers.Integer use '
                  + ', '.join(['ℤ'] + [x for x in re.split(r',\s*', m.group(1).strip()) if x not in SHUT + ['ℤ']]), text)
    text = text.replace('\nfrom Deep.Machine', f'\nfrom Deep.Shut use {", ".join(SHUT)}\nfrom Deep.Machine', 1)
    text, at_types = without_rels(text); shown_text = text; to = f'{base}/shown/src'; os.makedirs(to, exist_ok=True)
    def put(p, s):
        if not os.path.exists(p) or open(p).read() != s: open(p, 'w').write(s)
    for f in os.listdir(f'{base}/antt/src'): put(f'{to}/{f}', shut_dictionary(open(f'{base}/antt/src/{f}').read()))
    run = open(f'{to}/Run.antt').read(); old = [l for l in run.split('\n') if l.startswith('from RattleIntegers.Integer use')]; assert len(old) == 1
    run = re.sub(r"(?m)^(choose' .*)eqb_ℤ", r'\1literal-eq', run)
    put(f'{to}/Run.antt', run.replace(old[0], f'from Deep.Shut use literal-eq, {", ".join(SHUT)}\nfrom RattleIntegers.Integer use pos, ℤ'))
    put(f'{to}/Shut.antt', open(f'{kit}/Shut.antt').read())
    if at_types: put(f'{to}/ShownAt.antt', at_types)
    put(f'{to}/Lib.antt', open(f'{to}/Lib.antt').read() + 'pub mod Shut\n' + ('pub mod ShownAt\n' if at_types else '')); put(f'{to}/{name}.antt', text)
    put(f'{base}/shown/antt-project.json', open(f'{base}/antt/antt-project.json').read())
    code, out = check('shown', 'cache-shown'); at_limit('check', code, out)
    # AnTT cuts a message at 4096 bytes and says so; its JSON report has the
    # full text
    if '[cut: the first ' in out or 'normal form not shown' in out: uncut.update(whole())
    # this name occurs only in the copy: no Haskell function has a hyphen in its
    # name
    return out.replace('literal-eq', 'eqb_ℤ')

# `limits`: the runs over the copy that met a limit, with their messages;
# `lost`: what is unknown because of that
uncut, limits, lost = {}, {}, []
# AnTT wraps long messages
steps = lambda s: 'at the step limit' in ' '.join(s.split())
# the messages about limits other than the step limit
beside = lambda out: [m for m in re.split(r'\n(?=src/)', out) if ': ResourceLimit: ' in m.split('\n')[0] and not steps(m)]
def at_limit(run, code, out):
    """Notes a run over the copy that was killed or met a limit, even if AnTT
    also refused something and so ended with 1: what such a run does not
    show may exist all the same. The step limit is not noted, since it says
    something about the clause, as in put.sh.
    """
    met = beside(out)
    if met or code not in (0, 1, 3) or code == 3 and not steps(out):
        limits[run] = f'no answer, AnTT ended with {code} over the copy that shows the clauses: ' + ' / '.join(' '.join(m.split())[:200] for m in met or out.split('\n') if m.strip() and not steps(m))[-500:]
def lose(w, run):
    if run in limits: lost.append(f'{w}: {limits[run]}')

def shut_dictionary(t):
    """For the copy: the file of a dictionary that is built from one with type
    variables, such as that of `Eq [Char]`, changed so that the name of the
    dictionary does not unfold. Unfolded, it contains the relations of its
    types, and these contain the program: the clause of `x == "Sun"` was over
    65536 bytes. With this change the clause has `eq_list_char_dict.0 x y`,
    which `refl` unfolds over the real tree.
    """
    w = re.match(r'-- \S+?`\$[fd]\S*: printed by ', t) and (DICTIONARIES or re.search(r'(?m)^from Deep\.Eq\w+\s+\(with_var ', t)) and re.search(r'-- ---- the function\s+abbrev pub (\S+)_type :', t)
    if w and DICTIONARIES and w[1] not in DICTIONARIES and DICTIONARIES != ['all'] and ' (with_var ' not in t: return t
    return re.sub(rf'(?m)^abbrev (?=pub {re.escape(w[1])} :)', '', t) if w else t

# The other dictionaries unfold in the copy, so that `x + y` at a known type is
# that of AnTT. If a callee is given one of them, as `genericTake` is given that
# of `Integral Integer`, and its result is taken apart, then the clause has the
# dictionary written out, hundreds of lines, and AnTT refuses the clause. In
# that case this script starts again, twice: once to find out which dictionaries
# are given to callees, and once with these kept as names.
DICTIONARIES = os.environ.get('DICTIONARIES', '').split()
def once_more(which):
    open(path, 'w').write(first_text); sys.stdout.flush(); os.execve(sys.executable, [sys.executable, *sys.argv], dict(os.environ, DICTIONARIES=which))

# Why a clause has `unfinished`: the places in Run.antt and in Types.antt that
# return it, each with a separate name in a second copy, and what each name
# means
WHY = [('Types.antt', "move (any i) (any j) P x = move_any i j (λ k. P (any k)) x", "move (any i) (any j) P x = cond (eqb i j) (move_any i j (λ k. P (any k)) x) (why-type (any i) (any j))"),
       ('Types.antt', "from std.Bool use Bool, false, true, ◌&&◌", "from std.Bool use Bool, cond, false, true, ◌&&◌"), ('Types.antt', "move _ _ P x = unfinished", "move a b P x = why-type a b"), ('Types.antt', "move_fun _ _ P x = unfinished", "move_fun a b P x = why-type (later a) (later b)"),
       ('Run.antt', "take r _ _ = unfinished", "take r (closure' _ _) t = why-function t\ntake r _ t = why-value t"),
       ('Run.antt', "meet r (later (a ⇒ c)) f _ t = unfinished", "meet r (later (a ⇒ c)) f _ t = why-outcomes (later (a ⇒ c)) t"), ('Run.antt', "meet r (pure a b) f _ t = unfinished", "meet r (pure a b) f _ t = why-type (pure a b) t"),
       ('Run.antt', "(supply program r env xs c f) unfinished", "(supply program r env xs c f) why-dictionary"), ('Run.antt', "run zero s t = unfinished", "run zero s t = why-steps")]
SAYS = {'why-type': 'a value of the type {} is used where one of the type {} is expected', 'why-function': 'a function without an entry, or without its arguments, is used where a value of the type {} is expected',
        'why-value': 'a number or a constructor is used where a value of the type {} is expected', 'why-outcomes': 'a function that may have no value, of the type {}, is used where one of the type {} is expected, for example as an argument of `map`',
        'why-dictionary': 'a dictionary that is free in a loop or a lambda is not the one that its entry names', 'why-steps': 'the run does not terminate: a loop has no entry'}
def reasons(wanted):
    """Prints for each clause of the copy where its run reached `unfinished`,
    found with a second copy; this is only information for the reader.
    """
    to = f'{base}/why/src'; shutil.rmtree(f'{base}/why', ignore_errors=True); shutil.copytree(f'{base}/shown', f'{base}/why')
    for f in ('Types.antt', 'Run.antt'):
        t = open(f'{to}/{f}').read()
        for g, a, b in WHY:
            if g == f: assert t.count(a) == 1, a; t = t.replace(a, b)
        if f == 'Types.antt':
            its = 'pub why-type : {A : Type 0} → Ty → Ty → Outcome A\nwhy-type _ _ = unfinished\n\n' + ''.join(f'pub why-{x} : {{A : Type 0}} → Ty → Outcome A\nwhy-{x} _ = unfinished\n\n' for x in ('function', 'value')) + 'pub why-outcomes : {A : Type 0} → Ty → Ty → Outcome A\nwhy-outcomes _ _ = unfinished\n\n' \
                + ''.join(f'pub why-{x} : {{A : Type 0}} → Outcome A\nwhy-{x} = unfinished\n\n' for x in ('dictionary', 'steps'))
            t = t.replace("-- `As` says what the type variables stand for.", its + "-- `As` says what the type variables stand for.", 1)
        else: t = t.replace('from Deep.Types use ', 'from Deep.Types use why-type, why-function, why-value, why-outcomes, why-dictionary, why-steps, ', 1)
        open(f'{to}/{f}', 'w').write(t)
    r = subprocess.run(antt + ['report', '--allow-holes', '--no-advice', f'src/{name}.antt'], cwd=f'{base}/why', env=dict(env, ANTT_CACHE_DIR=os.path.realpath(f'{base}/cache-shown')), capture_output=True, text=True)
    try: d = json.JSONDecoder().raw_decode(r.stdout[r.stdout.index('{'):])[0]
    except ValueError: return
    goals = {g.get('name', '').lstrip('?'): re.sub(r'\s+', ' ', g.get('computed') or (g.get('goal') or {}).get('normal') or '') for x in d['declarations'] for g in x.get('goals', [])}
    for i, w in wanted:
        said = {}
        for m in re.finditer(r'why-\w+(?: \{[^{}]*\})*', g := goals.get(f'shown{i}', '')):
            k, at, xs = m[0].split()[0], m.end() + 1, []
            for _ in range(SAYS[k].count('{}')): end = closing(g, at) if g[at:at + 1] == '(' else re.compile(r'[ )\]]|$').search(g, at).start(); xs.append(g[at:end].strip('()')); at = end + 1
            said[SAYS[k].format(*xs)] = 1
        for x in list(said)[:4]: print(f'{w}: why `unfinished`: {x[:400]}')
    shutil.rmtree(f'{base}/why', ignore_errors=True)

def whole():
    """The goals of the holes of the copy, by name and uncut, from `antt
    report`.
    """
    r = subprocess.run(antt + ['report', '--allow-holes', '--no-advice', f'src/{name}.antt'], cwd=f'{base}/shown', env=dict(env, ANTT_CACHE_DIR=os.path.realpath(f'{base}/cache-shown')), capture_output=True, text=True)
    if r.returncode == 124: print(f'{name}: a time limit was reached'); sys.exit(124)
    at_limit('report', r.returncode, r.stdout + r.stderr)
    try: d = json.JSONDecoder().raw_decode(r.stdout[r.stdout.index('{'):])[0]
    except ValueError: return {}
    # the report calls `normal` what a printed goal calls `unfolded`
    of = lambda g: by_import(re.sub(r'\s+', ' ', g.get('computed') or (g.get('goal') or {}).get('normal') or ''))
    return {g['name'].lstrip('?'): of(g).replace('literal-eq', 'eqb_ℤ') for x in d['declarations'] for g in x.get('goals', []) if of(g) and g.get('name')}

def canon(v):
    """The type variables in a callee's import in the form in which AnTT prints
    them, without the variable that AnTT adds after them.
    """
    v = re.sub(r"\(λ [\w']+\. Unit \{0\}\)", 'no_vars', re.sub(r'\s+', ' ', v)).strip()
    while (w := re.sub(r"\(λ ([\w']+)\. ((?:[^()λ]|\([^()]*\))*) \1\)", r'(\2)', v)) != v: v = w
    while v[:1] == '(' and closing(v, 0) == len(v): v = v[1:-1].strip()
    # AnTT leaves out the brackets of `(List ℕ) × ℤ`
    m = re.fullmatch(r"λ ([\w']+)\. (.*) \1", v); return re.sub(r'[()]', '', m[2] if m else v)

# the import of a callee that has type variables, at the types at which it is
# used here
AT = re.compile(r'(?m)^from (Deep\.Eq\w+)\s+(\(with_var (?:(?! use\b)[\s\S])*) use\s+(.*(?:\n    .*)*)')
# their names are rels-0, rels-1: no Haskell function has a hyphen in its name
rels = []
def without_rels(text):
    """For the copy: gives the relations of these types names that do not
    unfold. Unfolded, each contains the program, and the clause is longer
    than AnTT can print at all.
    """
    rels.clear()
    head = re.search(r'(?m)^mod \S+((?:(?!\bwhere\b)[\s\S])*)where', text); its, at = [], head[1].find('(')
    while at >= 0: its.append(head[1][at + 1:].split()[0]); at = head[1].find('(', closing(head[1], at))
    def shut(m):
        at = closing(m[2], 0); rels.append((m[2][:at], ' '.join(m[2][at:].split())))
        return f'from {m[1]} {m[2][:at]} {" ".join(["(rels-%d" % (len(rels) - 1), *its])}) use\n    {m[3]}'
    out = AT.sub(shut, text)
    if not rels: return text, None
    uses = re.findall(r'(?m)^from .*(?:\n    .*)*', AT.sub('', text))
    made = f'mod ShownAt{head[1]}where\n' + '\n'.join(uses) + ''.join(f'\n\npub rels-{i} : (i : ℕ) → Deep.Rules.Rel program ({v} i)\nrels-{i} = {r}' for i, (v, r) in enumerate(rels)) + '\n'
    return re.sub(r'(?m)^from (?=Deep\.Eq\w+\s+\(with_var )', f'from Deep.ShownAt use {", ".join(f"rels-{i}" for i in range(len(rels)))}\nfrom ', out, count=1), made

def by_import(s):
    """Replaces a callee that has type variables by its name, where these
    variables stand for what its `use` line says: AnTT prints the name
    with the module and its parameters. This has changed the text of
    closedBest in the tree `order`, and its last line that of five clauses
    in `groupofprops` and `strictprops`; no test is known to fail if it is
    removed.
    """
    end = lambda i: closing(s, i) if s[i:i + 1] == '(' else re.compile(r'[ )\]]|$').search(s, i).start()
    # in the order of `rels`: bytes and characters are both ℕ, so only the
    # relations tell which `map` it is
    for i, m in enumerate(AT.finditer(text)):
        # also `foldr as foldr2`
        want, its = canon(m[2][:closing(m[2], 0)]), ' '.join(m[2][closing(m[2], 0):].split()); at = 0; called = dict((x + ' as ' + x).split(' as ')[:2] for x in re.split(r',\s*', m[3].strip()))
        while f := re.compile(rf"(?<![\w.]){re.escape(m[1])}\.([^\s()]+) ").search(s, at):
            at = a = f.end(); b = end(a)
            if f[1] in called and canon(s[a:b]) == want and s[b:b + 1] == ' ' and ((r := s[b + 1:end(b + 1)]) in (f'rels-{i}', its) or not re.match(r'rels-|\(with_rel ', r)): s = s[:f.start()] + called[f[1]] + s[end(b + 1):]; at = f.start()
    return re.sub(r'(?<![\w-])rels-(\d+)\b(?: Vars VarRs| As Rs)?', lambda m: rels[int(m[1])][1] if int(m[1]) < len(rels) else m[0], s)

longs = []
def long_form(w):
    """The goal of the lemma w, from `antt nf`, which has no limit of its own,
    unlike the display of a goal: for a clause with many cases.
    """
    text = shown_text; m = re.search(rf'(?m)^{re.escape(w)} :((?:(?!≡ )[\s\S])*?≡) unfinished\n(unfolding [^\n]*\n(?:(?! *\S+-is )[^\n]+\n)*)', text)
    # in a section, whose variables would have to be passed
    if not m: return None
    to = f'{base}/shown/src/{name}.antt'; s = shown_text.replace(m[0], f'{w}-long : Type 0\n{m[2]}{w}-long ={m[1]} unfinished\n\n{m[0]}', 1); open(to, 'w').write(s)
    r = subprocess.run(antt + ['nf', f'src/{name}.antt', f'{w}-long'], cwd=f'{base}/shown', env=dict(env, ANTT_CACHE_DIR=os.path.realpath(f'{base}/cache-shown')), capture_output=True, text=True)
    # appended, if several clauses are too long
    out = re.sub(r'\s+', ' ', r.stdout); open(f'{base}/out/{name}.long', 'a' if longs else 'w').write(f'-- {w}\n{r.stdout}{r.stderr}\n'); longs.append(w)
    depth, at = 0, 0
    for i, c in enumerate(out):  # the part after the last arrow
        depth += (c in '([{') - (c in ')]}')
        if c == '→' and depth == 0: at = i + 1
    return out[at:].strip() if at and out.rstrip().endswith('unfinished') else None

def closing(s, i):
    "the place after the bracket that closes the one at i"
    depth = 0
    for j in range(i, len(s)):
        depth += (s[j] in '([') - (s[j] in ')]')
        if depth == 0: return j + 1
    return len(s)

def parts_taken(s):
    """Simplifies a projection from a tuple that is written out: `(a, (b,
    c)).1.0` is b. It comes from the fields of a constructor, and AnTT
    accepts no tuple without a type there.
    """
    at = 0
    while m := re.compile(r'\)\.([01])(?![\d\w])').search(s, at):
        depth, i, comma = 0, m.start(), None
        while True:
            depth += (s[i] in ')]}') - (s[i] in '([{')
            if depth == 0: break
            # the first comma: `(a, b, c)` is `(a, (b, c))`
            if s[i] == ',' and depth == 1: comma = i
            i -= 1
        if comma is None: at = m.end(); continue
        x = s[i + 1:comma].strip() if m[1] == '0' else s[comma + 1:m.start()].strip()
        s = s[:i] + (x if ' ' not in x or x[0] in '([' and closing(x, 0) == len(x) else f'({x})') + s[m.end():]; at = 0
    return s

def nice(s):
    """The clause as you would write it: without motives that are not needed,
    and with the tests by their names.
    """
    s = re.sub(r'\s+', ' ', s)
    at = 0
    while m := re.compile(r' as \(').search(s, at):
        end = closing(s, m.end() - 1); x = re.search(r'elim (\S+)$', s[:m.start()]); cases = s[end:closing(s, s.index('[', end))]
        # AnTT needs a motive where the cases use the scrutinee again, and where
        # they are functions that get their argument here, as in the `ok` of a
        # callee whose argument is a call: `init (init xs)`
        if x and re.search(rf"(?<![\w'.]){re.escape(x[1])}(?![\w'])", cases) or s.startswith(') record {}', end + len(cases)): at = end
        else: s = s[:m.start()] + s[end:]
    s = re.sub(r'elim (\w+) \[ \|? ?pos (\w+) ↦ (?:eqb \2 (\d+)|is_eq \(compare \2 (\d+)\)) \| negsuc \w+ ↦ false \]', lambda m: f'eqb_ℤ {m[1]} (pos {m[3] or m[4]})', s)
    for sign in ('',):
        for of, suc, test in (('is_eq', '', 'eqb'), ('is_le', 'suc ', 'ltb'), ('is_le', '', 'leb')):
            at = 0
            while (i := s.find(f'{of} (compare{sign} ', at)) >= 0:
                j = closing(s, i + len(of) + 1); inside = s[i + len(f'{of} (compare{sign} '):j - 1]
                k = closing(inside, 0) if inside[0] == '(' else inside.index(' ')
                # a projection from the expression in the brackets, such as `(f
                # x).1`
                k = re.compile(r'(?:\.\d+)*').match(inside, k).end()
                a, b = inside[:k], inside[k + 1:]
                if suc and not a.startswith('(suc '): at = j; continue
                s = s[:i] + f'{test}{sign} {a[5:-1] if suc else a} {b}' + s[j:]
    # `eqb_ℤ` of an `Int` and a literal, which AnTT prints unfolded, as a
    # function of its second number
    s = re.sub(r'\(elim (\w+|\([^()]*\)) \[ \|? ?pos (\w+) ↦ λ (\S+)\. elim \3 \[ \|? ?pos (\w+) ↦ eqb \2 \4 \| negsuc \w+ ↦ false \] \| negsuc \w+ ↦ λ \w+\. false \]\) (\((?:pos|negsuc) \d+\))', r'(eqb_ℤ \1 \5)', s)
    s = re.sub(r'magnitude \(pos (\d+)\)', r'\1', s)
    # a plain function from a file with type variables, printed with what these
    # stand for: the import already has `program`
    s = re.sub(r'\(no_rels program\)|(?<![\w-])no_rels program(?![\w-])', 'no_rels', re.sub(r'(?<![\w-])with_rel program ', 'with_rel ', s))
    # in the form that `ok` uses, see Turns.antt
    s = re.sub(r'ends \(λ (\w+)\. to_next \(([^()]+|\([^()]*\)) \1\)\) ', r'short (\2) ', s)
    # a literal that is known not to be below 0
    for m in reversed(list(re.finditer(r'cond \(ltb_ℤ \(pos (\d+)\) \(pos (\d+)\)\) throws \(', s))):
        if int(m[1]) >= int(m[2]): j = closing(s, m.end() - 1); s = s[:m.start()] + s[m.end():j - 1] + s[j:]
    return s

def closed_tests(s):
    """Decides each test between two literals; `refl` checks the result."""
    while m := re.search(r'cond \(eqb_ℤ \(((?:pos|negsuc) \d+)\) \(((?:pos|negsuc) \d+)\)\) ', s):
        a = m.end(); b = closing(s, a) if s[a] == '(' else s.index(' ', a)
        c = b + 1; d = closing(s, c) if s[c] == '(' else re.compile(r'[ )\]]|$').search(s, c).start()
        s = s[:m.start()] + (s[a:b] if m[1] == m[2] else s[c:d]) + s[d:]
    return s

BITS = 'word_of wrap_int modulo difference eqb_ℤ ltb_ℤ leb_ℤ'
def computed_bits(s):
    """For a clause with operations on bits: computes the expressions that have
    only literals, such as the distance of a shift, and decides their tests;
    `refl`, with the names of BITS unfolded, checks the result.
    """
    n = r'(\d+)'; z = r'\(pos (\d+)\)'; w = 1 << 64
    rules = [(rf'wrap_int {z}', lambda a: f'(pos {a})' if a < w // 2 else None), (rf'word_of {z}', lambda a: str(a % w)), (r'(?<=\()\((pos \d+)\)(?=\))', None),
             (rf'(?<![\w.^])(?<!\^ ){n} \^ {n}(?![\w.])', lambda a, b: str(a ** b) if b < 65 else None), (rf'\({n}\)', lambda a: str(a)),
             (rf'(?<=\(){n} % {n}(?=[ )])', lambda a, b: str(a % b) if b else None)]
    tests = [(rf'cond \(ltb {n} {n}\) ', lambda a, b: a < b), (rf'cond \(eqb {n} {n}\) ', lambda a, b: a == b), (rf'cond \(ltb_ℤ {z} {z}\) ', lambda a, b: a < b)]
    while True:
        old = s
        for r, f in rules:
            s = re.sub(r, lambda m: m[1] if f is None else (lambda v: m[0] if v is None else v)(f(*map(int, m.groups()))), s)
        for r, f in tests:
            if m := re.search(r, s):
                a = m.end(); b = closing(s, a) if s[a] == '(' else s.index(' ', a)
                c = b + 1; d = closing(s, c) if s[c] == '(' else re.compile(r'[ )\]]|$').search(s, c).start()
                s = s[:m.start()] + (s[a:b] if f(int(m[1]), int(m[2])) else s[c:d]) + s[d:]
        s = s.strip()
        if s == old: return s[1:-1] if s[0] == '(' and closing(s, 0) == len(s) else s

def left_side(s):
    "the left side of the goal `CLAUSE ≡ unfinished`, which AnTT may print as `Path T CLAUSE unfinished` or `◌≡◌ {A = T} CLAUSE unfinished`"
    s = s.strip()
    if s.startswith('Path ('): s = s[closing(s, len('Path ')):]
    elif s.startswith('◌≡◌ {'): s = s[closing(s.replace('{', '(').replace('}', ')'), len('◌≡◌ ')):]
    s = s.strip().removesuffix('unfinished').strip().removesuffix('≡').strip()
    return s[1:-1] if s[0] == '(' and closing(s, 0) == len(s) else s

def test_itself(e):
    "`cond T true false` is T"
    m = re.fullmatch(r'cond (\S+|\(.*\)) true false', e)
    return (m[1][1:-1] if m[1][0] == '(' else m[1]) if m and (' ' not in m[1] or closing(m[1], 0) == len(m[1])) else e

def has_value(x):
    """Whether the plain function `x` of a callee returns a value and not an
    outcome, according to its file.
    """
    files = {f: open(f'{base}/antt/src/{f}').read() for f in os.listdir(f'{base}/antt/src') if f.startswith('Eq')}
    # a library function may have two files, one of them for infinite lists:
    # take the one that this file imports
    taken = [m[1] + '.antt' for m in re.finditer(r'(?m)^from Deep\.(Eq\w+)((?:.|\n )*)$', text) if re.search(rf"(?<![\w'-]){re.escape(x)}(?![\w'-])", m[2].partition(' use')[2])]
    files = [files[f] for f in taken if f in files] or list(files.values())
    lines = [' '.join(m[0].split()) for t in files for m in re.finditer(rf'(?m)^ *{re.escape(x)}_F [^=\n]*=.*(?:\n .*)?', t)]
    return bool(lines) and all('= gives ' in l for l in lines)

def pulled(s):
    """For a clause whose tests all end in values: the plain function, and the
    proof that the clause is `gives` of it; otherwise None.
    """
    def atoms(x):
        out, i = [], 0
        while i < len(x):
            j = closing(x, i) if x[i] in '([' else (re.compile(r' |$').search(x, i)).start()
            out.append(x[i:j]); i = j + 1
        return out
    types = r'(?: \{(?:[^{}]|\{[^{}]*\})*\})+'
    # the types of a test and of a value, which AnTT infers
    s = re.sub(rf'(\bcond|\bgives){types}', r'\1', s.strip())
    while s[:1] == '(' and closing(s, 0) == len(s): s = s[1:-1].strip()
    # the types of what is taken apart here; inside, `on {A = ℕ}` precedes a
    # bare numeral, whose type AnTT does not infer
    s = re.sub(rf'^on{types}', 'on', s)
    if s.startswith('gives '): return s[6:].strip(), 'refl'
    # a callee that has an entry at the types at which it is used
    if (m := re.match(r"([\w']+)_at_F ", s)) and f'abbrev {m[1]}_at : Fun' in text and has_value(m[1]): return m[1] + s[m.end() - 1:], 'refl'
    # the value of a callee; AnTT checks it
    if m := re.match(r"([\w']+)_F(\d*) ", s): return (re.sub(r'_F(\d*) ', r'\1 ', s, count=1), 'refl') if has_value(m[1]) else None
    xs = atoms(s)
    motive = ''
    # an arm returns the scrutinee, as in `max`
    if xs[0] == 'elim' and len(xs) == 5 and xs[2] == 'as' and (m := re.fullmatch(r'\(λ (\S+)\. Outcome (.+)\)', xs[3])):
        motive = f'as (λ {m[1]}. {m[2]}) '; del xs[2:4]
    # an arm for each constructor, and each returns a value
    if xs[0] == 'elim' and len(xs) == 3 and xs[2][0] == '[':
        arms, depth, last, inner = [], 0, 0, xs[2][1:-1]
        for i, c in enumerate(inner):
            depth += (c in '([{') - (c in ')]}')
            if c == '|' and depth == 0 and inner[max(i - 1, 0):i + 2].strip() == '|': arms.append(inner[last:i]); last = i + 1
        arms = [a.split('↦', 1) for a in arms + [inner[last:]] if a.strip()]
        got = [(p.strip(), pulled(e)) for p, e in arms]
        return None if not got or any(not v for _, v in got) else (f'elim {xs[1]} {motive}[ ' + ' | '.join(f'{p} ↦ {v[0]}' for p, v in got) + ' ]', 'grind')
    # the result of a test or a sum is used further
    if xs[0] == 'on' and len(xs) > 2 and (m := re.fullmatch(r'λ (\S+)\. (.+)', ' '.join(xs[2:]) if len(xs) > 3 else xs[2][1:-1])) and (a := pulled(xs[1])) and (b := pulled(m[2])):
        a = test_itself(a[0]), a[1]
        e = re.sub(rf"(?<![\w'.]){re.escape(m[1])}(?![\w'])", lambda _: a[0] if ' ' not in a[0] or closing(a[0], 0) == len(a[0]) and a[0][0] == '(' else f'({a[0]})', b[0])
        return test_itself(parts_taken(e)), 'grind' if 'grind' in (a[1], b[1]) else 'grind_qf'
    # a word is below its bound
    if xs[0] == 'cond' and len(xs) == 4 and xs[3] == 'unfinished' and (m := re.fullmatch(r'\(gives (.+)\)', xs[2])) and re.fullmatch(r'\(ltb ' + re.escape(m[1]) + r' \d+\)', xs[1]):
        return (m[1][1:-1] if m[1][0] == '(' and closing(m[1], 0) == len(m[1]) else m[1]), 'grind'
    if len(xs) != 4 or xs[0] != 'cond' or not (a := pulled(xs[2])) or not (b := pulled(xs[3])): return None
    par = lambda e: e if closing(e, 0) == len(e) and e[0] in '([' or ' ' not in e else f'({e})'
    return f'cond {xs[1]} {par(a[0])} {par(b[0])}', f'either {{u = {a[0]}}} {{v = {b[0]}}} {xs[1]} (λ _. {a[1]}) (λ _. {b[1]})'

# the modules with parameters, and what a file without type variables passes for
# these
WITH = {'Deep.Bounded Deep.EqLink Deep.Sure Deep.Tables Deep.Top': 'program names As shape Rs laws', 'Deep.Family Deep.Related': 'program names As shape Rs',
        'Deep.Run': 'names As shape', 'Deep.Equation Deep.Loops': 'As', 'Deep.Rules': 'program'}
def missing(out):
    """Adds imports of the names that are not in scope: from the module that
    AnTT suggests, else from the module of the tree that has the name, if
    there is only one.
    """
    global text
    found = False
    for x in dict.fromkeys(re.findall(r'`([^`\s]+)` is not in scope', out)):
        has = [m[1] for m in re.finditer(rf'`{re.escape(x)}` is not in scope: add `from ([^\s`]+) use', out)][:1] \
            or ['Deep.' + f[:-5] for f in sorted(os.listdir(f'{base}/antt/src')) if f != f'{name}.antt'
                # elsewhere a name that is in one of these files belongs to the
                # program or to its hand files
                and (f not in ('Open.antt', 'Endless.antt', 'Grows.antt') or '\nfrom Deep.Open use ' in text)
                and re.search(rf'(?m)^\s*(?:(?:abbrev|unfoldable) )*pub (?:data )?{re.escape(x)}(?: \{{[^}}]*\}})? :', open(f'{base}/antt/src/{f}').read())]
        if len(has) != 1: continue
        of = has[0] + next((' ' + v for k, v in WITH.items() if has[0] in k.split() and x != 'Rel'), '')
        found = True; m = re.search(rf'(?m)^from {re.escape(of)} use\s+', text) or re.search(rf'(?m)^from {re.escape(has[0])} [^\n]*?use\s+', text)
        text = text[:m.end()] + x + ', ' + text[m.end():] if m else re.sub(r'(?m)^from ', f'from {of} use {x}\nfrom ', text, count=1)
    return found

# the first `≡` after `NAME-is :` precedes the clause; a lemma that is proved
# by cases was stated by hand and stays
if sys.argv[3:] == ['again']:
    # the names of BITS are removed too: they are added again if the new clause
    # needs them
    text = re.sub(rf"(?m)^( *\S+-is :(?:(?!≡)[\s\S])*?≡)(?:(?!\n *unfolding (?:{BITS} )?program |\n *\S+-is :)[\s\S])*?(\n *unfolding )(?:{BITS} )?(?=program [^\n]*\n(?:(?! *\S+-is )[^\n]+\n)* *\S+-is [^\n]* = refl\n(?! *\S+-is ))", r'\1 ?clause\2', text)
lemma = re.compile(r"≡ \?clause\n(\s*unfolding [^\n]*\n(?:(?! *\S+-is )[^\n]+\n)*)( *)(\S+-is [^\n]*) = refl\n")
wanted = [m.group(3).split()[0] for m in lemma.finditer(text)]
if wanted:
    count = iter(range(99)); unsaid = []; given = set()
    out = shown(lemma.sub(lambda m: f'≡ unfinished\n{m.group(1)}{m.group(2)}{m.group(3)} = ?shown{next(count)}\n', text))
    open(f'{base}/out/{name}.shown', 'w').write(out)
    for i, w in enumerate(wanted):
        goal = re.search(rf'goal \?shown{i} in `{re.escape(w)}`.*?\n  ⊢ (.*?)(?=\nsrc/|\Z)', out, re.S)
        if not goal:
            wrong = [l for l in out.split('\n') if re.search(r': [A-Z][A-Za-z]+:', l) and 'DependsOn' not in l][:4]
            # if there was another limit too, the step limit is not mentioned,
            # since writes.py and put.sh take it for a verdict
            lose(w, 'check')
            print(f'{w}: AnTT shows no clause'); print('\n'.join('  ' + l[:600] for l in wrong if not (lost and steps(l)))); continue
        g = goal.group(1); full = uncut.get(f'shown{i}', '') if '[cut: the first ' in g or 'normal form not shown' in g else ''
        full = full if full.rstrip().endswith('unfinished') and len(full) < 200000 else ''
        long = long_form(w) if 'normal form not shown' in g and not full else None
        # it unfolds the plain functions of the callees too, so it is for
        # reading and is not inserted
        if long:
            print(f'{w}: too long to show; out/{name}.long has it with every name unfolded, {"with" if "unfinished" in long[:-10] else "without"} `unfinished`: state {w} by hand, with the callees by their names, and prove it by `sym refl`'); continue
        if 'normal form not shown' in g and not full:
            print(f'{w}: the run is too long to show. The usual cause is a loop over an unknown list or number that has no entry in the table'); lose(w, 'check'); continue
        m = re.search(r'\((?:unfolded|computed):\s', g)
        if '[cut: the first ' in g and not full and (m := re.search(rf'(?m)^-- the fields of {re.escape(w[:-3])}: (.*)$', text)): full = 'gives ' + m[1]
        m = re.search(r'\((?:unfolded|computed):\s', g)
        if '[cut: the first ' in g and not full: print(f'{w}: too long to show: AnTT prints only the first 4096 bytes'); lose(w, 'report'); continue
        s = nice(by_import(full if full else re.sub(r'\s+', ' ', g[m.end():closing(g, m.start()) - 1] if m else g.split('\n    (')[0]))).strip()
        s = closed_tests(left_side(s))
        # AnTT does not accept a bare numeral there
        s = re.sub(r'(?<![\w-])on (\{B = (?:[^{}]|\{[^{}]*\})*\} )?\(gives \(?(\d+)\)?\)', lambda m: f'on {{A = ℕ}} {m[1] or ""}(gives {m[2]})', s)
        bits = re.search(r'\bbit_|2 \^|\bword\d\d\b', s + re.sub(r'(?m)^from .*$|^    [^=]*, .*$', '', text))
        if bits: s = computed_bits(s)
        given |= set(re.findall(r"(?<![\w'.-])\w+_dict(?![\w'.-])", s))
        for word, what in (('unfinished', 'only after a test of whether a call has a value, `some_value (..)` or `elim (..) [ gives x ↦ true | .. | unfinished ↦ false ]`, by which the run chooses between the entries of a callee at two types: go on, prove that the call `gives` a value, and rewrite with that; this may remove it' if waits(s) else 'a wrong type code, or a loop that is missing from the table; do not go on until it is gone, except at a strict field that a test fills, see METHOD.md'), ('throws', 'an exception: find the test before it')):
            if unfinished(s) if word == 'unfinished' else re.search(r'\bthrows\b(?! ↦)', s): word != 'unfinished' or unsaid.append((i, w)); print(f'{w}: `{word}` is in the clause: {what}')
        # as a whole word: a loop `merge` in `merge` has the lemma
        # merge_merge-is
        here = lemma.search(text, re.search(rf'(?m)^ *{re.escape(w)} :', text).start())
        text = text[:here.start()] + '≡ ' + s + text[here.start() + len('≡ ?clause'):]
        if bits: at = here.start() + 2 + len(s); text = text[:at] + text[at:].replace('unfolding program', f'unfolding {BITS} program', 1)
        # a method that may throw: the clause is its plain function
        if f'partial-arg-is {w[:-3]}_table' in text and not re.search(r'\bunfinished\b', s):
            text = re.sub(rf'(?m)^( *{re.escape(w[:-3])}(?: [^\n=]*)? = )\?plain$', lambda m: m[1] + s, text); continue
        if (e := pulled(s)) and re.search(rf'(?m)^ *{re.escape(w[:-3])} [^\n=]*= \?plain$', text):
            text = re.sub(rf'(?m)^( *{re.escape(w[:-3])} [^\n=]*= )\?plain$', lambda m: m[1] + e[0], text)
            if e[1] != 'refl': text = re.sub(rf'(?m)^( *{re.escape(w[:-3])}-same good [^\n]* in_ = [^\n]*)$', lambda m: m[1] + ' ∙ ' + e[1], text)
            # a test inside the value that is passed on
            if re.search(r'\bon \(', s): text = re.sub(rf'(?m)^( *unfolding {re.escape(w[:-3])})(?=\n *{re.escape(w[:-3])}-same good )', r'\1 on', text)
        # The function itself: if all tests of its clause end in values, the
        # clause is the plain function, as for a dictionary. This is not done
        # with PLAIN=no in the environment, which loop/second.py sets since it
        # already has a plain function, nor where the clause says nothing about
        # the rest of an infinite list: such a plain function has to be written
        # by hand, deliberately.
        vague = any(s[(closing(s, m.end()) if s[m.end()] in '([' else s.find(' ', m.end())):].lstrip(' (').startswith('unfinished') for m in re.finditer(r'(?<![\w-])open-kept (?=\S)', s))
        if vague and pulled(s): print(f'note: {w[:-3]}: the rest of a list is not known: it is `unfinished` in the clause: an entry or a code is missing, or `ok` has to exclude these arguments')
        if os.environ.get('PLAIN') != 'no' and not vague and (e := pulled(s)) and re.search(rf'(?m)^{re.escape(w[:-3])} [^\n=]*= \?|^{re.escape(w[:-3])} = \?', text) and re.search(rf'(?m)^{re.escape(w[:-3])}-solves G .* ∙ \?solves$', text):
            text = re.sub(rf'(?m)^({re.escape(w[:-3])}(?: [^\n=]*)? = )\?\S+$', lambda m: m[1] + e[0], text)
            # the proof needs nothing about a recursive call
            text = re.sub(rf'(?m)^({re.escape(w[:-3])}_size .* = )\?size$', r'\g<1>0', text)
            text = re.sub(rf'(?m)^({re.escape(w[:-3])}-solves G .* ∙ )\?solves$', lambda m: m[1] + e[1], text)
            # for the proof that a known word is below its bound
            if 'unfinished' in s: text = re.sub(rf'(?m)^(unfolding {re.escape(w[:-3])} on)(?=\n{re.escape(w[:-3])}-solves G )', r'\1 word_of wrap_int', text)
    if DICTIONARIES == ['all'] and given: once_more(' '.join(sorted(given)))
    open(path, 'w').write(text)
    subprocess.run(antt + ['fmt', f'src/{name}.antt'], cwd=f'{base}/antt', env=env, capture_output=True)
    if unsaid:
        try: reasons(unsaid)
        except (AssertionError, OSError) as e: print(f'{name}: the reason for `unfinished` was not found: {e!r}')
code, out = check()
for _ in range(5):
    text = open(path).read()
    if code == 0 or not missing(out): break
    open(path, 'w').write(text); code, out = check()
if code == 1 and not DICTIONARIES and any(re.search(rf'CannotInfer: in `{re.escape(w)}`', out) for w in wanted) and re.search(r'_dict\b', text): once_more('all')
bad = [l for l in out.split('\n') if re.search(r': [A-Z][A-Za-z]+:', l) and 'DependsOnUnadmitted' not in l]
# AnTT could not decide: the last lines name the limit
if code == 3: bad = bad[:9] + [l for l in out.split('\n') if l.strip() and l not in bad][-3:]
# killed, such as by Linux when memory runs out
if code not in (0, 1, 2, 3): lost.insert(0, f'{name}: no answer, AnTT ended with {code}')
if code == 3 and steps(out) and (met := beside(out)): lost.insert(0, f'{name}: no answer, AnTT reached another limit besides that of steps: ' + ' / '.join(' '.join(m.split())[:200] for m in met)[:500])
# then it is unknown what these clauses are, whatever AnTT says about the file
# with the holes
if lost: code = 3; bad = [l for l in bad if not steps(l)][:9] + lost[:3]
# writes.py and put.sh search for these words
elif code == 3 and steps(out) and not any(map(steps, bad[:12])): bad = bad[:11] + ['stopped at the step limit']
print('\n'.join(l[:900] for l in bad[:12]))
# `? in` is a hole without a name
said = ' '.join(out.split()); holes = sorted(set(re.findall(r'goal (\?\S* in `[^`]+`)', out)))
# AnTT shows no goal for these
if bare := re.search(r'is a bare `name = \?` \(lines? ([^)]*)\)|are bare `name = \?` \(lines? ([^)]*)\)', said): holes.append(f'? in line {bare[1] or bare[2]}')
if not holes and re.search(r'[1-9]\d* with holes', said): holes = ['? somewhere: AnTT counts a hole and shows none']
if under := sorted(set(re.findall(r'module `Deep\.(\w+)` \(imported\) has \d+ holes?', said))): print(f'note: {name} depends on holes in {", ".join(under)}')
print(f'{name}: exit {code}, holes: ' + ', '.join(holes))
sys.exit(code)
