#!/bin/sh
# usage: checked/properties/others.sh OUT MODULE
#
# Runs the properties in MODULEProps.hs on changed versions of the functions
# of the program that they name: each function is changed at small inputs
# (harness/Others.hs). The program P becomes the module POriginal, and P, which
# the properties import, has its functions in a form that can be changed.
here=$(cd "$(dirname "$0")" && pwd); kit=$(dirname "$here"); m=$2; mkdir -p "$1/$m.o"; out=$(cd "$1" && pwd); ghc=${GHC_TREE:-$kit/../../ghc}/_build/stage1/bin/ghc
db=$("$here/db.sh" "$ghc") || exit 1
of=$("$here/of.sh" "$m")
python3 - "$kit/programs/$of.hs" "$here/${m}Props.hs" "$out" "$m" "$of" <<'P' || exit 1
import re, sys
program, props, out, m, of = sys.argv[1:]; s, p = open(program).read(), open(props).read(); code = re.sub(r'(?m)--.*$|\bhiding *\([^)]*\)', '', p)
head = re.search(rf'(?m)^module {of}\b([\s\S]*?)\bwhere', s); listed = re.findall(r"[\w']+", head[1])
fs = [f for l in re.findall(r"(?m)^([a-z_][\w', ]*?) *::", s) for f in re.split(r' *, *', l) if (not listed or f in listed) and re.search(rf"(?<![\w']){re.escape(f)}(?![\w'])", code)]
ps = [n for b, n in re.findall(r"(?m)((?:^--.*\n)*)^(p_[\w']+) ::", p) if not re.search('(?m)^-- refuted: ', b)]  # one that is false of the program too would refuse everything
if not fs: sys.exit(f'{m}: no function of the program is named by the properties')
functions = [f for f in fs if re.search(rf"(?m)^{re.escape(f)} *::.*-> *ShowS$", s)]; fs = [f for f in fs if f not in functions]  # the harness cannot compare such a value
open(f'{out}/{m}.names', 'w').write('\n'.join(fs) + '\n'); open(f'{out}/{m}.functions', 'w').write(''.join(f + '\n' for f in functions))
q = ', '.join("'" + x for x in ps)
open(f'{out}/{of}Original.hs', 'w').write(s[:head.start()] + f'module {of}Original' + s[head.start() + len(f'module {of}'):])
open(f'{out}/{of}.hs', 'w').write(f'{{-# LANGUAGE TemplateHaskell #-}}\nmodule {of} ({", ".join(fs + ["changed_" + f for f in fs])}, module {of}Original) where\nimport {of}Original hiding ({", ".join(fs)})\nimport qualified {of}Original as O\nimport Prelude (concat, mapM, sequence, (<$>), (>>=))\nimport Language.Haskell.TH (Info (..), reify)\nimport Some (instancesFor)\nimport Others (changes)\n\nconcat <$> sequence [mapM reify [{", ".join(chr(39) + "O." + f for f in fs)}] >>= \\is -> instancesFor [t | VarI _ t _ <- is]]\n\nchanges [{", ".join(chr(39) + "O." + f for f in fs)}]\n')
open(f'{out}/{m}.o/Main.hs', 'w').write(f'{{-# LANGUAGE TemplateHaskell #-}}\nmodule Main (main) where\nimport {m}Props\nimport {of} hiding (main)\nimport Check\nimport Others\nimport Some (instancesFor)\nimport Language.Haskell.TH (Info (..), reify)\n\nconcat <$> sequence [mapM reify [{q}] >>= \\is -> instancesFor [t | VarI _ t _ <- is]]\n\nmain :: IO ()\nmain = others "{m}" [{", ".join("changed_" + f for f in fs)}] $(properties [{q}])\n')
P
"$kit/on" "$ghc" -XGHC2024 -package-env - -XMultiWayIf -package-db "$db" -package QuickCheck -package template-haskell -O0 -w -v0 -rtsopts -with-rtsopts=-M800m \
  -i"$out/$m.o:$out:$here/harness:$kit/programs:$kit/../trusted:$here" -outputdir "$out/$m.o" -o "$out/$m" "$out/$m.o/Main.hs" || exit 1
while read -r f; do "$kit/on" -t 300 "$out/$m" "$f" || echo "$m.$f: FAILED, exit $?"; done < "$out/$m.names"
while read -r f; do echo "$m.$f: NOT TRIED, its value is a function; 0 changed functions, none that no property refuses"; done < "$out/$m.functions"
