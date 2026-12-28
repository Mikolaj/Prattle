#!/usr/bin/env python3
"""Tests the handwritten statements for examples of Liquid Haskell,
by-hand/statements/, and wrong versions of the programs, which the statements
have to refute. Called by make.sh; use `python3 -I`.

usage: MADE=.. GHC_TREE=.. QUICKCHECK_DB=.. python3 -I statements.py [NAME..]

A NAME is a file in that folder without `Props.hs`; without a NAME all are
tested.

For each property there is a line on standard output, with tabs:
`liquid-statement`, NAME.PROPERTY, passed or failed, and why. A property of
a right program counts as passed if it passes on GHC. A property of a wrong
program counts as passed if it is refuted, except for those that the line `--
true in this module:` names. A property with a premise that the original does
not have says so in the line `-- more than the original`.

Then there is a line for each version in by-hand/statements/wrong.tsv,
which has a name, a word for the version, a text of the program and its
replacement. The line is `liquid-planted`, NAME.VERSION, and passed if a
property that holds for the right program is refuted.

A statement is removed from this folder when convert.py makes the same one
automatically.
"""
import os, re, sys
here = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, here)
import convert as C
from gather import gather, planted
folder = f'{here}/by-hand/statements'

def answers(name, version, text, change=None):
    """{property: its answers} for a program as it is or with a change, or why
    there are none
    """
    right, repo, path, _ = re.match(r'-- of: (\S+) (\S+) (\S+) (\S+)\n', text).groups(); d = f'{C.OUT}/statements/{name}.{version}'
    os.makedirs(os.path.dirname(d), exist_ok=True); C.shutil.rmtree(d, ignore_errors=True); os.makedirs(d); main, mods = gather(repo, path, d)
    if not main: return mods
    why = change and planted(d, *change) or C.compiled(d, main, mods)
    if why: return why
    ps = re.findall(r"(?m)^(p_[\w']*) ::", text); out, _ = C.tested(d, main, ps, [], {}, f'{name}Props', folder, () if right == 'right' else ps); C.shutil.rmtree(d); return {p: out.get(p, [('', 'FAILED', 'the test ran out of time or memory')]) for p in ps}

def main():
    show = lambda *a: print(*a, sep='\t', flush=True); wrong = [l.rstrip('\n').split('\t') for l in open(f'{folder}/wrong.tsv')]
    every = sorted(f[:-8] for f in os.listdir(folder) if f.endswith('Props.hs') and open(f'{folder}/{f}').read().startswith('-- of: '))
    for n in sys.argv[1:] or every:
        if not C.mine('statement.' + n): continue
        text = open(f'{folder}/{n}Props.hs').read(); right = text.startswith('-- of: right'); true = re.findall(r'(?m)^-- true in this module: (.*)', text); true = true[0].split() if true else []
        more = {p: m[2] for m in re.finditer(r'(?m)^-- more than the original, ([^:\n]*): (.*)', text) for p in m[1].split()}; got = answers(n, 'as_it_is', text)
        for p in re.findall(r"(?m)^(p_[\w']*) ::", text):
            ok, why = C.verdict(right or p in true, got[p]) if isinstance(got, dict) else ('failed', 'GHC refuses: ' + got); show('liquid-statement', f'{n}.{p}', ok, (f'one premise more, {more[p]}; ' if p in more else '') + why[:200] + (C.small_only(got[p]) if ok == 'passed' and (right or p in true) else ''))
        for _, v, old, new in [w for w in wrong if w[0] == n]:
            bad = answers(n, v, text, (old.replace('\\n', '\n'), new.replace('\\n', '\n')))
            if not isinstance(bad, dict) or not isinstance(got, dict): show('liquid-planted', f'{n}.{v}', 'failed', 'not run: ' + (bad if isinstance(bad, str) else got)[:200]); continue
            holds = [p for p in got if C.verdict(right or p in true, got[p])[0] == 'passed']; hit = [(p, C.verdict(right or p in true, bad[p])[1]) for p in holds if any(C.refuted(a) for a in bad[p])]
            show('liquid-planted', f'{n}.{v}', *(('passed', f'{hit[0][0]}: {hit[0][1]}'[:200]) if hit else ('failed', 'not refuted by ' + ' '.join(holds))))
if __name__ == '__main__': main()
