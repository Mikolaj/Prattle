#!/usr/bin/env python3
"""Compares what the theorems of a tree say beyond their words with
checked/definitions.record: for which arguments each holds, and what the
names in it stand for. So a condition that excludes more, another plain
function, another instance, or a theorem that is gone each show as a line.
prove.sh runs it, with the output of said.py on stdin.

usage: stands.py TREE SECOND [own] [accept] < SAID

SECOND is the output of antt-core with --hashes and --show. prove.sh keeps it
as out/second.txt, and SAID as out/stated.txt, so that `accept` does not need
to run the kernels again.

usage: stands.py also TREE

Prints the theorems of TREE that the record has beyond those that said.py
states: prove.sh passes them to antt-core too.

usage: stands.py kit [accept]

Checks whether the texts of the kit that every statement depends on are those
that somebody has read: prove.sh runs this first.

A line of the record has TREE and one of these:

- `holds`, a name, and the line of said.py about it;
- `apart`, a name, and a reason why prove.sh counts the tree separately,
CONDITIONAL or NO SPEC; or `Program` and the conditions on GHC for what is
linked. So it is noticed if a script no longer prints a reason;
- `theorem` or `definition`, a name, a hash. The definitions are those that
the statements mention, directly or not, and that belong to the tree or to
Rattle's zlib specification, whose names begin with `Rattle.`.

For the kit there is a line for each text, `kit text FILE HASH`: all
of trusted/, and each file of tree/ with a definition that a statement
mentions. The hash is of the complete file, so a new comment counts as a
change; `accept` for a tree writes such a line only if there is none.

prove.sh compares the output of the linker separately. A definition that
said.py adds beside its theorems, in the modules `Said..` and `Case..`, is
refused.

`Own`, which shapes.py writes for a program with its own data types, and in
that case also `Mono` (the word `own`), have one hash each. Nothing else
checks what they say about a type of the program, which constructor has
which number and what its fields are, since prove.sh can only run shapes.py
again. AnTT's libraries, `std`, `native` and `Prim`, and Rattle's integers
have one hash each, of all that the statements mention.

`for all arguments` is also compared with antt-core, without the record: the
statement must not mention a condition then. For a theorem beyond those of
said.py write a line with any hash, and then run `accept`.

A line says that somebody has read the text since it changed, not that it is
right.
"""
import hashlib, os, re, sys
# prove.sh starts Python so that it does not search the folder of this file,
# which has names.py
sys.path.append(os.path.dirname(os.path.abspath(__file__)))
from names import lower, word
kit = os.path.dirname(os.path.abspath(__file__)); RECORD = f'{kit}/definitions.record'
lines = [l.rstrip('\n').split(' ', 3) for l in open(RECORD) if l[0] != '#']
if sys.argv[1] == 'also': print(*[n for t, k, n, _ in lines if t == sys.argv[2] and k == 'theorem' and not re.match(r'Said\w+\.\S+-said$|Stated\.\S+-stated$', n)], sep='\n'); sys.exit()
held = {n: h for t, k, n, h in lines if (t, k) == ('kit', 'text')}
def text_of(name): return hashlib.sha256(open(f'{kit}/../{name}', 'rb').read()).hexdigest()[:16] if os.path.isfile(f'{kit}/../{name}') else None
# without the files that an editor leaves there for a while
trusted = [f'trusted/{f}' for f in sorted(os.listdir(f'{kit}/../trusted')) if not re.match(r'[.#]|.*~$', f)]
def write(tree, new):
    order = {'holds': 0, 'apart': 1, 'theorem': 2, 'definition': 3, 'text': 4}; rest = sorted([l for l in lines if l[0] != tree] + new, key=lambda l: (l[0], order[l[1]], l[2]))
    head = [l for l in open(RECORD) if l[0] == '#']; open(RECORD, 'w').write(''.join(head) + ''.join(' '.join(l) + '\n' for l in rest))
if sys.argv[1] == 'kit':
    now = {n: text_of(n) for n in {*held, *trusted}}; other = [n for n in sorted(now) if now[n] != held.get(n)]
    for n in other: print(f'  {"NEW" if n not in held else "CHANGED" if now[n] else "GONE"}: text {n}')
    if sys.argv[-1] == 'accept': write('kit', [['kit', 'text', n, h] for n, h in now.items() if h]); print(f'  {len(other)} texts of the kit written into definitions.record'); sys.exit()
    print(f'  {len(now)} texts of the kit, ' + ('as definitions.record has them' if not other else f'NOT as definitions.record has them: {" ".join(other)}')); sys.exit(bool(other))
tree, second = sys.argv[1:3]; own = 'own' in sys.argv[3:]; text = open(second).read(); now, parts, mentions = {}, {}, {}; bad = 0
theirs = {f[:-5] for d in ('../trusted', 'tree') for f in os.listdir(f'{kit}/{d}') if f.endswith('.antt')} | {'Program', 'Mono', 'Own'}
rests = set(trusted)
if not text.rstrip().endswith('passed'): sys.exit(f'  {tree}: {second} does not end with `passed`')
if odd := set(re.findall(r'(?m)^-- content hash of "([^".]*)', text)) - {'Deep', 'Rattle', 'RattleIntegers', 'std', 'native', 'Prim'}: sys.exit(f'  {tree}: names of {", ".join(sorted(odd))}: say in stands.py whether they are recorded')
for part, theorem, h in re.findall(r'(?ms)(.*?)^-- content hash of the statement of "Deep\.([^"]*)": (\w+)', text):
    now['theorem', theorem] = h[:16]; mentions[theorem.split('.')[-1]] = part
    for n, h in re.findall(r'(?m)^-- content hash of "(?:Deep\.|(?=Rattle\.))([^"]*)": ([\w ]+)$', part):
        # what AnTT generated for a definition counts as a part of it; `@{f}`
        # only says that there is a name f
        module, _, rest = n.partition('.'); name = rest.split('.@')[0]
        if re.match('Said|Case[A-Z]', module) and '.@generated' not in rest: print(f'  {tree}: the statement of {theorem} mentions {n}, which said.py wrote beside its theorems'); bad = 1
        if module in theirs and '.@{' not in n and not (module == 'Mono' and own): rests |= {f for f in (f'trusted/{module}.antt', f'checked/tree/{module}.antt') if text_of(f)}
        if module not in theirs and not re.match('Said|Case[A-Z]', module) and '.@{' not in n: parts.setdefault(f'{module}.{name}', set()).add((rest, h))
    for lib, n, h in re.findall(r'(?m)^-- content hash of "(std|native|Prim|RattleIntegers|Deep\.Own|Deep\.Mono)\.([^"]*)": ([\w ]+)$', part):
        if lib == 'Deep.Mono' and not own or lib[:5] == 'Deep.' and '@{' in n: continue
        lib = lib.removeprefix('Deep.'); parts.setdefault(lib, set()).add((n, h))
for l in sys.stdin:
    if m := re.match(r'  (\S+): (CONDITIONAL: .*|NO SPEC for .*(?=: the plain function is made))', l): now['apart', m[1]] = '; '.join(filter(None, [now.get(('apart', m[1])), m[2].rstrip()]))
    if not (m := re.match(r'  (\S+): ((?:for all arguments|where ).*)', l)): continue
    n, says = m.groups(); now['holds', n] = says
    w = lower(word(re.split('[:`]', n)[-1])); part = mentions.get(f'{w}-said'); of = part is not None and re.search(rf'\.{re.escape(w)}(_early)?_ok"', part)
    if part is None: print(f'  {tree}: {n}: antt-core was not asked for the theorem {w}-said'); bad = 1
    elif (says[:7] == 'for all') == bool(of): print(f'  {tree}: {n}: said.py says `{says[:80]}`, and its statement mentions {"the" if of else "no"} condition {w}_ok'); bad = 1
if not any(k == 'theorem' for k, _ in now): sys.exit(f'  {tree}: {second} has no statement')
now |= {('definition', n): hashlib.sha256(repr(sorted(p)).encode()).hexdigest()[:16] for n, p in parts.items()}
was = {(k, n): h for t, k, n, h in lines if t == tree}; full = lambda k, n, of: f'{k} {n}' + (f': {of[k, n]}' if k in ('holds', 'apart') else '')
diff = [f'CHANGED: {full(k, n, now)}' + (f'; before: {was[k, n]}' if k in ('holds', 'apart') else '') for k, n in now if (k, n) in was and was[k, n] != now[k, n]] + [f'NEW: {full(k, n, now)}' for k, n in now if (k, n) not in was]
diff += [f'GONE: {full(k, n, was)}' for k, n in was if (k, n) not in now]; count = f'{sum(k == "theorem" for k, _ in now)} theorems and {len(parts)} definitions that they mention'
if changed := sorted(n for n in rests if n in held and held[n] != text_of(n)): sys.exit(f'  {tree}: a text of the kit was changed while prove.sh was running: {" ".join(changed)}')
unread = sorted(rests - {*held}); diff += [f'NEW: text {n}, of the kit' for n in unread]
for d in diff: print(f'  {tree}: {d}')
if sys.argv[-1] == 'accept' and not bad:
    lines += [['kit', 'text', n, text_of(n)] for n in unread]; write(tree, [[tree, k, n, h] for (k, n), h in now.items()]); print(f'  {tree}: {count}, written into definitions.record'); sys.exit()
print(f'  {tree}: {count}, ' + ('as definitions.record has them' if not diff else f'{len(diff)} lines NOT as in definitions.record: read them, and then `prove.sh accept {tree}`')); sys.exit(bool(diff or bad))
