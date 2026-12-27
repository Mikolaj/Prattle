#!/usr/bin/env python3
"""Counts what the tool writes automatically: runs checked/writes.py over the
rows of written.list, and prints a table of what AnTT says.

usage: written.py [--list FILE] make SET [TREE..]

Makes these trees with start.sh and put.sh in LOOP/written/SET/TREE, on
CPUS. Each row names a program, its functions, and the hand files that the
tool has to write again: they are removed from a copy of the kit.

With UNTIL=SECONDS in the environment each put.sh ends after this time. The
same call, given again, then continues there and keeps the trees that are
made, unless the kit, the list or one of its programs has changed since: then
all are made again. The exit status is 75 if it has to continue, and 1 if a
tree stops.

usage: written.py [--list FILE] [SET..]

Prints the table from what was made, without running AnTT. The exit status
is 1 if fewer files are accepted than the limit in written.list, where those
that need `rounds`, or the rounds of a callee, are not counted; if the hand
file of a caller does not fit; or if a tree is not made.

With `--list FILE` the rows are those of FILE, and their modules are looked
for in the folder of FILE.

A row of the table has the function and `accepted`, `refused by AnTT` or `not
written`. For a hand file that was removed it also says how the written plain
function compares with it: `equal`, `names` (equal up to the names of what is
bound) or `other` (alike.py). One that is `other` has the same values, where
it has one, since AnTT has accepted both for the same Core.

An accepted file says what the Core does, and not what it should do, which
has not been written. So none of these functions counts as one with a spec.
"""
import glob, hashlib, json, os, re, shutil, subprocess, sys, time
from place import CHECKED, KIT, LOOP, MADE, here
# place.py sets PLAIN for the other scripts here. put.sh has to accept each
# clause that is a value, as it does elsewhere, and to have the tool write files
os.environ.pop('PLAIN'); os.environ.pop('WRITES', None)
sys.path.insert(0, CHECKED)
import alike

LIST = f'{here}/written.list'
def rows(which):
    """TREE, MODULE, the NAMES, and the hand files after the bar"""
    for l in open(LIST):
        if l.strip() and l[0] != '#' and (x := l.split('|')) and (a := x[0].split())[0] == which: yield a[1], a[2], a[3:], x[1].split() if len(x) > 1 else []
def limit(which): return next((int(m[1]) for l in open(LIST) if (m := re.match(rf'# {which}: refuted under (\d+)\b', l))), None)
def known(sets, trees=()):
    """stops if the list has no row for a set, or if the sets have no row for a
    tree: a misspelled name would otherwise pass with nothing in it
    """
    if none := [s for s in sets if not any(rows(s))] or [t for t in trees if t not in {r[0] for s in sets for r in rows(s)}]: sys.exit(f'STOP: {LIST} has no row of {", ".join(none)}')

def source(module): return f'{f"{CHECKED}/programs" if LIST.startswith(here) else os.path.dirname(LIST)}/{module}.hs'
# what survey.py made of a program of nofib
def built(program): return f'{MADE}/survey/{program}'
def sum_of(which):
    """one hash over what these trees are made from: the files from which each
    tree of the kit is made, by madeof.sh, this script, the programs, the
    handwritten texts, the list, and the programs of its rows
    """
    files = [os.path.join(KIT, f) for f in subprocess.run([f'{CHECKED}/madeof.sh'], capture_output=True, text=True, check=True).stdout.split()] + [os.path.realpath(__file__)]
    files += [f'{d}/{f}' for x in ('checked/programs', 'checked/proofs') for d, _, fs in os.walk(f'{KIT}/{x}') for f in fs]
    for tree, module, *_ in rows(which): files += glob.glob(f'{built(tree)}/build/*.core') if '/' in tree and module == '-' else [source(module)]
    return hashlib.sha256(b''.join(f.encode() + b' ' + open(f, 'rb').read() for f in sorted(files) + [LIST] if os.path.isfile(f))).hexdigest()
# put.sh has finished
def is_made(d): return os.path.exists(f'{d}/from.hands') and not os.path.exists(f'{d}/going')
def make(which, trees):
    "0, or 75 if a tree is out of time, or 1 if one stops"
    top = f'{LOOP}/written/{which}'; out = [h for *_, hands in rows(which) for h in hands]; os.makedirs(top, exist_ok=True); later = stopped = False; now = sum_of(which); on = bool(os.environ.get('UNTIL'))
    # what an earlier call left there was made from this kit
    same = lambda d: on and os.path.exists(f'{d}/made.from') and open(f'{d}/made.from').read() == now
    # DIR/order has the path of this copy, so the copy stays for a call that
    # continues
    kit = f'{top}/kit-{"-".join(trees).replace("/", "_") or "all"}' if out else KIT
    if out and not same(kit):
        shutil.rmtree(kit, ignore_errors=True)
        for x in ('checked', 'trusted', 'loop'): shutil.copytree(f'{KIT}/{x}', f'{kit}/{x}', ignore=shutil.ignore_patterns('__pycache__', 'made'))
        for h in out: os.remove(f'{kit}/checked/{h}.antt')
        open(f'{kit}/made.from', 'w').write(now)
    for tree, module, names, _ in rows(which):
        if trees and tree not in trees: continue
        d = f'{top}/{tree.replace("/", "_")}'; began = time.time(); say = lambda s: print(f'{tree}: {s} [{time.time() - began:.0f} s]', flush=True)
        run = lambda *a: subprocess.run(a, stdout=open(f'{d}/{os.path.basename(a[0])}.out', 'w'), stderr=subprocess.STDOUT).returncode
        if same(d) and is_made(d): say('made before'); continue
        # otherwise an earlier call ran out of time there
        if not (same(d) and os.path.exists(f'{d}/going')):
            shutil.rmtree(d, ignore_errors=True); os.makedirs(f'{d}/hands')
            if '/' in tree and module == '-': code = from_survey(kit, d, tree, names)
            else: code = run(f'{kit}/checked/start.sh', d, source(module), *names)
            if code: stopped = True; say('start.sh stops: ' + open(f'{d}/start.sh.out').read().strip()[-300:]); continue
            program = open(f'{d}/antt/src/Program.antt').read(); proofs = f'{kit}/checked/proofs/{tree}'
            # the hand files of functions that this row does not reach would
            # have no place
            for f in sorted(os.listdir(proofs)) if os.path.isdir(proofs) else []:
                m = re.match(r'-- by hand: (\S+)', open(f'{proofs}/{f}').readline())
                if not m or any(f'program {n} =' in program for n in (m[1], f'z`{m[1]}', m[1].split('.')[0])): shutil.copy(f'{proofs}/{f}', f'{d}/hands/')
            open(f'{d}/made.from', 'w').write(now)
        while (code := run(f'{kit}/checked/put.sh', d, f'{d}/hands')) and (m := re.search(r'(?m)^STOP: (\S+): AnTT refuses \S+?:\n(.*)', open(f'{d}/put.sh.out').read())) and m[1].startswith(f'{d}/hands/'):
            say(f'{os.path.basename(m[1])} by hand, a caller, does not fit: BROKEN, and the tool writes it too: {m[2][:300]}'); os.makedirs(f'{d}/aside', exist_ok=True); shutil.move(m[1], f'{d}/aside/')
        later |= code == 75; stopped |= code not in (0, 75)
        if code != 75: shutil.rmtree(f'{d}/cache-shown', ignore_errors=True)
        say('made' if code == 0 else 'not finished, the same call continues it' if code == 75 else 'put.sh stops: ' + ' '.join(l for l in open(f'{d}/put.sh.out') if not l.startswith('note'))[-400:])
    if out and not later: shutil.rmtree(kit)
    return 1 if stopped else 75 if later else 0

def from_survey(kit, d, program, names):
    """like start.sh, but from the Core of a program of nofib that survey.py has
    printed; for `MODULE:NAME:LOOP` it takes the function that the loop is in
    """
    src = built(program); main = open(f'{src}/main').read(); names = dict.fromkeys(':'.join(n.split(':')[:2]) for n in names)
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
        d = f'{LOOP}/written/{which}/{tree.replace("/", "_")}'; said = {}; missing = ['not asked for, since its type has no form or nothing reaches it' if is_made(d) else 'not made']
        for f in sorted(os.listdir(f'{d}/written')) if os.path.isdir(f'{d}/written') else []:
            if f.endswith('.json'): r = json.load(open(f'{d}/written/{f}')); said[r['name']] = r, f'{d}/written/{f[:-5]}.antt'
        taken = {h: open(f'{CHECKED}/{h}.antt').readline().split()[3] for h in hands}; full = lambda n: next((k for k in said if k == n or k.split('`', 1)[1] == n or '`$f' in n and '`$c' + n.split('.')[-1] in k), None)
        for h, n in taken.items():
            k = full(n); r, file = said.pop(k) if k else ({'said': missing}, None); ok = r['said'][0].startswith('accepted')
            how = alike.compare(f'{CHECKED}/{h}.antt', file, f'{d}/antt/src/Own.antt') if ok and file and '=' in open(file).read() else ('the clause', []) if ok else ('', []); out.append((n, tree, h, r, *how))
        # what was requested, with a loop given by its name; the verdict is that
        # of the file of its function
        if module == '-':
            for n in names: m, f, *loop = n.split(':'); k = next((k for k in said if k in (f'{m}`{f}', f'z`{f}')), None); out.append((n, tree, None, said[k][0] if k else {'said': missing}, '', []))
        elif not hands: out += [(n, tree, None, r, '', []) for n, (r, _) in said.items()] + [(n, tree, None, {'said': missing}, '', []) for n in names if not any(k.split('`')[1] == n for k in said)]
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
    left = [t for t in dict.fromkeys(t for t, *_ in rows(which)) if not is_made(f'{LOOP}/written/{which}/{t.replace("/", "_")}')]
    count = {k: len(v) for k, v in kinds.items()}; n = count.get('accepted', 0) - ways.count('rounds'); least = limit(which)
    print(f'{which}: {len(rs)} functions in {len({(t, n if h or ':' not in n else n.split(':')[1]) for n, t, h, *_ in rs})} files: ' + ', '.join(f'{v} {k}' for k, v in sorted(count.items())) + ''.join(f'; of the accepted {kinds["accepted"].count(k)} {k}' for k in ('equal', 'names', 'other', 'the clause') if n and k in kinds['accepted'])
          + ''.join(f'; {ways.count(w)} with `{w}`' for w in ('partial', 'rounds') if w in ways)
          + ('; no limit' if least is None else f'; refuted under {least}: {"not refuted" if n >= least else "not decided" if n + count.get("not made", 0) + count.get("no answer", 0) >= least else "REFUTED"}')
          + (f'; BROKEN by it, hand files of callers that no longer fit: {", ".join(broken)}' if broken else '')
          + (f'; NOT MADE, trees that put.sh did not finish: {", ".join(left)}' if left else '')); return n >= (least or 0) and not broken and not left

if __name__ == '__main__':
    if '--list' in sys.argv: i = sys.argv.index('--list'); LIST = os.path.abspath(sys.argv[i + 1]); del sys.argv[i:i + 2]
    if sys.argv[1:2] == ['make'] and len(sys.argv) > 2: known(sys.argv[2:3], sys.argv[3:]); sys.exit(make(sys.argv[2], sys.argv[3:]))
    if sys.argv[1:2] in (['make'], ['-h'], ['--help']): sys.exit(__doc__)
    sets = sys.argv[1:] or list(dict.fromkeys(l.split()[0] for l in open(LIST) if l.strip() and l[0] != '#')); known(sets); sys.exit(not all([table(s) for s in sets]))
