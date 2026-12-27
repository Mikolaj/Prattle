#!/bin/sh
# usage: checked/updates.sh ; changes GHC's files in a copy, one at a time, and
# shows what `make.sh` says about each change.
#
# The copy is a folder under MADE with links to GHC's tree and with the changed
# file, and it is removed at the end. The changed modules are printed again, and
# the others are taken from MADE/library.
#
# The exit status is 1 if a change is not noticed as it should be, or can no
# longer be made because the text of the file is different.
kit=$(cd "$(dirname "$0")/.." && pwd); made=$(cd "${MADE:-$kit/made}" && pwd); G=$(realpath "${GHC_TREE:-$kit/../ghc}"); u=$made/update; bad=0
# makes a copy of GHC's tree, in which these files are copies and all others are
# links
fresh() {
  rm -rf "$u"; mkdir -p "$u/made" "$u/ghc"; for x in tools primitives.core plugin hi; do ln -s "$made/$x" "$u/made/$x"; done; cp -r "$made/library" "$u/made/library"; mkdir -p "$u/made/stamps"; cp "$made"/stamps/* "$u/made/stamps/"; rm "$u/made/stamps/check" "$u/made/stamps/primitives"
  overlay "$G" "$u/ghc" "$@"; [ -e "$u/ghc/revision" ] || echo "a copy of $G for updates.sh" > "$u/ghc/revision"
}
# FROM TO FILE...: makes links, but real folders on the path to each FILE, which
# is copied
overlay() {
  from=$1; to=$2; shift 2
  ls -A "$from" | grep -v '^\.git$' | while read -r x; do ln -s "$from/$x" "$to/$x"; done
  for f in "$@"; do
    p=; for part in $(dirname "$f" | tr / ' '); do
      if [ -L "$to$p/$part" ]; then rm "$to$p/$part"; mkdir "$to$p/$part"; ls -A "$from$p/$part" | while read -r x; do ln -s "$from$p/$part/$x" "$to$p/$part/$x"; done; fi; p=$p/$part
    done; rm "$to/$f"; cp "$from/$f" "$to/$f"
  done
}
change() { sed -i "$2" "$u/ghc/$1"; ! cmp -s "$u/ghc/$1" "$G/$1" || { echo "NOT PLANTED: $1"; bad=1; }; }
print() { MADE=$u/made GHC_TREE=$u/ghc "${PRINT:-$kit/trusted/print.sh}" "$u/made/library" "$@"; }
# EXPECTED is a pattern. The word `CONDITIONAL: ` of a planted change is
# altered, since the test program would take it for a condition of this test
show() { cut -c1-260 "$u/said" | head -7 | sed 's/CONDITIONAL: /CONDITIONAL, /'; grep -q "$1" "$u/said" || { echo "NOT NOTICED: no line with $1"; bad=1; }; }
# WHAT EXPECTED STEP... ; make.sh has to stop, except after a notice or where
# nothing has changed
say() {
  echo "--- $1"; expected=$2; shift 2; MADE=$u/made GHC_TREE=$u/ghc "$kit/make.sh" "$@" > "$u/all" 2>&1; code=$?; grep -v '^fatal\|^==\|^  *[0-9]* s$' "$u/all" > "$u/said"; show "$expected"
  case $expected in ^notice* | operations*) [ $code = 0 ];; *) [ $code != 0 ];; esac || { echo "NOT AS IT SHOULD BE: make.sh ended with $code"; bad=1; }; }
# up to 9.12 these two are in separate packages (trusted/PrintNames.hs)
S=libraries/ghc-internal/src/GHC/Internal; C=$S/Classes.hs; I=$S/Bignum/Integer.hs; [ -f "$G/$C" ] || { C=libraries/ghc-prim/GHC/Classes.hs; I=libraries/ghc-bignum/src/GHC/Num/Integer.hs; }
T=compiler/GHC/Builtin/primops.txt.pp

# a notice that the last `make.sh check` gave is there without a change too:
# over 9.12.5 what five of the texts rest on has not been read
fresh; say "no change" "operations with a meaning" primitives check; grep '^notice: ' "$made/check.out" > "$u/before"; ! grep '^notice: ' "$u/said" | grep -vxFf "$u/before" || { echo "NOT AS IT SHOULD BE: a new notice, and nothing has changed"; bad=1; }
fresh $C; change $C 's/`quotInt#` y#) -# hard#$/`quotInt#` y#) +# hard#/'; print GHC.Internal.Classes; say "a cut with another text" "^STOP: .*divInt#: the original has changed" check
fresh $I; change $I 's/^integerMul !_       (IS 0#)  = IS 0#/integerMul !_       (IS 0#)  = IS 1#/'; print GHC.Internal.Bignum.Integer; say "a cut whose original has a form that the printer refuses" "^STOP: .*integerMul: the original has changed" check
fresh $I; change $I 's/^integerCheck# (IS *_) = 1#/integerCheck# (IS _) = 0#/'; print GHC.Internal.Bignum.Integer; say "the invariant of Integer" "^STOP: .*integerCheck#: the original has changed" check
fresh; sed -i '/^`integerSignum = /d' "$u/made/library/GHC.Internal.Bignum.Integer.core"; say "a cut whose original is gone (its line taken out of the print)" "^STOP: .*GHC has no longer" check
fresh; echo '`unpackCString# = raise' >> "$u/made/library/GHC.Internal.Types.core"; say "a cut whose name is in two modules that became one" "^STOP: .*unpackCString#: the original has changed" check
fresh; echo '`plusBytes = raise' >> "$u/made/library/GHC.Internal.Types.core"; say "the same for something that a cut depends on" "^notice: .*GHC.Internal.Types:plusBytes" check
fresh $T; change $T '/"quotRemWord8#"/s/(# Word8#, Word8# #)/(# Word#, Word8# #)/'; say "an operation with another type" "^quotRemWord8#: the scheme quotRem does not fit" primitives
fresh $T; change $T 's/First member of result is the sum truncated/Second member of result is the sum truncated/'; say "another order of results, said in the description" "^STOP: overflow add: the original has changed" primitives check
fresh compiler/GHC/StgToCmm/Prim.hs; change compiler/GHC/StgToCmm/Prim.hs 's/^  IntQuotRemOp -> .*/  IntQuotRemOp -> reverse $ \\args -> flip opCallishHandledLater args $/'; say "another branch in the code generator" "^notice: quotRem: .*quotRemInt#" primitives check; show "^CONDITIONAL: .*[:;] quotRem; "
fresh compiler/GHC/StgToCmm/Prim.hs; change compiler/GHC/StgToCmm/Prim.hs '/^  Word64QuotOp$/,/^  Word64RemOp$/s/MO_U_Quot W64/MO_S_Quot W64/'; say "one whose arrows follow guards" "^notice: quot: .*quotWord64#" primitives check
fresh compiler/GHC/StgToCmm/Prim.hs; change compiler/GHC/StgToCmm/Prim.hs 's/^  Word64RemOp$/  Word64RestOp/'; say "a branch that is gone" "^STOP: rem: GHC has no longer remWord64# in the code generator" primitives check
fresh; echo GHC.Internal.Base:++ >> "$u/made/library/wired-in"; mkdir -p "$u/made/programs"; cp -r "$made/programs/chess" "$u/made/programs/"
echo "--- a name that becomes built in"; MADE=$u/made "$kit/trusted/link.sh" "$u/made/programs/chess" Move showMoves > "$u/said" 2>&1; show "GHC.Internal.Base:++: built into GHC"
fresh; mkdir "$u/trusted"; ln -s "$kit/checked" "$u/checked"; sed 's/-fno-omit-interface-pragmas -funbox-small-strict-fields//' "$kit/trusted/print.sh" > "$u/trusted/print.sh"; chmod +x "$u/trusted/print.sh"; PRINT=$u/trusted/print.sh print GHC.Internal.Fingerprint.Type GHC.Internal.Stack.Types; say "other flags than GHC's build" "^STOP: print.sh gives these constructors other fields" check; show "^GHC.Internal.Fingerprint.Type:Fingerprint"
# the text of the printer without the fault is in the folder already, and must
# not be mistaken for the output of this printer
fresh; mkdir "$u/kit"; cp -r "$kit/trusted" "$kit/checked" "$u/kit/"; sed -i 's/ = name$/& ++ "s"/' "$u/kit/trusted/PrintNames.hs"; ! cmp -s "$u/kit/trusted/PrintNames.hs" "$kit/trusted/PrintNames.hs" || { echo "NOT PLANTED: PrintNames.hs"; bad=1; }
rm "$u/made/plugin"; MADE=$u/made "$u/kit/checked/plugin.sh" "$u/made/plugin"; echo "--- a module that is printed under another name"; print GHC.Internal.Maybe > "$u/said" 2>&1; show "^GHC.Internal.Maybe failed: it is printed under another name"
rm -rf "$u"; exit $bad
