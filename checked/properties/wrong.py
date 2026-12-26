#!/usr/bin/env python3
"""Puts a wrong version of the program that MODULEProps.hs is about (of.sh) into
the folder OUT: line N of wrong/MODULE.txt, whose fields are separated by
tabs.

usage: checked/properties/wrong.py MODULE N OUT

Prints NAME, a tab and, if the line has one, its MARK.

The fields are NAME, PLACE, INSTEAD, MARK. PLACE is a text in the program,
and every occurrence of it is replaced. For a program that is not in this
repository, PLACE is `@LINES:WORD`, the first WORD in each of these lines,
which are separated by commas. WORD is one complete name, number, operator
or bracket, so that no text of such a program appears here. `Map.insert` and
`0.5` are one word each, and the `insert` and the `5` in them are not words;
`f.g` is three words.

A version that is not noticed has a MARK that says why: `passes: REASON`, or
`no answer: REASON`.
"""
import os, re, subprocess, sys

module, n, out = sys.argv[1:]; here = os.path.dirname(os.path.abspath(__file__)); program = subprocess.run([f'{here}/of.sh', module], capture_output=True, text=True, check=True).stdout.strip()
name, place, instead, *mark = open(f'{here}/wrong/{module}.txt').read().split('\n')[int(n) - 1].split('\t')
s = open(f'{here}/../programs/{program}.hs').read()
if m := re.fullmatch(r'@([\d,]+):(.+)', place):
    # a line, split into tokens like in Haskell
    lines = s.split('\n'); words = re.compile(r"\d[\d_]*(?:\.\d[\d_]*)?(?:[eE][-+]?\d+)?(?![\w'])|(?:[A-Z][\w']*\.)*(?:[\w']+|[-!#$%&*+./<=>?@\\^|~:]+)|[][(){}]")
    if not words.fullmatch(m[2]): sys.exit(f'{module}:{name}: {m[2]} is not one name, number, operator or bracket')
    for i in map(int, m[1].split(',')):
        l = lines[i - 1]; at = next((x for x in words.finditer(l) if x[0] == m[2]), None)
        if not at: sys.exit(f'{module}:{name}: line {i} has no {m[2]}')
        lines[i - 1] = l[:at.start()] + instead + l[at.end():]
    t = '\n'.join(lines)
else: t = s.replace(place, instead)
if s == t: sys.exit(f'{module}:{name}: the text is not there: {place}')
open(f'{out}/{program}.hs', 'w').write(t); print(name, *mark, sep='\t')
