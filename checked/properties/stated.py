#!/usr/bin/env python3
"""Checks whether Proved.antt of a tree of properties says what it should: for
each NAME a theorem NAME-cannot-fail. Its premises are, for each argument
in turn, that a thunk of the machine is related to it, then `NAME_ok .. ≡
true`, then at most `OrdLaws` of the first argument. Its conclusion is that
the machine on the Core of NAME, given these thunks, reaches a verdict other
than `no_`.

The file is read here without the program that prints it, properties/Says.hs.
prove.sh runs this script after said.py, which reports where `ok` holds and
writes the case, values at which all premises of NAME-right hold at once.

For a theorem that also has the premise `OrdLaws`, this adds to that file
that the order there obeys the laws, and a use of NAME-cannot-fail at these
values, for AnTT to check. cases.list has to have such an order, since the
simplest one obeys no laws.

usage: checked/properties/stated.py DIR NAME..

Prints what the theorems say, and every difference; exits with 1 if there is
one.
"""
import glob, os, re, sys

base, names = sys.argv[1], sys.argv[2:]; file = f'{base}/antt/src/Proved.antt'; text = open(file).read() if os.path.exists(file) else ''; bad = 0

def top(s, sep):
    """the parts of a text between the occurrences of SEP that are not inside
    brackets
    """
    parts, depth, at, i = [], 0, 0, 0
    while i < len(s):
        depth += (s[i] in '([') - (s[i] in ')]')
        if not depth and s.startswith(sep, i): parts.append(s[at:i].strip()); at = i = i + len(sep); continue
        i += 1
    return parts + [s[at:].strip()]

LAWS = 'comparable = λ x y. refl; transitive = λ x y z e. refl; reflexive = λ x. refl; antisymmetric = λ x y e. refl; turned = λ x y. refl; max_is = λ x y. refl; ' \
    'same_transitive = λ x y z e. refl; respected = λ x y z e. refl'  # for an order made of constant functions, as cases.py makes it, each law holds by computing
def lawful(n, count):
    """Adds the proof of the premise OrdLaws to the case of a theorem, or
    returns what is missing.
    """
    # said.py has already printed this
    if re.search(rf'(?m)^{re.escape(os.path.basename(os.path.normpath(base)))} {re.escape(n)} NO CASE: ', open(f'{os.path.dirname(os.path.abspath(__file__))}/../cases.list').read()): return None
    files = [f for f in glob.glob(f'{base}/antt/src/Case*.antt') if re.search(rf'(?m)^pub {re.escape(n)}-met : ', open(f).read())]
    if len(files) != 1: return 'NO CASE: said.py has written none, so there is no case to which the one for its order could be added'
    text = open(files[0]).read(); met = f'{n}-met.0'; of = re.search(rf'(?m)^pub {re.escape(n)}-met : Met (.*)$', text)[1]; code = next(of[:i + 1] for i in range(len(of)) if of[:i + 1].count('(') == of[:i + 1].count(')'))
    opened = [x for x in re.search(r'(?m)^from Deep\.Met .* use (.*)$', text)[1].split(', ') if x not in ('Met', 'at_case', 'given')]
    uses = ['from Deep.Laws use OrdLaws', 'from Deep.Own use Verdict, no_', f'from Deep.Proved Numbers NumbersR use {n}-cannot-fail', 'from std.Path use ◌≡◌']
    body = ['', '-- written by stated.py: the order of this case obeys the laws, and what the theorem that the verdict is not No says there',
            f'pub {n}-lawful : OrdLaws {met}.0.0', f'unfolding {" ".join([f"{n}-met", *opened])}', f'{n}-lawful = record {{ {LAWS} }}', '',
            f'pub {n}-cannot-fail-case : (v : Verdict) × (rel verdict_ty).is v (given {code} (of (delayed ∅ (program z`{n}))) {met}) × ¬ (v ≡ no_)',
            f'{n}-cannot-fail-case = {n}-cannot-fail ' + ' '.join(f'{met}{".1" * i}.0.{k}' for i in range(count) for k in range(3)) + f' refl {n}-lawful', '']
    at = text.index('\n\npub '); open(files[0], 'w').write(text[:at].rstrip() + '\n' + '\n'.join(uses) + text[at:].rstrip() + '\n' + '\n'.join(body))
    print(f'  {n}: its verdict is not No for an order that obeys the laws, such as the one in {os.path.basename(files[0])}')

def wrong(n):
    m = re.search(rf"(?m)^pub {re.escape(n)}-cannot-fail : ((?:.*)(?:\n +.*)*)", text)
    if not m: return 'NO THEOREM in Proved'
    *premises, end = top(' '.join(m[1].split()).replace('( ', '('), ' → '); xs = []; machine = f'(of (delayed ∅ (program z`{n})))'
    while premises and (b := re.fullmatch(r'\((\w+) : .*\) \((\w+)_thunk : Thunk Name\)', premises[0])):
        x = b[1]
        if b[2] != x or x in xs or len(premises) < 2 or not re.fullmatch(rf'\(rel (\w+|\(.*\))\)\.is {x} \(of {x}_thunk\)', premises[1]): return f'another premise about {x}: {premises[1:2]}'
        xs.append(x); premises = premises[2:]; machine = f'{machine if len(xs) == 1 else f"({machine})"}'; machine = f'with {machine} {x}_thunk'
    if not xs: return 'no argument, not even the effort'
    args = '(' + ''.join(f'{x}, (' for x in xs[:-1]) + f'{xs[-1]}, tt)' + ')' * (len(xs) - 1)
    if premises[:1] != [f'{n}_ok {args} ≡ true'] or premises[1:] not in ([], [f'OrdLaws {xs[0]}']): return f'other premises: {premises}'
    if end != f'(v : Verdict) × (rel verdict_ty).is v ({machine}) × ¬ (v ≡ no_)': return f'another conclusion: {end}'
    if premises[1:]: return lawful(n, len(xs))

for n in names:
    if w := wrong(n): print(f'  {n}: {w}'); bad = 1
sys.exit(bad)
