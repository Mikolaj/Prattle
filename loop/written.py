#!/usr/bin/env python3
"""Counts what the script writes without help: runs checked/writes.py on the
rows of written.list, and prints a table of what AnTT reports.

usage: written.py make SET [TREE..]
       written.py [SET..]

`make` makes these trees with start.sh and put.sh in LOOP/written/SET/TREE,
on CPUS. Each row names a program, its functions, and hand files that the
script has to write again: they are taken out of a copy of the kit. The
second form prints the table from what was made, without a run of AnTT. The
exit status is 1 if fewer files are accepted, not counting those with
`rounds`, than the limit in written.list, or if the hand file of a caller
does not fit.

With `--list FILE` the rows are those of FILE, whose modules are named from
its folder. A row of the table has the function; `accepted`, `refused by
AnTT` or `not written`; and, for a hand file that was taken out, how the
written plain function compares with it: `equal`, `names` (equal up to the
names of bound variables) or `other` (alike.py). One that is `other` has the
same values, where it has one: AnTT has accepted both for the same Core.

An accepted file says what the Core does, and nobody wrote what it should do:
this does not count functions that have a spec.
"""
import json, os, re, shutil, subprocess, sys, time
from place import CHECKED, KIT, LOOP, MADE, here
# place.py sets it for the other scripts here; put.sh has to use each clause
# that is a value, as in normal use
os.environ.pop('PLAIN')
sys.path.insert(0, CHECKED)
import alike

LIST = f'{here}/written.list'
def rows(which):
    """TREE, MODULE, the NAMES, and the hand files after the bar"""
    for l in open(LIST):
        if l.strip() and l[0] != '#' and (x := l.split('|')) and (a := x[0].split())[0] == which: yield a[1], a[2], a[3:], x[1].split() if len(x) > 1 else []
def limit(which): return next((int(m[1]) for l in open(LIST) if (m := re.match(rf'# {which}: refuted under (\d+)\b', l))), 0)

def make(which, trees):
    top = f'{LOOP}/written/{which}'; kit = f'{top}/kit{os.getpid()}'; os.makedirs(kit)
    for x in ('checked', 'trusted', 'loop'): shutil.copytree(f'{KIT}/{x}', f'{kit}/{x}', ignore=shutil.ignore_patterns('__pycache__', 'made'))
    for *_, hands in rows(which):
        for h in hands: os.remove(f'{kit}/checked/{h}.antt')
    for tree, module, names, _ in rows(which):
        if trees and tree not in trees: continue
        d = f'{top}/{tree.replace("/", "_")}'; shutil.rmtree(d, ignore_errors=True); os.makedirs(f'{d}/hands'); began = time.time(); say = lambda s: print(f'{tree}: {s} [{time.time() - began:.0f} s]', flush=True)
        run = lambda *a: subprocess.run(a, stdout=open(f'{d}/{os.path.basename(a[0])}.out', 'w'), stderr=subprocess.STDOUT).returncode
        if '/' in tree and module == '-': code = from_survey(kit, d, tree, names)
        else: code = run(f'{kit}/checked/start.sh', d, f'{f"{CHECKED}/programs" if LIST.startswith(here) else os.path.dirname(LIST)}/{module}.hs', *names)
        if code: say('start.sh stops: ' + open(f'{d}/start.sh.out').read().strip()[-300:]); continue
        program = open(f'{d}/antt/src/Program.antt').read(); proofs = f'{kit}/checked/proofs/{tree}'
        # the hand files of functions that this row does not reach would have no
        # place
        for f in sorted(os.listdir(proofs)) if os.path.isdir(proofs) else []:
            m = re.match(r'-- by hand: (\S+)', open(f'{proofs}/{f}').readline())
            if not m or any(f'program {n} =' in program for n in (m[1], f'z`{m[1]}', m[1].split('.')[0])): shutil.copy(f'{proofs}/{f}', f'{d}/hands/')
        while (code := run(f'{kit}/checked/put.sh', d, f'{d}/hands')) and (m := re.search(r'(?m)^STOP: (\S+): AnTT refuses \S+?:\n(.*)', open(f'{d}/put.sh.out').read())):
            say(f'{os.path.basename(m[1])} by hand, a caller, does not fit: BROKEN, and the tool writes it too: {m[2][:300]}'); os.makedirs(f'{d}/aside', exist_ok=True); shutil.move(m[1], f'{d}/aside/')
        shutil.rmtree(f'{d}/cache-shown', ignore_errors=True); say('made' if code == 0 else 'put.sh stops: ' + ' '.join(l for l in open(f'{d}/put.sh.out') if not l.startswith('note'))[-400:])
    shutil.rmtree(kit)

def from_survey(kit, d, program, names):
    """like start.sh, but from the Core of a program of nofib that survey.py has
    printed; for `MODULE:NAME:LOOP` it takes the function that the loop is in
    """
    src = f'{MADE}/survey/{program.replace("/", "_")}'; main = open(f'{src}/main').read(); names = dict.fromkeys(':'.join(n.split(':')[:2]) for n in names)
    shutil.copytree(f'{src}/build', f'{d}/build', ignore=lambda a, b: ['linked.json']); os.makedirs(f'{d}/out'); out = open(f'{d}/start.sh.out', 'w')
    run = lambda *a: subprocess.run(a, stdout=out, stderr=subprocess.STDOUT).returncode
    return run(f'{kit}/checked/project.sh', d) or run('sh', '-c', f'cp {kit}/trusted/*.antt {kit}/checked/tree/*.antt {d}/antt/src/') \
        or run(f'{kit}/trusted/link.sh', '--quiet', '--kit', d, main, *[n.split(':')[1] if n.startswith(main + ':') else n for n in names]) or run(sys.executable, f'{kit}/checked/shapes.py', d)

def results(which):
    """for each function: its name, the tree, the hand file that was removed or
    None, what the tool said, the comparison
    """
    out = []
    for tree, module, names, hands in rows(which):
        d = f'{LOOP}/written/{which}/{tree.replace("/", "_")}'; said = {}
        for f in sorted(os.listdir(f'{d}/written')) if os.path.isdir(f'{d}/written') else []:
            if f.endswith('.json'): r = json.load(open(f'{d}/written/{f}')); said[r['name']] = r, f'{d}/written/{f[:-5]}.antt'
        taken = {h: open(f'{CHECKED}/{h}.antt').readline().split()[3] for h in hands}; full = lambda n: next((k for k in said if k == n or k.split('`', 1)[1] == n or '`$f' in n and '`$c' + n.split('.')[-1] in k), None)
        for h, n in taken.items():
            k = full(n); r, file = said.pop(k) if k else ({'said': ['not made']}, None); ok = r['said'][0].startswith('accepted')
            how = alike.compare(f'{CHECKED}/{h}.antt', file, f'{d}/antt/src/Own.antt') if ok and file and '=' in open(file).read() else ('the clause', []) if ok else ('', []); out.append((n, tree, h, r, *how))
        # what was requested, with a loop given by its name; the verdict is that
        # of the file of its function
        if module == '-':
            for n in names: m, f, *loop = n.split(':'); k = next((k for k in said if k in (f'{m}`{f}', f'z`{f}')), None); out.append((n, tree, None, said[k][0] if k else {'said': ['not made']}, '', []))
        elif not hands: out += [(n, tree, None, r, '', []) for n, (r, _) in said.items()] + [(n, tree, None, {'said': ['not made']}, '', []) for n in names if not any(k.split('`')[1] == n for k in said)]
    return out

def table(which):
    rs = results(which); verdict = lambda r: r['said'][0].split(':')[0].split(',')[0].split(' (')[0]; kinds = {}
    for n, tree, h, r, how, more in rs:
        kinds.setdefault(verdict(r), []).append(how); print(f'  {tree}  {n}: {r["said"][0][:230]}' + (f'; {how}' if how else '') + ''.join(f'\n      {l[:200]}' for l in more))
    # `rounds`: the theorem says nothing where there are too few of them, so it
    # does not count towards the limit
    ways = [w for _, _, _, r, *_ in rs if verdict(r) == 'accepted' for w in re.findall(r'\b(?:partial|rounds)\b', r['said'][0])[-1:]]
    # the handwritten file of a caller that did not fit
    broken = [f'{t} {f[:-5]}' for t in dict.fromkeys(t for t, *_ in rows(which)) if os.path.isdir(a := f'{LOOP}/written/{which}/{t.replace("/", "_")}/aside') for f in sorted(os.listdir(a))]
    count = {k: len(v) for k, v in kinds.items()}; n = count.get('accepted', 0) - ways.count('rounds'); least = limit(which)
    print(f'{which}: {len(rs)} functions in {len({(t, n if h or ':' not in n else n.split(':')[1]) for n, t, h, *_ in rs})} files: ' + ', '.join(f'{v} {k}' for k, v in sorted(count.items())) + ''.join(f'; of the accepted {kinds["accepted"].count(k)} {k}' for k in ('equal', 'names', 'other', 'the clause') if n and k in kinds['accepted'])
          + ''.join(f'; {ways.count(w)} with `{w}`' for w in ('partial', 'rounds') if w in ways)
          + (f'; refuted under {least}: {"not refuted" if n >= least else "not decided" if n + count.get("not made", 0) >= least else "REFUTED"}' if least else '')
          + (f'; BROKEN by it, hand files of callers that no longer fit: {", ".join(broken)}' if broken else '')); return n >= least and not broken

if __name__ == '__main__':
    if '--list' in sys.argv: i = sys.argv.index('--list'); LIST = os.path.abspath(sys.argv[i + 1]); del sys.argv[i:i + 2]
    if sys.argv[1:2] == ['make'] and len(sys.argv) > 2: make(sys.argv[2], sys.argv[3:]); sys.exit()
    if sys.argv[1:2] in (['make'], ['-h'], ['--help']): sys.exit(__doc__)
    sets = sys.argv[1:] or list(dict.fromkeys(l.split()[0] for l in open(LIST) if l.strip() and l[0] != '#')); sys.exit(not all([table(s) for s in sets]))
