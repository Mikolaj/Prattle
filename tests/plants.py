r"""usage: tests/plants.py [NAME..] ; plants each fault of tests/plants.tsv, or
only those named, in a copy of the kit, and runs all steps of the matrix over
its row there.

The step that the line names has to notice the fault, by a cell that passes
without the fault and not with it, and no other step may notice it. This
shows that the step is worth its cost.

A line has, with tabs between: NAME, STEP, ROW, FILE, a text that occurs once
in the file, the text that replaces it, and WHY. A \n in these texts is a
line end. If the file is a module of properties, its row goes through the
steps too. If it is a hand file, its tree is made again and accepted, unread,
in the records of the copy.

The copies are MADE/plants/NAME, and the output of each step is there in
said/STEP.ROW.
"""
import glob, os, re, shutil, subprocess, sys
kit = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); MADE = os.path.realpath(os.environ.get('MADE') or f'{kit}/made'); sys.path.insert(0, f'{kit}/checked'); bad = 0
plants = [l.rstrip('\n').split('\t') for l in open(f'{kit}/tests/plants.tsv') if l.strip() and l[0] != '#']; wanted = sys.argv[1:]
if unknown := set(wanted) - {p[0] for p in plants}: sys.exit(f'STOP: tests/plants.tsv has no {" ".join(unknown)}')
steps = [[x.strip() for x in l.split(' | ')] for l in open(f'{kit}/tests/steps.list') if l.strip() and l[0] != '#']; files = {}
for l in open(f'{kit}/tests/codes.list'):
    if l.strip() and l[0] != '#' and not l.startswith('none') and ' = ' not in l:
        _, prefix, _, fs = l.strip().split(' | ')
        for f in fs.split():
            for g in glob.glob(f'{kit}/{f}'): files[(prefix if prefix != '-' else '') + os.path.basename(g)[:-3]] = os.path.relpath(g, kit)
trees = [l.split('#')[0].split() for l in open(f'{kit}/checked/proofs.list') if l.strip() and l[0] != '#']
kinds = [[x.strip() for x in l.split(' | ')] for l in open(f'{kit}/tests/refusals.list') if l.strip() and l[0] != '#']; words = {}
# a reason with the verdict, or a kind of refusal
known = lambda step, said: len(said) > 1 and said[1] != '' or any(k[0] == step and re.search('.*'.join(map(re.escape, k[2].split('*'))), said[0], re.S) for k in kinds)

def asked(name, rows, change=None):
    """the verdicts of all steps over these rows in a copy of the kit with this
    change: (step, cell) -> passed, failed or none; `words` has what was said
    about each
    """
    d = f'{MADE}/plants/{name}'; shutil.rmtree(d, ignore_errors=True); os.makedirs(f'{d}/said'); made = f'{d}/made'; os.makedirs(f'{made}/trees'); os.makedirs(f'{made}/tmp')
    # without the tables, which every run writes, and without what only a reader
    # needs
    shutil.copytree(kit, f'{d}/kit', ignore=lambda at, ns: [n for n in ns if n in ('made', 'dist-newstyle', '__pycache__', '.git') or at.endswith('/ci') and n == 'work' or at == f'{kit}/tests' and n[0].isdigit() or at == kit and n.endswith('.md')])
    # by name, since other commands put files beside these
    for x in 'check.out', 'harness', 'hi', 'library', 'library.list', 'plugin', 'primitives.core', 'programs', 'tools', 'zlib': os.symlink(f'{MADE}/{x}', f'{made}/{x}')
    # put.sh removes the stamp of the trees
    shutil.copytree(f'{MADE}/stamps', f'{made}/stamps')
    mine = [t for t, m, *ns in trees if change and change[0].startswith(f'checked/proofs/{t}/')
            or any(os.path.normpath(f'checked/programs/{x}.hs') == files[r] for r in rows for x in [m] + [os.path.join(os.path.dirname(m), n.split(':')[0]) for n in ns if ':' in n])]
    # those of the rows are copied: each names the MADE that it belongs to, and
    # prove.sh writes there
    for t in os.listdir(f'{MADE}/trees'):
        if t in mine: shutil.copytree(f'{MADE}/trees/{t}', f'{made}/trees/{t}', symlinks=True, ignore=shutil.ignore_patterns('try'))
        else: os.symlink(f'{MADE}/trees/{t}', f'{made}/trees/{t}')
    for r in rows:
        os.makedirs(f'{made}/matrix/{r}')
        for f in glob.glob(f'{MADE}/matrix/{r}/pool*.json'): shutil.copy(f, f'{made}/matrix/{r}')
    env = {**os.environ, 'MADE': made}; sh = lambda *a: subprocess.run(a, cwd=f'{d}/kit', env=env, capture_output=True, text=True, errors='replace'); sh('checked/project.sh', *(f'{made}/trees/{t}' for t in mine))
    if change:
        file, old, new = change; s = open(f'{d}/kit/{file}').read()
        if s.count(old) != 1: sys.exit(f'STOP: {name}: {file} has {s.count(old)} times {old}')
        open(f'{d}/kit/{file}', 'w').write(s.replace(old, new))
        for t, m, *_ in trees:
            if file.startswith(f'checked/proofs/{t}/'):
                r = sh('./make.sh', '-1', t); print(r.stdout + r.stderr)
                # accepted without reading; otherwise `proof` would only say
                # that the record has something else
                r = sh('checked/prove.sh', 'accept', t); print(r.stdout + r.stderr)
    out = {}
    for r in rows:
        for step in dict.fromkeys(s[1] for s in steps):
            line = max((s for s in steps if s[1] == step and (s[0] == '*' or r.startswith(s[0]))), key=lambda s: len(s[0]) if s[0] != '*' else 0)
            if line[2] == '-' or line[4] == '?': continue
            x = sh('sh', '-c', line[4], 'sh', r, files[r]); open(f'{d}/said/{step}.{r.replace("/", ".")}', 'w').write(x.stdout + x.stderr); ls = [l.split('\t') for l in x.stdout.splitlines()]
            if x.returncode or not ls or ls[-1][:3] != ['end', step, r]: out[step, r] = 'died'; continue
            out[step, r] = 'passed'; out.update({(step, l[1]): l[2] for l in ls if l[0] == step and len(l) > 2}); words.update({(name, step, l[1]): l[3:] + [''] for l in ls if l[0] == step and len(l) > 2})
    # the programs that `property` leaves for its next run, which does not exist
    # for a copy
    for f in glob.glob(f'{made}/matrix/*/property/*Props'): os.remove(f)
    return out

stamps = lambda: {s: open(f'{MADE}/stamps/{s}').read() for s in os.listdir(f'{MADE}/stamps')}
plain, were = {}, stamps()
for name, step, row, file, old, new, why in plants:
    if wanted and name not in wanted: continue
    text = lambda s: s.replace('\\n', '\n'); rows = [row] + [r for r, f in files.items() if f == file and r != row]
    # a cell that does not pass without the fault cannot notice it, and this
    # would not be seen otherwise
    if tuple(rows) not in plain:
        plain[tuple(rows)] = asked('none', rows)
        for (s, c), v in plain[tuple(rows)].items():
            if v != 'passed' and (v == 'died' or not known(s, words['none', s, c])): bad += 1; print(f'without a fault, {s} of {c}: {v}, {(words.get(("none", s, c)) or [""])[0][:200]}: NOT AS IT SHOULD BE', flush=True)
    now = asked(name, rows, (file, text(old), text(new))); before = plain[tuple(rows)]
    by = {}
    for (s, c), v in before.items():
        if v == 'passed' and now.get((s, c)) != 'passed': by.setdefault(s, []).append(c)
    # a step that dies has noticed nothing
    dead = [f'{s}.{r}' for (s, r), v in now.items() if v == 'died']; good = list(by) == [step] and not dead; bad += not good
    print(f'{name}: ' + ('; '.join(f'{s} notices it by {" ".join(cs)}' for s, cs in by.items()) or 'NOTHING NOTICES IT') + (', and no other step' if good else f'; only {step} should notice it' + f', and {" ".join(dead)} did not finish' * bool(dead) + ': NOT AS IT SHOULD BE'), flush=True)
if gone := sorted({s for s, _ in were.items() ^ stamps().items()}): bad += 1; print(f'the plants have changed the stamps {" ".join(gone)} of {MADE}, which tell make.sh what it has made: NOT AS IT SHOULD BE')
print(f'plants: {len(plants) if not wanted else len(wanted)} faults, {bad} not as they should be'); sys.exit(bad > 0)
