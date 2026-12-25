#!/usr/bin/env python3
"""Writes DIR/antt/src/Same.antt, which has one theorem on the trusted machine
and both Cores for each pair of functions. All of it is printed, nothing is
written by hand.

usage: same.py DIR MODULE.x=MODULE.x2 ...

A pair names the plain functions of the two passes.

The theorem is about all arguments for which `ok` of the first function
holds, each with a thunk on which the machine reaches it. For these there is
one value that the machine reaches both on the Core of the prototype and on
the Core of what was printed from its plain function.
"""
import os, re, subprocess, sys
from place import CHECKED
base, pairs = sys.argv[1].rstrip('/'), [p.split('=') for p in sys.argv[2:]]
if not pairs: sys.exit(__doc__)
uses, o = {}, []
def of(m):
    """reads a finished file: its imports, and the parts of its theorem about
    the machine
    """
    module, x = m.split('.'); s = open(f'{base}/antt/src/{module}.antt').read()
    for i in re.finditer(r'(?m)^from (Deep\.\w+|[\w.]+)( [\w ]+?)? use\s+((?:[^\n]*)(?:\n    [^\n]*)*)', s): uses.setdefault(i[1] + (i[2] or ''), set()).update(re.split(r',\s*', i[3].strip().rstrip(',')))
    t = ' '.join(re.search(rf'(?ms)^pub {re.escape(x)}-machine : (.*?)^{re.escape(x)}-machine ', s)[1].split())
    binders, ok, rest = re.fullmatch(rf'(.*?)→ {re.escape(x)}_ok (\(.*?\)) ≡ true → (.*)', t).groups()
    uses.setdefault(f'Deep.{module}', set()).update({x, x + '_ok', x + '-machine'})
    xs = re.findall(r'\((\w+) : ', binders)[::2]; code, value, machine = re.fullmatch(r'\(rel (.*)\)\.is \((.*?)\) (\(with .*\))', rest).groups()
    core = re.search(r'Computes (\S+) ', s)[1]; uses.setdefault('Deep.Program', set()).add(core)
    return x, binders, ok, code, value, machine, xs, core
for a, b in pairs:
    x, binders, ok, code, value, machine, xs, core = of(a); y, _, _, code2, value2, machine2, _, core2 = of(b)
    assert code == code2, (code, code2)
    ty = 'El As ' + (code if ' ' not in code or code[0] == '(' else f'({code})')
    given = ' '.join(f'{v} {v}_thunk {v}_is' for v in xs)
    o += [f'-- the Core of {core} and the Core of {core2}', f'pub {x}-same : {binders} → {x}_ok {ok} ≡ true → (v : {ty}) × (rel {code}).is v {machine} × (rel {code}).is v {machine2}',
          f'unfolding {y}', f'{x}-same {given} good = ({value}, {x}-machine {given} good, {y}-machine {given} good)', '']
uses.setdefault('Deep.Types', set()).add('El'); uses.pop('Deep.Mono', None)
body = '\n'.join(o); lines = ['from Deep.Mono use As, Rs, laws, names, shape']
for m, ns in uses.items():
    ns = sorted(n for n in ns if n and re.search(rf'(?<![^\s()◌]){re.escape(n.strip("◌"))}(?![^\s().◌])', body))
    if ns: lines.append(f'from {m} use {", ".join(ns)}')
open(f'{base}/antt/src/Same.antt', 'w').write('-- Printed by same.py.\nmod Same where\n' + '\n'.join(lines) + '\n\n' + body)
lib = open(f'{base}/antt/src/Lib.antt').read()
if 'pub mod Same\n' not in lib: open(f'{base}/antt/src/Lib.antt', 'a').write('pub mod Same\n')
sys.exit(subprocess.call([f'{CHECKED}/check.sh', base, 'Same']))
