"""usage: faults.py ; plants each fault below in a copy of Console.hs or
console.cuts and compares the console with GHC, which has to reveal the
fault.

The exit status is 0 only if every fault is noticed and the files without a
fault are accepted. Needs what measure.py needs.
"""
import os, shutil, subprocess, sys
H = os.path.dirname(os.path.abspath(__file__)); W = os.path.abspath(os.environ['MADE'] + '/ghc-tests/faults'); shutil.rmtree(W, ignore_errors=True); os.makedirs(W)
back = '(lam (lam (app (app (con 0) (var 0)) (con 0))))'
faults = [('none', '', '', ''),
  ('stdout goes to stderr', 'Console.hs', '(_, 1) -> Out c w', '(_, 1) -> Err c w'),
  ('the newline of putStrLn is lost', 'Console.hs', 'if nl then', 'if False then'),
  ('a string is written in reverse', 'Console.hs', "case put h c w of !w' -> putAll h cs w'", "case putAll h cs w of !w' -> put h c w'"),
  ('a string that throws is written up to that point', 'Console.hs', 'evaluated (!_ : cs) = evaluated cs', 'evaluated _ = ()'),
  ('hFlush drops what was written', 'Console.hs', 'hFlush _ w = (w, ())', 'hFlush _ w = (Begin, ())'),
  ('the awaited text is not compared', 'Console.hs', '| c == d -> Await rest', '| otherwise -> Await rest'),
  ('the awaited text is not consumed', 'Console.hs', '| c == d -> Await rest', '| c == d -> Await text'),
  ('stderr is stdout', 'console.cuts', '`GHC.Internal.IO.Handle.FD:stderr = (lit 2)', '`GHC.Internal.IO.Handle.FD:stderr = (lit 1)'),
  ('fail does not throw', 'console.cuts', '`GHC.Internal.Control.Monad.Fail:$cfail = (lam (lam (lam raise)))', '`GHC.Internal.Control.Monad.Fail:$cfail = (lam ' + back + ')'),
  ('exitWith goes on', 'console.cuts', '`GHC.Internal.System.Exit:exitWith = (lam (lam raise))', '`GHC.Internal.System.Exit:exitWith = ' + back),
  ('fail throws as soon as it is evaluated', 'console.cuts', '`GHC.Internal.Control.Monad.Fail:$cfail = (lam (lam (lam raise)))', '`GHC.Internal.Control.Monad.Fail:$cfail = (lam (lam raise))')]
bad = 0
for what, file, old, new in faults:
    env = dict(os.environ, WORK=W, TAKEN=W + '/taken'); shutil.rmtree(W + '/taken', ignore_errors=True); os.mkdir(W + '/taken')
    for f, v in (('Console.hs', 'CONSOLE'), ('console.cuts', 'CONSOLE_CUTS')):
        s = open(f'{H}/{f}').read()
        if f == file: assert s.count(old) == 1, what; s = s.replace(old, new)
        open(f'{W}/{f}', 'w').write(s); env[v] = f'{W}/{f}'
    r = [subprocess.run([sys.executable, '-I', H + '/measure.py', *a], env=env, capture_output=True, text=True) for a in (['prepare'], ['rows', 'console'])]; lines = r[1].stdout.splitlines()
    died = any(x.returncode for x in r); wrong = [l for l in lines if '\tpassed\t' not in l]; ok = not died and bool(lines) and bool(wrong) == bool(file); bad += not ok
    print('ok ' if ok else 'NOT', what, '|', r[0].stderr[-300:] + r[1].stderr[-300:] if died else f'{len(wrong)} of {len(lines)} programs', *(l.split('\t', 1)[1][:150] for l in wrong[:1]), flush=True)
print(f'{len(faults) - 1} faults, {bad} not as they should be'); sys.exit(bad != 0)
