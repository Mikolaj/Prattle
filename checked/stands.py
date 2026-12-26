#!/usr/bin/env python3
"""Compares what the theorems of a tree say beyond their words with
checked/definitions.record: for which arguments each one holds, and what the
names in it stand for. So there is a line for a condition that excludes more,
another plain function, another instance, or a missing theorem. prove.sh runs
this script, with the output of said.py as its input.

usage: stands.py TREE SECOND [accept] < SAID
       stands.py also TREE

SECOND is what antt-core prints with --hashes and --show. prove.sh keeps it
as out/second.txt, and SAID as out/stated.txt, so that `accept` does not have
to run the kernels again. `also` prints the theorems of TREE that the record
has beyond those that said.py states; prove.sh has antt-core check them too.

A line of the record has TREE, and then `holds`, a name, and the line of
said.py about it; or `theorem` or `definition`, a name, and a hash. The
definitions are those that the statements mention, directly or not, and that
belong to the tree itself or to Rattle's zlib specification; the names of
the latter begin with `Rattle.`. prove.sh itself compares what belongs to
the kit, or is written by the linker or shapes.py. AnTT's libraries, `std`,
`native` and `Prim`, and Rattle's integers have one hash each, for everything
that the statements mention.

`for all arguments` is compared with the output of antt-core also without the
record: the statement then does not mention a condition. For a theorem beyond
those of said.py, write a line with any hash, and then run `accept`.

A line says that a person has read the text since it changed, not that it is
right.
"""
import hashlib, os, re, sys
from codes import lower, word
kit = os.path.dirname(os.path.abspath(__file__)); RECORD = f'{kit}/definitions.record'
lines = [l.rstrip('\n').split(' ', 3) for l in open(RECORD) if l[0] != '#']
if sys.argv[1] == 'also': print(*[n for t, k, n, _ in lines if t == sys.argv[2] and k == 'theorem' and not re.match(r'Said\w+\.\S+-said$|Stated\.\S+-stated$', n)], sep='\n'); sys.exit()
tree, second = sys.argv[1:3]; text = open(second).read(); now, parts, mentions = {}, {}, {}; bad = 0
# modules that do not belong to a tree
theirs = {f[:-5] for d in ('../trusted', 'tree') for f in os.listdir(f'{kit}/{d}') if f.endswith('.antt')} | {'Program', 'Mono', 'Own'}
if not text.rstrip().endswith('passed'): sys.exit(f'  {tree}: {second} does not end with `passed`')
if odd := set(re.findall(r'(?m)^-- content hash of "([^".]*)', text)) - {'Deep', 'Rattle', 'RattleIntegers', 'std', 'native', 'Prim'}: sys.exit(f'  {tree}: names of {", ".join(sorted(odd))}: say in stands.py whether they are recorded')
for part, theorem, h in re.findall(r'(?ms)(.*?)^-- content hash of the statement of "Deep\.([^"]*)": (\w+)', text):
    now['theorem', theorem] = h[:16]; mentions[theorem.split('.')[-1]] = part
    for n, h in re.findall(r'(?m)^-- content hash of "(?:Deep\.|(?=Rattle\.))([^"]*)": ([\w ]+)$', part):
        # what AnTT generated for a definition counts as a part of it; `@{f}`
        # only says that there is a name f
        module, _, rest = n.partition('.'); name = rest.split('.@')[0]
        if module not in theirs and not re.match('Said|Case[A-Z]', module) and '.@{' not in n: parts.setdefault(f'{module}.{name}', set()).add((rest, h))
    for lib, n, h in re.findall(r'(?m)^-- content hash of "(std|native|Prim|RattleIntegers)\.([^"]*)": ([\w ]+)$', part): parts.setdefault(lib, set()).add((n, h))
for l in sys.stdin:
    if not (m := re.match(r'  (\S+): ((?:for all arguments|where ).*)', l)): continue
    n, says = m.groups(); now['holds', n] = says
    w = lower(word(re.split('[:`]', n)[-1])); part = mentions.get(f'{w}-said'); of = part is not None and re.search(rf'\.{re.escape(w)}(_early)?_ok"', part)
    if part is None: print(f'  {tree}: {n}: antt-core was not asked for the theorem {w}-said'); bad = 1
    elif (says[:7] == 'for all') == bool(of): print(f'  {tree}: {n}: said.py says `{says[:80]}`, and its statement mentions {"the" if of else "no"} condition {w}_ok'); bad = 1
if not any(k == 'theorem' for k, _ in now): sys.exit(f'  {tree}: {second} has no statement')
now |= {('definition', n): hashlib.sha256(repr(sorted(p)).encode()).hexdigest()[:16] for n, p in parts.items()}
was = {(k, n): h for t, k, n, h in lines if t == tree}; full = lambda k, n, of: f'{k} {n}' + (f': {of[k, n]}' if k == 'holds' else '')
diff = [f'CHANGED: {full(k, n, now)}' + (f'; before: {was[k, n]}' if k == 'holds' else '') for k, n in now if (k, n) in was and was[k, n] != now[k, n]] + [f'NEW: {full(k, n, now)}' for k, n in now if (k, n) not in was]
diff += [f'GONE: {full(k, n, was)}' for k, n in was if (k, n) not in now]; count = f'{sum(k == "theorem" for k, _ in now)} theorems and {len(parts)} definitions that they mention'
for d in diff: print(f'  {tree}: {d}')
if sys.argv[3:] == ['accept'] and not bad:
    order = {'holds': 0, 'theorem': 1, 'definition': 2}; rest = sorted([l for l in lines if l[0] != tree] + [[tree, k, n, h] for (k, n), h in now.items()], key=lambda l: (l[0], order[l[1]], l[2]))
    head = [l for l in open(RECORD) if l[0] == '#']; open(RECORD, 'w').write(''.join(head) + ''.join(' '.join(l) + '\n' for l in rest)); print(f'  {tree}: {count}, written into definitions.record'); sys.exit()
print(f'  {tree}: {count}, ' + ('as definitions.record has them' if not diff else f'{len(diff)} lines NOT as in definitions.record: read them, and then `prove.sh accept {tree}`')); sys.exit(bool(diff or bad))
