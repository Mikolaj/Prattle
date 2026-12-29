#!/usr/bin/env python3
"""Writes DIR/antt/src/SaidX.antt for each NAME: the theorem that a tree is
there for, stated again, with `NAME-right` of the file of NAME as its
proof. The statement is made from the plain function and from the type that
the Core has or that a hand file changed. From the file of NAME it takes
only whether there is a condition. So AnTT refuses SaidX if the theorem is
missing, has another premise, or is about another type or another function.

It prints for each theorem where it holds, for a person to read:

- `for all arguments`, which AnTT checks too, or the condition of `ok`;
- what an argument has to be beside that, since a value of AnTT stands for
it: finite, with a value in each part, and for a function such a value at
each argument;
- for a function printed with `partial` or `rounds`, whose plain function
returns an outcome: that the theorem says nothing where this is no value,
mostly `throws`;
- the conditions on GHC that the theorem depends on, see `marks` in codes.py.

Beside each SaidX.antt it writes CaseX.antt, by cases.py: values at which all
premises of the theorem hold at once, for AnTT to check. A theorem without a
case says nothing. If cases.list has `NO CASE: REASON` instead of values, it
writes no case and prints that line.

A plain function that nobody wrote, because writes.py did or because its
hand file has only a first line, is made from the Core: then a fault of the
program is on both sides of the theorem. So it prints `NAME: NO SPEC for ..`
for each NAME whose plain function is of this kind or uses one that is, also
one of GHC's library. It searches twice, by the names in the hand files and
by the definitions in the files of the tree, and prints what either search
finds. An instance that nobody has stated is reported on a separate line,
without these words.

This does not apply to a tree of properties, whose theorems, in Stated.antt,
compare no plain function with the Core. It is not checked for a handwritten
theorem, after a `#` in proofs.list.

usage: checked/said.py [--properties] DIR HANDS NAME...

`--properties`: DIR is a tree of properties. HANDS has the hand files, and
DIR/written/ has what writes.py wrote where there is none. If one of them
changes a type, the theorem is CONDITIONAL. prove.sh runs this program.
"""
import glob, os, re, subprocess, sys
import cases, codes
from codes import Types, imports, lower, word

props = sys.argv[1:2] == ['--properties']; base, hands, *names = sys.argv[1 + props:]; kit = os.path.dirname(os.path.abspath(__file__)); src = f'{base}/antt/src'
for f in glob.glob(f'{src}/Said*.antt') + glob.glob(f'{src}/Case[A-Z]*.antt'): os.remove(f)
lines = [l.split(None, 2) for l in open(f'{kit}/cases.list') if l.strip() and l[0] != '#']; given_ = {l[1]: l[2].strip() for l in lines if l[0] == os.path.basename(os.path.normpath(base))}
T = Types(base); core, calls = T.linked['core'], T.near
# each function with an Eq file, and whether writes.py wrote its plain function:
# this is read from the file, whatever is in HANDS
printed, module_of = {}, {}
for f in glob.glob(f'{src}/Eq*.antt'):
    l = open(f); a, b = l.readline(), l.readline()
    if m := re.match(r'-- (\S+): printed by ', a): printed[m[1]] = b.startswith('-- The plain function is by writes.py'); module_of[m[1]] = os.path.basename(f)[:-5]
first = {f: open(f).readline() for d in (f'{kit}/library', hands, f'{base}/written') for f in sorted(glob.glob(f'{d}/*.antt'))}
def one(name): return (codes.named(core, calls, name) + [None])[0]
def asked(name):
    """The name in the tree for a NAME of proofs.list, if the tree was made
    for it, read like `nameIn` of trusted/Link.hs does: a NAME of the main
    module, or MODULE:NAME; otherwise None.
    """
    of = [*m.groups()] if (m := re.fullmatch(r'([A-Z][^:]*):(.+)', name)) else [T.linked['main'], name]
    return next((n for n in T.linked['roots'] if T.linked['found'].get(n) == of), None)
hand = {n: (f, l.split()[4:]) for f, l in first.items() if l.startswith(('-- by hand: ', '-- by tool: ')) and (n := one(l.split(':', 1)[1].split()[0])) in printed and l.startswith('-- by tool: ') >= printed[n]}
short = lambda n: lower(word(n.split('`', 1)[1])); plain = {short(n): n for n in printed}
# also if somebody has put the file among the hand files
def by_tool(n): return printed.get(n) or n in hand and first[hand[n][0]].startswith('-- by tool: ')
def defined(f):
    """The names that a hand file defines, each with the words in its
    definition; without those whose definition is a hole there, which
    clause.py fills from the Core.
    """
    lines, out, left = open(f).read().split('\n'), {}, set()
    for i, l in enumerate(lines):
        w = l.split(); at = len(l) - len(l.lstrip())
        if len(w) < 2 or w[1] == ':' or w[0] in ('mod', 'from', 'unfolding', 'mutual', 'pub', 'abbrev', 'unfoldable', '--'): continue
        j = i + 1
        while j < len(lines) and (not lines[j].strip() or len(lines[j]) - len(lines[j].lstrip()) > at): j += 1
        depth, text = 0, '\n'.join(lines[i:j])
        for k, c in enumerate(text):
            depth += (c in '([{') - (c in ')]}')
            if c == '=' and not depth and text[k - 1] == ' ':
                out.setdefault(w[0], set()).update(re.findall(r"[\w']+", text[k:]))
                if re.search(r"(?<![\w'])\?|\{!", re.sub(r'--.*', '', text[k:])): left.add(w[0])
                break
    return {x: ws for x, ws in out.items() if x not in left}
def joined(*ds): return {x: set().union(*[d.get(x, set()) for d in ds]) for d in ds for x in d}
# the handwritten modules
ours = joined({}, *[defined(f) for f, l in first.items() if not l.startswith('-- by ')])
# whether the plain function x in the file of n is handwritten
def written(n, x): return not by_tool(n) and n in hand and any(re.fullmatch(re.escape(x) + '(_turn|_upto)?', y) for y in defined(hand[n][0]))
def without_spec(n):
    """Of n and the functions that its plain function uses, directly or not,
    those whose plain function is made from the Core.
    """
    out, todo, seen = [], [n], set()
    while todo:
        if (n := todo.pop()) in seen: continue
        seen.add(n)
        # one that writes.py wrote, though its hand file is gone; otherwise an
        # instance
        if n not in hand: out += [n] * printed.get(n, False); continue
        if not written(n, short(n)): out.append(n); continue
        there = joined(ours, defined(hand[n][0])); words, more = set(), {short(n) + x for x in ('', '_ok', '_turn', '_upto')}
        while more: words |= more; more = {y for x in more for y in there.get(x, ())} - words
        todo += [plain[y] for x in words for y in (x, re.sub(r'(_F|_upto|_turn|_rounds)?\d*$', '', x)) if y in plain]
    return out
bad = 0

def parts(c, seen=()):
    """What an AnTT value for an argument of this code always has and a Haskell
    value may lack, as words: `finite`, `function`, `method`; `open`, for a
    list that may be infinite; and `giving` and `made`, for a function or a
    method whose value has parts.
    """
    if c[0] == 'later': return set()  # it may have no value
    if c[0] == 'pure':
        while c[0] == 'pure': c = c[2]
        return {'giving'} if parts(c, seen) else {'function'}
    if c[0] != 'own': return ({'finite'} if c[0] in ('list', 'maybe', 'both') else set()) | {y for x in c[1:] if isinstance(x, tuple) for y in parts(x, seen)}
    if c[1] == codes.OPEN: return {'open'} | parts(c[2][0], seen)
    if c in seen: return set()
    its = {y for _, fs in T.constructors(c) for x in fs for y in parts(x, (*seen, c))}
    return its | ({'finite'} if any(fs for _, fs in T.constructors(c)) else set()) if not T.is_class(c[1]) else {'made' if its & {'finite', 'giving'} else 'method'} if its else its
def whole(cs):
    """What the arguments of these codes have to be, in words."""
    kinds, out = [parts(c) for c in cs], []
    each_ = 'each method of '; whole_ = ' a finite value, with a value in each part, at each argument'
    for k, lead, one_, more in (('finite', '', ' is finite, with a value in each part', ' are finite, with a value in each part'), ('open', '', ' has a value in each element that its `OpenList` has', ' have a value in each element that their `OpenList` has'), ('function', '', ' has a value at each argument', ' have a value at each argument'),
                                ('giving', '', f' has{whole_}', f' have{whole_}'), ('method', each_, ' has a value at each argument', ' has a value at each argument'), ('made', each_, f' has{whole_}', f' has{whole_}')):
        at = [str(i + 1) for i, x in enumerate(kinds) if k in x]
        if at: out.append(lead + ('its argument' if len(cs) == 1 else f'argument{"s" * (len(at) > 1)} {" and ".join([", ".join(at[:-1])] * (len(at) > 1) + at[-1:])}') + (more if len(at) > 1 else one_))
    return ', if ' + ', and '.join(out) if out else ''
def waits(c, seen=()):
    """Whether a value of this code contains a function, which returns a
    separate Outcome: where that is `throws`, the theorem says nothing.
    """
    if c[0] == 'later': return True
    if c[:2] == ('own', codes.OPEN): return waits(c[2][0], seen)
    if c[0] == 'own': return c not in seen and any(waits(x, (*seen, c)) for _, fs in T.constructors(c) for x in fs)
    return any(waits(x, seen) for x in c[1:] if isinstance(x, tuple))
def by_core(m, w, at):
    """Of the plain function W of the module M and the functions that it uses
    in the files of the tree, those whose plain function nobody wrote, one
    inside another function as `NAME in FUNCTION`; and the instances that
    nobody stated.
    """
    out, instances = [], []
    for key, ws in cases.opened(src, m, [w], at, True).items():
        n = next((n for n, x in module_of.items() if x == key.split()[0][5:]), None)
        if n is None: continue
        eq = open(f'{src}/{module_of[n]}.antt').read(); top = re.search(rf'(?m)^pub (\S+)-right :\s+Computes {re.escape(n)} ', eq)
        for x in dict.fromkeys(x.split(' as ')[0] for x in ws):
            # a function that is passed on, in the file of an n whose plain
            # function is handwritten
            passed = written(n, short(n)) and re.fullmatch(r'\S+_arg\d+', x) and re.search(rf'(?m)^ *(?:\w+ )*pub {re.escape(x)} ', eq)
            if (passed or re.search(rf'(?m)^ *(?:\w+ )*pub {re.escape(x)}_F ', eq)) and not written(n, x): (instances if n not in hand and not printed[n] else out).append(n if n not in hand or by_tool(n) or top and x == top[1] else f'{x} in {n}')
    return out, instances
for given in names:
    if not (n := asked(given)): print(f'  {given}: NOT STATED: the tree was not made for it'); bad = 1; continue
    w = lower(word(n.split('`', 1)[1])); m = subprocess.run([sys.executable, f'{kit}/skeleton.py', base, 'module', n], capture_output=True, text=True).stdout.strip()
    if n not in hand or not os.path.exists(f'{src}/{m}.antt'): print(f'  {given}: NOT STATED: {n} has no hand file, or no {m}.antt'); bad = 1; continue
    text, f = open(f'{src}/{m}.antt').read(), T.signature(n)[0]; poly, own = bool(T.signature(n)[1]), bool(T.own)
    changed = re.search(rf'(?m)^{re.escape(w)}_type = (.*)', open(hand[n][0]).read()); its = T.show_fun(f)
    if changed: f = T.read_fun(changed[1], f)
    A, Sh = ('(OwnAs Vars)', '(own_shape Vars)') if poly and own else ('As', '(λ _. none)') if poly else ('As', 'shape')
    P = f'program names {A} {Sh} ' + ('(OwnRs Vars program names VarRs) (own_laws Vars program names VarRs)' if poly and own else 'Rs (λ _ _ is. absurd cc)' if poly else 'Rs laws')
    outcome = next((x for x in ('partial', 'rounds') if x in hand[n][1]), None); xs = ' '.join(f'x{i + 1}' for i in range(len(f[0]))); value = f'{w} {xs}'.strip() if outcome else f'gives ({w} {xs})'.replace(' )', ')')
    oks = re.findall(rf'(?m)^{re.escape(w)}(?:_early)?_ok [^\n]*(?:\n +[^\n]*)*', text); oks = [o for o in oks if ' : ' not in o.split('=')[0] and 'first_args' not in o]
    always = bool(oks) and all(re.fullmatch(r'\S+ .*= true', o) for o in oks) and not re.search(rf'(?m)^{re.escape(w)}(_early)?_ok (?!.*first_args|:).*\n.*_ok ', text)
    F = f'(if_ {T.show_fun(f, False)} {"(λ _. true)" if always else w + "_ok"} ' + (f'(λ {xs}. {value}))' if xs else f'({value}))')
    body = ['', f'pub {w}-said : Computes {n} {T.show_fun(f, False)} {F}', f'{w}-said = {w}-right']
    said = m.replace('Eq', 'Said', 1)
    head = f'-- {n}: written by said.py: what the tree proves of it, stated anew\nmod {said} ' + ('(Vars : ℕ → Type 0) (VarRs : (i : ℕ) → Rel program (Vars i)) where' if poly and own else '(As : ℕ → Type 0) (Rs : (i : ℕ) → Rel program (As i)) where' if poly else 'where')
    at = '' if not poly else ' Vars VarRs' if own else ' As Rs'
    uses = [(f'Deep.{m}{at}', [w, f'{w}_ok', f'{w}-right']), (f'Deep.Equation {A}', ['if_']), ('Deep.Mono', [] if poly else ['As', 'Rs', 'laws', 'names', 'shape']), ('Deep.Named', ['names'] if poly else []),
            ('Deep.Outcome', ['gives']), ('Deep.Own', [f'{T.label(x)}_ty' for x in T.own] + (['OwnAs', 'OwnRs', 'own_laws', 'own_shape'] if poly else [])), ('Deep.Program', ['program', n]), ('Deep.Rules', ['Rel']),
            (f'Deep.Top {P}', ['Computes']), ('Deep.Types', 'any bool both box byte char int later list maybe nat pure to unit whole word16 word32 word64 ◌⇒◌'.split()),
            ('Prim.Native.Nat', ['ℕ'] if poly else []), ('std.Bool', ['true']), ('std.Option', ['none'] if poly else [])]
    # the names in the parameters of a module have to be imported before it
    open(f'{src}/{said}.antt', 'w').write(imports(head.split('\n'), sorted(uses, key=lambda u: ' ' in u[0]), body))
    none = given_.get(given, '').startswith('NO CASE: '); core_, instances = by_core(m, w, at)
    if not none: cases.write(T, given_.get(given), src, n, w, m, said, f, F, P, at, ([] if always else [f'{w}_ok']) + ([w] if outcome else []))
    print(f'  {given}: ' + ('for all arguments' if always else 'where ' + ' '.join(' '.join(oks).split())) + whole(f[0]) + (f', at which its plain function has a value: it gives an Outcome ({outcome})' if outcome else '') + ('; where a function inside its result gives `throws`, nothing is said' if waits(f[1]) else '') + ('; its type by hand: ' + changed[1] if changed else '') + ''.join(f', {x}' for x in codes.marks(T.linked, [n])))
    # for a property stated.py prints this
    if T.show_fun(f) != its and not props: print(f'  {given}: CONDITIONAL: for arguments of the codes {T.show_fun(f)}, by hand, and not {its}, those of its type')
    nobody = [] if props else sorted({*without_spec(n), *core_}); show = lambda x: x.replace('z`', '')
    if nobody:
        tool = [show(x) for x in nobody if by_tool(x)]
        print(f'  {given}: NO SPEC for {", ".join(map(show, nobody))}: the plain function is made from the Core' + (f', by the tool for {", ".join(tool)}' if tool else '') + ', so it says what the Core does, and no spec says what it should do')
    if instances and not props: print(f'  {given}: it relies on what the Core does, and no spec says what it should do, in {", ".join(dict.fromkeys(map(show, instances)))}')
    if none: print(f'  {given}: {given_[given]}')
codes.library_file(base); sys.exit(bad)
