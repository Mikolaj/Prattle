"""usage: taken.py [NAME ...]

Checks whether the kit supports each program of tests/taken.list. It did not
when the program was entered: these programs show the limits of the kit, most
of which are listed in METHOD.md. A line of the list has, with tabs between:

  NAME  FILE  FUNCTIONS  WORDS

FILE is checked/refused/FILE.hs, or a path from checked/. The last of
FUNCTIONS is the one that is tested, the others are its callees that need a
file; `FUNCTION turns` and the like are written as `FUNCTION:turns`. WORDS
are from the message about it. If there is a folder checked/refused/NAME,
it has the hand files; otherwise each function gets one with only its first
line, from which its clause is computed.

For each it prints a line `taken NAME passed|failed WHY`, with tabs
between. It passes if start.sh gives the function a type, put.sh computes its
clause, and the clause is complete, without `unfinished`. If there are hand
files, AnTT has to accept them.

Then it prints `taken words passed|failed WHY`: whether each refusal had the
WORDS of its line, and no traceback, so that another refusal or a fault of a
script is not mistaken for the known one.

SHOW=1 prints also the messages, KEEP=1 leaves the projects, MADE/taken/NAME.
"""
import multiprocessing, os, re, shutil, subprocess, sys
H = os.path.dirname(os.path.abspath(__file__)); MADE = os.path.realpath(os.environ.get('MADE') or H + '/../made')

def rows():
    out = []
    for l in open(H + '/../tests/taken.list'):
        if not l.strip() or l[0] == '#': continue
        p = l.rstrip('\n').split('\t')
        if len(p) != 4 or not all(p): sys.exit(f'not a line of four parts: {l[:160]}')
        out.append(p)
    if len({p[0] for p in out} | {'words'}) <= len(out): sys.exit('a name occurs twice, or is `words`')
    return out

def run(*c): r = subprocess.run(('taskset', '-c', cpu, *c), capture_output=True, text=True, errors='replace', cwd=H); return r.returncode, r.stdout + r.stderr

def tried(name, file, functions, words):
    """None if the kit supports it, otherwise the reason why not."""
    d = f'{MADE}/taken/{name}'; shutil.rmtree(d, ignore_errors=True); os.makedirs(d); asked = [f.split(':') for f in functions.split()]
    code, said = run('./start.sh', d, f'{file}.hs' if '/' in file else f'refused/{file}.hs', *[f for f, *_ in asked])
    if code: return said
    if m := re.search(rf'(?m)^  z`{re.escape(asked[-1][0])}: .*REFUSED: (.*)', said): return m[1]
    hands = f'{H}/refused/{name}'
    if not os.path.isdir(hands):
        hands = d + '/hands'; os.makedirs(hands)
        for f, *how in asked: open(f'{hands}/{f}.antt', 'w').write(' '.join(['-- by hand:', f, *how]) + '\n')
        code, said = run('./put.sh', d, hands); file = subprocess.run([sys.executable, H + '/skeleton.py', d, 'module', asked[-1][0]], capture_output=True, text=True).stdout.strip(); path = f'{d}/antt/src/{file}.antt'
        if not os.path.exists(path): return said
        clauses = re.findall(r'(?ms)^ *\S+-is :\s.*?(?=^ *unfolding)', open(path).read()); notes = open(p).read()[-1500:] if os.path.exists(p := f'{d}/out/{file}.put') else said
        if not clauses: return said
        if any('?clause' in c for c in clauses): return 'no clause: ' + notes
        whole = [' '.join(c.split()) for c in clauses if 'unfinished' in c]; return f'the clause has unfinished: {whole[0].rpartition("_body G")[2][:1200]} {notes}' if whole else None
    code, said = run('./put.sh', d, hands); return said if code else None

def verdict(row):
    try: why = tried(*row)
    except Exception as e: why = f'the script: {type(e).__name__}: {e}'
    if not os.environ.get('KEEP'): shutil.rmtree(f'{MADE}/taken/{row[0]}', ignore_errors=True)
    return row, why and ' '.join(why.split()) or None

def take(q):
    global cpu; cpu = os.environ['CPUS'] = q.get()

if __name__ == '__main__':
    asked = [r for r in rows() if not sys.argv[1:] or r[0] in sys.argv[1:]]; cpus = os.environ.get('CPUS', '0').split(','); q = multiprocessing.Queue(); [q.put(c) for c in cpus]; other = []
    say = lambda n, why: print('taken', n, 'failed' if why else 'passed', (why or '')[:400], sep='\t', flush=True)
    with multiprocessing.Pool(len(cpus), take, (q,)) as pool:
        for (n, file, functions, words), why in pool.imap_unordered(verdict, asked, chunksize=1):
            if os.environ.get('SHOW'): print('#', n, why, flush=True)
            say(n, why); other += [n] if why and (words not in why or 'Traceback (most recent call last)' in why) else []
    if not sys.argv[1:] or 'words' in sys.argv[1:]: say('words', 'refused with words that its line does not have: ' + ', '.join(other) if other else '')
    print('taken: done', flush=True)
