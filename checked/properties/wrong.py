#!/usr/bin/env python3
"""Puts a wrong version of the program that MODULEProps.hs is about (of.sh) into
the folder OUT: line N of wrong/MODULE.txt, whose fields are separated by
tabs.

usage: checked/properties/wrong.py MODULE N OUT

Prints NAME, a tab and, if the line has one, its MARK.

The fields are NAME, PLACE, INSTEAD, MARK. PLACE is a text in the program,
and every occurrence of it is replaced. For a program that is not in this
repository, PLACE is `@LINES:WORD`, the first WORD in each of these lines,
which are separated by commas. WORD is one complete name, number, operator or
bracket, so that no text of such a program appears here.

A version that is not noticed has a MARK that says why: `passes: REASON`, or
`no answer: REASON`.
"""
import os, re, subprocess, sys

module, n, out = sys.argv[1:]; here = os.path.dirname(os.path.abspath(__file__)); program = subprocess.run([f'{here}/of.sh', module], capture_output=True, text=True, check=True).stdout.strip()
name, place, instead, *mark = open(f'{here}/wrong/{module}.txt').read().split('\n')[int(n) - 1].split('\t')
s = open(f'{here}/../programs/{program}.hs').read()
if m := re.fullmatch(r'@([\d,]+):(.+)', place):
    lines = s.split('\n'); whole = next((c for c in (r"[\w']", r'[-!#$%&*+./<=>?@\\^|~:]') if re.fullmatch(f'{c}+', m[2])), None); w = f'(?<!{whole}){re.escape(m[2])}(?!{whole})' if whole else re.escape(m[2])
    if not whole and m[2] not in list('()[]{}'): sys.exit(f'{module}:{name}: {m[2]} is not one name, number, operator or bracket')
    for i in map(int, m[1].split(',')):
        lines[i - 1], k = re.subn(w, lambda _: instead, lines[i - 1], count=1)
        if not k: sys.exit(f'{module}:{name}: line {i} has no {m[2]}')
    t = '\n'.join(lines)
else: t = s.replace(place, instead)
if s == t: sys.exit(f'{module}:{name}: the text is not there: {place}')
open(f'{out}/{program}.hs', 'w').write(t); print(name, *mark, sep='\t')
