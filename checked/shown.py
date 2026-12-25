r"""usage: shown.py DIR EqNAME X HSDIR OUT F

Used by compare.sh. It writes to OUT the lines of DIR/out/types for the data
types in the code of X_type, directly or not. It first prints a line that
says how the function F, `MODULE.NAME`, is called. Then it prints those of
these types that the program declares (HSDIR/*.hs) without a `Show`, each as
its Haskell name, a slash and the number of its type variables.

F is called directly, or with the selector of each newtype of the program
that is around a function, following its type in the Haskell: `(\x1 -> run
(Steps.first_) x1)`.
"""
import glob, re, sys
base, eq, x, hs, out, f = sys.argv[1:]
lines = {l.split()[2].rstrip(','): l for l in open(f'{base}/out/types') if l.startswith('own type ')}
text = open(f'{base}/antt/src/{eq}.antt').read(); code = re.search(rf'(?m)^abbrev pub {re.escape(x)}_type : Fun\n{re.escape(x)}_type =((?:.*\n)(?: .*\n)*)', text)[1]
order, todo = [], re.findall(r"[\w']+_ty\b", code)
while todo:
    t = todo.pop(0)
    if t in lines and t not in order: order.append(t); todo += re.findall(r"[\w']+_ty\b", lines[t].split('AnTT:', 1)[1])
open(out, 'w').write(''.join(l for t, l in lines.items() if t in order))
def split(t, sign):
    """the parts of a type between those of the given signs that are outside
    brackets
    """
    parts, depth = [''], 0
    for a in re.findall(r'->|=>|[\s\S]', t):
        depth += (a in '([') - (a in ')]') if len(a) == 1 else 0
        if a == sign and depth == 0: parts.append('')
        else: parts[-1] += a
    return parts
def called():
    source = {g: re.sub(r'\{-[\s\S]*?-\}|(?m:(?<!\S)--+(?=[\s\w|^]).*$)', '', open(g).read()) for g in glob.glob(f'{hs}/*.hs')}
    module, _, name = f.rpartition('.'); own = next((s for g, s in source.items() if g.endswith(f'/{module}.hs')), '')
    m = re.search(rf"(?m)^(?:[\w', ]*,\s*)?{re.escape(name)}(?:\s*,[\w', ]*)?\s*::((?:.*\n)(?:[ \t]+.*\n)*)", own + '\n')
    if not m: return f
    # for each newtype the function that removes it, and the type of its field;
    # for a synonym no function, and the type that it stands for
    under = {n: (sel or f'(\\({con} g) -> g)', t1 or t2) for s in source.values() for n, con, sel, t1, t2 in
             re.findall(r"(?m)^newtype\s+([A-Z][\w']*)[^=]*=\s*([A-Z][\w']*)\s*(?:\{\s*([\w']+)\s*::([^}]*)\}|((?:(?!\bderiving\b).)*(?:\n[ \t]+(?:(?!\bderiving\b).)*)*))", s)}
    under |= {n: (None, t) for s in source.values() for n, t in re.findall(r"(?m)^type\s+([A-Z][\w']*)[^=\n]*=((?:.*\n)(?:[ \t]+.*\n)*)", s + '\n')}
    visible = len([a for a in split(code.replace('⇒', '->'), '->')[:-1] if not re.search(r'_dict\d*_ty\s*$', a)])
    e, t, xs = f, m[1], []
    while True:
        t = split(re.sub(r'^\s*forall [^.]*\.', '', t), '=>')[-1]; ts = split(t, '->'); new = [f'x{len(xs) + i + 1}' for i in range(len(ts) - 1)]; xs += new; e = ' '.join([e, *new])
        head = re.match(r"[\s(]*([A-Z][\w']*)", ts[-1])
        if len(xs) >= visible or not head or head[1] not in under: break
        sel, t = under[head[1]]; e = f'{sel} ({e})' if sel else e
    return f if e.startswith(f) else f'(\\{" ".join(xs)} -> {e})'
paragraphs = [p for f in glob.glob(f'{hs}/*.hs') for p in re.split(r'\n\s*\n', open(f).read())]
print(called())
for t in order:
    m = re.match(r"own type \S+, ([\w']+)(.*?) in AnTT:", lines[t]); name = m and m[1].removesuffix('_')
    mine = [p for p in paragraphs if m and re.search(rf'(?m)^data {re.escape(name)}\b', p)]
    if mine and not any('Show' in p for p in mine): print(f'{name}/{len(re.findall("Vars", m[2]))}', end=' ')
