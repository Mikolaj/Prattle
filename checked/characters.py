"""usage: characters.py

Compares the general category of each of the 1114112 characters on
the machine with sharing and in GHC. The function is `block` of
tests/Categories.hs, which makes one number of 64 categories.
"""
import os, subprocess
from ask import *
D = f'{MADE}/tests/characters'; GHC = (os.environ.get('GHC_TREE') or H + '/../../ghc') + '/_build/stage1/bin/ghc'; os.makedirs(D + '/ghc', exist_ok=True)
subprocess.run([H + '/core.sh', D, H + '/tests/Categories.hs'], check=True)
subprocess.run([H + '/../trusted/link.sh', '--quiet', D, 'Categories', 'block'], check=True)
open(D + '/ghc/Main.hs', 'w').write('import Categories\nmain :: IO ()\nmain = mapM_ (print . block) [0 .. 1114111 `div` 64]\n')
subprocess.run([H + '/on', GHC, '-O1', '-w', '-v0', '-XGHC2024', '-package-env', '-', '-i' + H + '/tests', '-outputdir', D + '/ghc', '-o', D + '/ghc/main', D + '/ghc/Main.hs'], check=True)
want = [int(x) for x in subprocess.run([H + '/on', D + '/ghc/main'], capture_output=True, text=True, check=True).stdout.split()]
got = run(D + '/antt/src/Program.antt', [app(top('z`block'), int_(k)) for k in range(len(want))], True, 1_000_000)
bad = [k for k, (w, (v, _)) in enumerate(zip(want, got)) if v != (0, [w])]
for k in bad[:9]: print('DIFFERENT from the character', 64 * k, got[k][0], '| GHC', want[k])
print(f'characters: {64 * len(want)}, {len(bad)} of {len(want)} blocks different; {sum(n for _, n in got)} steps, at most {max(n for _, n in got)} for a block')
