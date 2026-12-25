"""usage: shown.py DIR EqNAME X HSDIR OUT

For compare.sh: writes to OUT the lines of DIR/out/types for the data types
that the code of X_type reaches. It prints those of them that the program
declares (HSDIR/*.hs) without a `Show`, each as its Haskell name, a slash and
the number of its type variables.
"""
import glob, re, sys
base, eq, x, hs, out = sys.argv[1:]
lines = {l.split()[2].rstrip(','): l for l in open(f'{base}/out/types') if l.startswith('own type ')}
text = open(f'{base}/antt/src/{eq}.antt').read(); code = re.search(rf'(?m)^abbrev pub {re.escape(x)}_type : Fun\n{re.escape(x)}_type =((?:.*\n)(?: .*\n)*)', text)[1]
order, todo = [], re.findall(r"[\w']+_ty\b", code)
while todo:
    t = todo.pop(0)
    if t in lines and t not in order: order.append(t); todo += re.findall(r"[\w']+_ty\b", lines[t].split('AnTT:', 1)[1])
open(out, 'w').write(''.join(l for t, l in lines.items() if t in order))
paragraphs = [p for f in glob.glob(f'{hs}/*.hs') for p in re.split(r'\n\s*\n', open(f).read())]
for t in order:
    m = re.match(r"own type \S+, ([\w']+)(.*?) in AnTT:", lines[t]); name = m and m[1].removesuffix('_')
    mine = [p for p in paragraphs if m and re.search(rf'(?m)^data {re.escape(name)}\b', p)]
    if mine and not any('Show' in p for p in mine): print(f'{name}/{len(re.findall("Vars", m[2]))}', end=' ')
