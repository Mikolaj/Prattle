#!/bin/sh
# usage: checked/properties/others.sh OUT MODULE
#
# Tests changed functions against the properties of a program, MODULEProps.hs
# (harness/Others.hs). Each function of the program that the properties name
# is changed at small inputs. The program P becomes the module POriginal, and
# P, which the properties import, has its functions in a form that can be
# changed. HARNESS is another folder for the harness.
#
# If a function that they name cannot be changed in this way, such as a method
# of a class, it prints why.
here=$(cd "$(dirname "$0")" && pwd); kit=$(dirname "$here"); m=$2; mkdir -p "$1/$m.o"; out=$(cd "$1" && pwd); ghc=${GHC_TREE:-$kit/../../ghc}/_build/stage1/bin/ghc
db=$("$here/db.sh" "$ghc") || exit 1
# the `containers` and the `transformers` that come with GHC, as for the
# theorems, and not another version that cabal has for QuickCheck
ids=$(for p in containers transformers; do basename "$(ls "$(dirname "$ghc")/../lib/package.conf.d/$p"-[0-9]*.conf | head -1)" .conf | sed 's/^/-package-id /'; done)
of=$("$here/of.sh" "$m")
python3 -I - "$kit/programs/$of.hs" "$here/${m}Props.hs" "$out" "$m" "$of" <<'P' || exit 1
import re, sys
program, props, out, m, of = sys.argv[1:]; s, p = open(program).read(), open(props).read(); code = re.sub(r'(?m)--.*$|\bhiding *\([^)]*\)', '', p)
head = re.search(rf'(?m)^module {of}\b([\s\S]*?)\bwhere', s); listed = re.findall(r"[\w']+|\([^\w\s()]+\)", head[1])
text = re.sub(r'(?m)(?<!\S)--.*$|\{-[\s\S]*?-\}', '', s); NAME = r"(?:[a-z_][\w']*|\([^\w\s()]+\))"; SIGNED = rf"({NAME}(?:\s*,\s*{NAME})*)\s*::"
named = lambda ls: [f for l in ls for f in re.split(r'\s*,\s*', l) if (not listed or f in listed) and re.search(rf"(?<![\w']){re.escape(f)}(?![\w'])" if f[0] != '(' else rf"(?<![^\w\s()]){re.escape(f[1:-1])}(?![^\w\s()])", code)]
fs = named(re.findall(rf'(?m)^{SIGNED}', text)); left = {f: 'it is an operator' for f in fs if f[0] == '('}
left |= {f: 'it is a method of a class' for f in named(l for c in re.findall(r'(?m)^class\b.*\n(?:[ \t].*\n|\n)*', text) for l in re.findall(rf'(?m)^[ \t]+{SIGNED}', c))}
left |= {f: 'it has no signature' for f in named(re.findall(r"""(?m)^(?!module |where\b|import |data |type |newtype |class |instance )([a-z_][\w']*)(?: +[\w'"(\[~!-][^\n=]*)? *(?:=|\||$)""", text)) if f not in fs}
ps = [n for b, n in re.findall(r"(?m)((?:^--.*\n)*)^(p_[\w']+) ::", p) if not re.search('(?m)^-- refuted[:,] ', b)]  # one that is false of the program too would refuse everything
if not fs: sys.exit(f'{m}: no function of the program is named by the properties')
left |= {f: 'its value is a function' for f in fs if re.search(rf"(?m)^{re.escape(f)} *::.*-> *ShowS$", s)}; fs = [f for f in fs if f not in left]  # the harness cannot compare such a value
open(f'{out}/{m}.names', 'w').write('\n'.join(fs) + '\n'); open(f'{out}/{m}.left', 'w').write(''.join(f'{f}\t{why}\n' for f, why in left.items()))
q = ', '.join("'" + x for x in ps)
open(f'{out}/{of}Original.hs', 'w').write(s[:head.start()] + f'module {of}Original' + s[head.start() + len(f'module {of}'):])
open(f'{out}/{of}.hs', 'w').write(f'{{-# LANGUAGE TemplateHaskell #-}}\nmodule {of} ({", ".join(fs + ["changed_" + f for f in fs])}, module {of}Original) where\nimport {of}Original hiding ({", ".join(fs)})\nimport qualified {of}Original as O\nimport Prelude (concat, mapM, sequence, (<$>), (>>=))\nimport Language.Haskell.TH (Info (..), reify)\nimport Some (instancesFor)\nimport Others (changes)\n\nconcat <$> sequence [mapM reify [{", ".join(chr(39) + "O." + f for f in fs)}] >>= \\is -> instancesFor [t | VarI _ t _ <- is]]\n\nchanges [{", ".join(chr(39) + "O." + f for f in fs)}]\n')
open(f'{out}/{m}.o/Main.hs', 'w').write(f'{{-# LANGUAGE TemplateHaskell #-}}\nmodule Main (main) where\nimport {m}Props\nimport {of} hiding (main)\nimport Check\nimport Others\nimport Some (instancesFor)\nimport Language.Haskell.TH (Info (..), reify)\n\nconcat <$> sequence [mapM reify [{q}] >>= \\is -> instancesFor [t | VarI _ t _ <- is]]\n\nmain :: IO ()\nmain = others "{m}" [{", ".join("changed_" + f for f in fs)}] $(properties [{q}])\n')
P
"$here/harness.sh" "$out/$m.o" "$ghc" "$db" "$ids" "$out" ${HARNESS:+"$HARNESS"}
"$kit/on" "$ghc" -XGHC2024 -package-env - -XMultiWayIf -package-db "$db" -package QuickCheck $ids -package template-haskell -package unix -O0 -w -v0 -dynamic -rtsopts -with-rtsopts=-M800m \
  -i"$out/$m.o:$out:${HARNESS:-$here/harness}:$kit/programs:$kit/../trusted:$here" -odir "$out/$m.o" -hidir "$out/$m.o" -dumpdir "$out/$m.o" -o "$out/$m" "$out/$m.o/Main.hs" || exit 1
while read -r f; do "$kit/on" -T 300 "$out/$m" "$f" || echo "$m.$f: FAILED, exit $?"; done < "$out/$m.names"
while IFS="$(printf '\t')" read -r f why; do echo "$m.$f: NOT TRIED, $why; 0 changed functions, none that no property refuses"; done < "$out/$m.left"
