#!/usr/bin/env python3
"""Writes DIR/antt/src/SaidX.antt for each NAME: the theorem that the tree is
meant to prove, stated again, with `NAME-right` of the file of NAME as its
proof. The statement is made from the type in the Core and from the plain
function, and nothing in it is taken from that file. So AnTT refuses SaidX if
the theorem is missing, has a premise, or is about another type or another
function.

For each NAME it prints where the theorem holds: `for all arguments`, which
AnTT checks too, or what `ok` requires, for a person to read. For a function
printed with `partial` or `rounds`, whose plain function gives an outcome, it
prints that the theorem says nothing where this is `throws`.

Beside each SaidX.antt it writes CaseX.antt, by cases.py: values at which all
premises of the theorem hold at once, for AnTT to check. A theorem without a
case says nothing. If cases.list has `NO CASE: REASON` instead of values, it
writes no case and prints the reason.

usage: checked/said.py DIR HANDS NAME...

HANDS has the hand files. The script reports a type that one of them changes,
and a plain function that none of them has. prove.sh runs it.
"""
import glob, os, re, subprocess, sys
import cases, codes
from codes import Types, imports, lower, word

base, hands, names = sys.argv[1], sys.argv[2], sys.argv[3:]; kit = os.path.dirname(os.path.abspath(__file__)); src = f'{base}/antt/src'
for f in glob.glob(f'{src}/Said*.antt') + glob.glob(f'{src}/Case[A-Z]*.antt'): os.remove(f)
lines = [l.split(None, 2) for l in open(f'{kit}/cases.list') if l.strip() and l[0] != '#']; given_ = {l[1]: l[2].strip() for l in lines if l[0] == os.path.basename(os.path.normpath(base))}
T = Types(base); core, calls = T.linked['core'], T.near
first = {f: open(f).readline() for f in glob.glob(f'{hands}/*.antt')}
def one(name): return (codes.named(core, calls, name.replace(':', '`')) + [None])[0]
hand = {one(l.split(':', 1)[1].split()[0]): (f, l.split()[4:]) for f, l in first.items() if l.startswith('-- by hand: ')}
bad = 0
for given in names:
    n = one(given); w = lower(word(n.split('`', 1)[1])); m = subprocess.run([sys.executable, f'{kit}/skeleton.py', base, 'module', n], capture_output=True, text=True).stdout.strip()
    if n not in hand or not os.path.exists(f'{src}/{m}.antt'): print(f'  {given}: NOT STATED: it has no hand file, or no {m}.antt'); bad = 1; continue
    text, f = open(f'{src}/{m}.antt').read(), T.signature(n)[0]; poly, own = bool(T.signature(n)[1]), bool(T.own)
    changed = re.search(rf'(?m)^{re.escape(w)}_type = (.*)', open(hand[n][0]).read())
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
    none = given_.get(given, '').startswith('NO CASE: ')
    if not none: cases.write(T, given_.get(given), src, n, w, m, said, f, F, P, at, ([] if always else [f'{w}_ok']) + ([w] if outcome else []))
    print(f'  {given}: ' + ('for all arguments' if always else 'where ' + ' '.join(' '.join(oks).split())) + (f', at which its plain function has a value: it gives an Outcome ({outcome})' if outcome else '') + ('; its type by hand: ' + changed[1] if changed else '')
          + ('' if re.search(rf'(?m)^ *{re.escape(w)}(_turn|_upto)?( [^:\n]*)? =', open(hand[n][0]).read()) else '; its plain function is made from the Core, so it says what the Core does and nobody wrote what it should do'))
    if none: print(f'  {given}: {given_[given]}')
codes.library_file(base); sys.exit(bad)
