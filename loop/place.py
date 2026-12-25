"""The only place that says where the loop finds the kit and where it
writes. These come from the environment, for this process and for the scripts
that it calls:

  KIT      a folder with `trusted/` and `checked/`, by default the one that
           this folder is in; only faults.py gives another
  MADE     what make.sh made, by default KIT/made
  LOOP     all output, by default MADE/loop
  CACHE    what AnTT has checked, by default LOOP/cache
  PRINTER  by default antt2hs.py here

GHC_TREE, RATTLE_TREE, ANTT and CPUS are as for make.sh.
"""
import os, re
here = os.path.dirname(os.path.abspath(__file__))
KIT = os.path.realpath(os.environ.get('KIT') or f'{here}/..')
MADE = os.path.abspath(os.environ.get('MADE') or f'{KIT}/made')
LOOP = os.path.abspath(os.environ.get('LOOP') or f'{MADE}/loop')
CACHE = os.path.abspath(os.environ.get('CACHE') or f'{LOOP}/cache')
GHC_TREE = os.path.realpath(os.environ.get('GHC_TREE') or f'{here}/../../ghc')
RATTLE_TREE = os.path.realpath(os.environ.get('RATTLE_TREE') or f'{here}/../../rattle')
ANTT = os.path.realpath(os.environ.get('ANTT') or f'{here}/../antt-target/release/antt')
PRINTER = os.environ.get('PRINTER') or f'{here}/antt2hs.py'
CHECKED, TRUSTED, ON = f'{KIT}/checked', f'{KIT}/trusted', f'{KIT}/checked/on'
# PLAIN: clause.py leaves the plain function to the scripts of loop/
os.environ.update(KIT=KIT, MADE=MADE, LOOP=LOOP, CACHE=CACHE, GHC_TREE=GHC_TREE, RATTLE_TREE=RATTLE_TREE, ANTT=ANTT, PLAIN='no')

def cpus():
    """the CPUs of `checked/on`, as single numbers"""
    s = os.environ.get('CPUS') or re.search(r'\$\{CPUS:-([\d,-]+)\}', open(ON).read())[1]
    return [str(i) for p in s.split(',') for a, _, b in [p.partition('-')] for i in range(int(a), int(b or a) + 1)]
