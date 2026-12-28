"""usage: checked/old/old.py [TREE...]

Puts each of these trees, by default all, together as MADE/old/TREE,
a project of AnTT, checks all of it without AnTT's cache, and refuses
holes. From `antt report` it then checks that the tree assumes nothing and
has the theorems that its file `theorems` names. That file has lines of these
forms:

  library NAME            the name of the tree's library, with which its
                          files import each other
  kit FILE...             files of the current kit that are added to those
                          of the tree
  mount NAME TREE         another tree as a library of this name
  theorem MODULE NAME...  the theorems for which the tree is kept

The project file is the one of checked/project.sh, with this name and these
mounts. AnTT's limits are sufficient for all trees; checked/on has those of
memory.

The last line for each tree is `old TREE: N modules accepted, nothing
assumed`, or it says what is wrong, and then the program ends with 1.
"""
import json, os, re, shutil, subprocess, sys
H = os.path.dirname(os.path.abspath(__file__)); CHECKED = os.path.dirname(H); KIT = os.path.dirname(CHECKED)
MADE = os.path.realpath(os.environ.get('MADE') or KIT + '/made'); ANTT = os.environ.get('ANTT') or KIT + '/antt-target/release/antt'
TREES = sorted(t for t in os.listdir(H) if os.path.exists(f'{H}/{t}/theorems'))

def lay(tree, d):
    """Makes the project of a tree in the new folder d; returns the name of its
    library, its theorems by module, and its modules.
    """
    shutil.rmtree(d, ignore_errors=True); subprocess.run([CHECKED + '/project.sh', d], check=True); src = d + '/antt/src'; f = d + '/antt/antt-project.json'
    project = json.load(open(f)); theorems = {}; files = [f'{H}/{tree}/{m}' for m in os.listdir(f'{H}/{tree}') if m.endswith('.antt')]
    for l in open(f'{H}/{tree}/theorems'):
        what, *words = l.split()
        if what == 'library': project['name'] = words[0]
        elif what == 'kit': files += [f'{KIT}/{w}' for w in words]
        elif what == 'mount': project['mounts'][words[0]] = f'{d}/{words[0]}/antt'; lay(words[1], f'{d}/{words[0]}')
        elif what == 'theorem': theorems.setdefault(words[0], []).extend(words[1:])
        else: sys.exit(f'{tree}/theorems: no line begins with {what}')
    for p in files: shutil.copy(p, src)
    modules = sorted(m[:-5] for m in os.listdir(src))
    if len(modules) < len(files): sys.exit(f'{tree}: two files with the same name')
    open(src + '/Lib.antt', 'w').write(''.join(f'pub mod {m}\n' for m in modules)); json.dump(project, open(f, 'w')); os.makedirs(d + '/out', exist_ok=True)
    return project['name'], theorems, modules

def wrong(tree):
    """What is wrong with the tree, or None, and its modules."""
    d = f'{MADE}/old/{tree}'; library, theorems, modules = lay(tree, d); report = d + '/out/report.json'
    with open(report, 'w') as out, open(d + '/out/report.err', 'w') as err:
        code = subprocess.run(['timeout', '1200', CHECKED + '/on', ANTT, 'report', '--no-cache', '--declared', '-j', '1', 'src'], cwd=d + '/antt', stdout=out, stderr=err).returncode
    try: r = json.load(open(report))
    except ValueError: return f'AnTT gave no answer, exit {code}: ' + ' '.join(open(d + '/out/report.err').read().split())[-300:], modules
    # `check` tells a person more than `report`
    if code or r['verdict'] != 'accepted':
        subprocess.run(f'{CHECKED}/check.sh {d} all > {d}/out/all.txt 2>&1', shell=True)
        said = re.findall(r'^src/\S+: [A-Z][A-Za-z]*:.*', open(d + '/out/all.txt').read(), re.M) + ['holes in ' + m['name'] for m in r['modules'] if m['holes']['declarations']] + ['axiom ' + a for a in r.get('axioms', [])]
        return f"{'refused' if code == 1 else 'AnTT gave no answer'}, exit {code}, {r['verdict']}: " + ' '.join(said[:2])[:600], modules
    own = {f'{library}.{m}' for m in modules}; seen = {m for l in r['libraries'] for m in l['own_modules']} - {library}
    if own != seen: return 'AnTT did not check these: ' + ' '.join(own ^ seen), modules
    if r['trust']['assumed'] or r['trust']['on_trust_by_module'] or r.get('axioms'): return 'assumed: ' + ' '.join(map(str, r['trust']['assumed'] + r['trust']['on_trust_by_module'] + r.get('axioms', []))), modules
    gone = [f'{m}.{n}' for m, ns in theorems.items() for n in ns if n not in r['declared'].get(f'{library}.{m}', [])]
    return 'these theorems are gone: ' + ' '.join(gone) if gone or not theorems else None, modules

if __name__ == '__main__':
    bad = 0
    if unknown := set(sys.argv[1:]) - set(TREES): sys.exit('no such tree: ' + ' '.join(unknown))
    for tree in sys.argv[1:] or TREES:
        why, modules = wrong(tree); bad += bool(why)
        print(f'old {tree}: ' + (f'WRONG, {why}' if why else f'{len(modules)} modules accepted, nothing assumed'), flush=True)
    sys.exit(bool(bad))
