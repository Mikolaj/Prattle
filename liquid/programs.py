"""Runs the programs of the converted examples through Prattle. It checks
whether the kit supports their functions, by loop/survey.py, and whether the
machine, checked/machine, gives what GHC gives.

The machine runs on small inputs that the generators of the properties
draw. It runs the property itself, and each function whose result can be
compared.
"""
import os, re, shutil, signal, subprocess, sys
here = os.path.dirname(os.path.abspath(__file__)); kit = os.path.dirname(here); sys.path.insert(0, f'{kit}/loop')
import survey
MADE = os.environ['MADE']; OUT = f'{MADE}/liquid'; STEPS = 3000000; SLOW = float(os.environ.get('SLOW') or 1)
# the versions of `Say.hs` and `Said.hs` that record nothing
CLAIMS = f'{kit}/checked/properties'
first_error = lambda text: ' '.join(re.sub(r'(?s).*?error:', '', text, count=1).split())[:200] or 'no message'
def on(*args, **kw): return subprocess.run([f'{kit}/checked/on', *args], capture_output=True, text=True, errors='replace', **kw)

def through(small, store, one, d, name, code, sigs, ps, texts, funs):
    """{example: (passed, why)} for the examples of a module whose program is in
    d.

    SMALL is what Cases.hs printed; PS maps an example to its property, and
    TEXTS to the text of the property; FUNS has the functions that their
    properties call; ONE has the flags of GHC for packages that STORE has
    several times
    """
    # survey.py looks for the texts there
    module = lambda f: re.sub(r'\W', '_', f); file = name.replace('.', '_') + 'Props'; k = f'{d}/kit'; shutil.rmtree(k, ignore_errors=True); os.makedirs(k); os.symlink(d, f'{k}/src'); out = {}
    # a constructor that is an operator
    con = lambda t: re.sub(r"(?<![\w:'])(:[!#$%&*+./<=>?@^|~:-]+)(?= )", r'(\1)', t)
    runs = [(w, n, at, [con(a) for a in args.split('\1') if a], con(v)) for w, n, at, args, v in (l.split('\t') for l in small.split('\n') if l.count('\t') == 4)]
    head = '\n'.join(['{-# LANGUAGE GHC2024, MagicHash #-}', 'module Runs where'] + re.findall(r'(?m)^import\b[^\n]*(?:\n[ \t]+[^\n]*)*', code) + [f'import {name}', f'import qualified {name} as P', f'import {file}', 'import Say (Verdict)', ''])
    def line(j, r):
        w, n, at, args, got = r; at += ''.join(' ' + a for a in args); f = n if w == 'claim' else f'P.{n}' if re.match(r"[\w']+$", n) else f'(P.{n})'
        return f'run{j} = {f}{at}' + (' 64' if w == 'claim' else '' if got == 'raise' else f' == {got}')
    flags = f'-i -i{d}:{here}:{CLAIMS} -w -XUndecidableInstances -fbyte-code -package-db {store} -package containers ' + ' '.join(one)
    for turn in range(6):
        text = head + ''.join(line(j, r) + '\n' for j, r in enumerate(runs)); open(f'{d}/Runs.hs', 'w').write(text); start = head.count('\n') + 1
        r = subprocess.run([f'{kit}/checked/core.sh', k, f'{d}/Runs.hs'], capture_output=True, text=True, errors='replace', env={**os.environ, 'FLAGS': flags})
        if not r.returncode: break
        bad = {int(x) - start for x in re.findall(r'Runs\.hs:(\d+):\d+: error', r.stdout)}
        if not [j for j in bad if 0 <= j < len(runs)]: return {n: (False, 'GHC refuses: ' + first_error(r.stdout)) for n in sigs}
        runs = [r for j, r in enumerate(runs) if j not in bad]
    else: runs = []
    open(f'{k}/main', 'w').write('Runs')
    class Late(Exception): pass
    def late(*_): raise Late
    try:
        survey.OUT = d; signal.signal(signal.SIGALRM, late); signal.alarm(int(120 * SLOW)); facts = {f: (own, under) for f, _, own, under, _ in survey.analysed('kit')}; signal.alarm(0)
    except SystemExit as e: return {n: (False, f'the kit refuses: the linker: {" ".join(str(e).split())[:120]}') for n in sigs}
    except Late: return {n: (False, 'the survey did not finish within 120 s') for n in sigs}
    needed = {}
    for n in sigs:
        words = set(re.findall(r"[A-Za-z_][\w']*|[-!#$%&*+./<=>?@\\^|~:]+", texts.get(n, ''))); own = [f for f in facts if f.split(':', 1)[1] == n and f.startswith(name + ':')]
        needed[n] = [f for f in facts if f.split(':', 1)[1] in words and f.split(':', 1)[0] not in ('Runs', file, 'Say', 'Said', 'Stops', 'Liquid', 'LiquidSets', 'LiquidElements')] + own
        needed[n] = own if n in funs or n not in ps else [f for f in needed[n] if f not in own]
        no = [x for f in needed[n] for x in facts[f][0] + facts[f][1]]
        if no: out[n] = (False, 'the kit refuses: ' + ' '.join('|'.join(no[0]).split()))
    mine = {n: [j for j, r in enumerate(runs) if r[0] == 'claim' and r[1] == ps.get(n) or r[0] == 'value' and r[1] == n] for n in sigs if n not in out}
    def machine(js):
        """the results of the machine for these runs, or why the linker stops"""
        r = subprocess.run([f'{kit}/trusted/link.sh', '--quiet', k, 'Runs', *[f'run{j}' for j in js]], capture_output=True, text=True)
        if r.returncode: return ' '.join((r.stdout + r.stderr).split())[:120]
        try: r = on(f'{MADE}/tools/machine', '--shared', '--limit', str(STEPS), f'{k}/antt/src/Program.antt', input=''.join(f'(top z`run{j})\n' for j in js), timeout=SLOW * (60 + 5 * len(js)))
        except subprocess.TimeoutExpired: return 'the machine: it did not finish in time'
        got = [l.split(' ', 2)[2] for l in r.stdout.split('\n') if l.count(' ') >= 2]
        return dict(zip(js, got)) if len(got) == len(js) else 'the machine: ' + ' '.join(r.stderr.split())[:100]
    all_ = machine(sorted({j for js in mine.values() for j in js})) if any(mine.values()) else {}
    for n, js in mine.items():
        got = all_ if isinstance(all_, dict) else machine(js) if js else {}
        if not js: out[n] = (False, 'not run: ' + ('no input that can be written' if n in ps else 'no property'))
        elif isinstance(got, str): out[n] = (False, 'the kit refuses: ' + got)
        else:
            wanted = {j: runs[j][4] if runs[j][0] == 'claim' or runs[j][4] == 'raise' else '1/0' for j in js}; late_ = [j for j in js if got[j] == 'beyond']; odd = [j for j in js if j not in late_ and got[j] != wanted[j]]
            if odd: out[n] = (False, f'different: {line(odd[0], runs[odd[0]]).split(" = ", 1)[1][:90]}: GHC {wanted[odd[0]]}, the machine {got[odd[0]][:20]}')
            elif len(late_) == len(js): out[n] = (False, f'no end within {STEPS} steps')
            else: out[n] = (True, f'{len(js) - len(late_)} runs as on GHC' + (f', {len(late_)} beyond {STEPS} steps' if late_ else '') + ('' if needed[n] else '; CONDITIONAL: no function of the program is in what was run'))
    return out
