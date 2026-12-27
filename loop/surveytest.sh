#!/bin/sh
# usage: loop/surveytest.sh ; runs survey.py over a nofib that has one small
# program, in a folder under MADE that it removes.
#
# The program has functions that nothing stops, and functions that something
# stops. In these the reason is only in a method, in a module that has the name
# of one of the library, or in the instance that a function of the program
# gets. The script prints what the survey says of each function, after `itself:
# `.
kit=$(cd "$(dirname "$0")/.." && pwd); made=$(cd "${MADE:-$kit/made}" && pwd); G=$(realpath "${GHC_TREE:-$kit/../ghc}"); s=$made/surveytest; rm -rf "$s"; p=$s/ghc/nofib/imaginary/small
mkdir -p "$p/Data" "$s/made" "$s/ghc/nofib/spectral" "$s/ghc/nofib/real" "$s/ghc/nofib/nofib-common"; for x in "$G"/*; do [ "${x##*/}" = nofib ] || ln -s "$x" "$s/ghc/"; done; for x in library tools primitives.core plugin hi; do ln -s "$made/$x" "$s/made/$x"; done
echo 'SUBDIRS = small' > "$s/ghc/nofib/imaginary/Makefile"; for x in spectral real; do echo 'SUBDIRS =' > "$s/ghc/nofib/$x/Makefile"; done; echo 'module NofibUtils where' > "$s/ghc/nofib/nofib-common/NofibUtils.hs"
printf 'module Data.Map where\nsmall :: Int -> Int\nsmall x = x - 1\n' > "$p/Data/Map.hs"
cat > "$p/Main.hs" <<'H'
module Main where
import qualified Data.Map as M

class Sides a where sides :: a -> Int
data Square = Square Int
instance Sides Square where { sides (Square (-1)) = 0; sides (Square n) = n }
data Line = Line
instance Sides Line where sides Line = 1

class Size a where size :: a -> Int
data Text = Text String
instance Size Text where size (Text s) = length (words s)
instance Size Line where size Line = 2

plain, ofModule :: Int -> Int
plain x = x + 1
ofModule x = M.small x + 1

ofMethod, given :: Square -> Int
ofMethod s = sides s + 1
given s = more s

more :: Sides a => a -> Int
more x = sides x + 1

twice, times :: Size a => a -> Int
twice x = size x + size x
times x = if size x > 9 then 0 else times x

ofInstance, ofItself :: Text -> Int
ofInstance t = twice t
ofItself t = times t

ofLine :: Line -> Int
ofLine l = twice l + more l

main :: IO ()
main = print (plain 1)
H
export GHC_TREE="$s/ghc" MADE="$s/made"; cd "$kit" && python3 loop/survey.py > "$s/out" 2>&1 || { tail -5 "$s/out"; exit 1; }
for f in plain ofLine ofModule ofMethod given ofInstance ofItself; do echo "$f: $(python3 loop/survey.py function small $f | sed -n 's/^   //p' | tr '\n' ' ')"; done
printf 'p\tMain:f\tfunction\ttype|a class|`$c<|>\t\tloop|M`$c<|>\n' | "$s/made/survey/tool" | sed -n 's/^\(| [`a].*<.*\)$/with a bar in its name: \1/p'; rm -rf "$s"
