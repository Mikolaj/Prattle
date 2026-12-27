{-# LANGUAGE GHCForeignImportPrim, MagicHash, UnliftedFFITypes #-}
-- | A call of code that is not Haskell, in a program that links: it has to be
-- refused, and must never throw, since GHC's program has a value there. A
-- call of C takes the state token, which has no meaning here, so a program
-- with one is refused because of that token, whatever is printed for the
-- call. A call with the convention `prim` takes none, and only the printer
-- can refuse it.
module Calls where

import GHC.Exts (Any, Int (..), Int#, isTrue#, (>#))

-- what the linker has to refuse, and with which messages: test.py reads these
-- lines
-- refused t_call: Calls:size: refused by the plugin: "PrintCore: no form for the foreign call

foreign import prim "stg_closureSizzezh" size :: Any -> Int#

-- | Never evaluated: `size` returns the size of its closure in memory.
nothing :: Any
nothing = nothing

t_beside, t_call :: [Int]
t_beside = [5]
t_call = [if isTrue# (size nothing ># 0#) then 1 else 0]
