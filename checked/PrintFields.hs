{-# LANGUAGE CPP #-}
-- | Data for two checks of the kit that AnTT cannot make. Both files have to be
-- trusted: if a name is missing in @wired-in@, `Link.hs` does not stop at it,
-- and a theorem can be about a text that GHC does not run.
-- * @M.fields@ has a line @FIELDS MODULE:CONSTRUCTOR@ for each constructor
--   that the module M defines, as this run of GHC makes it, and for each one
--   that it uses, as in the interface file of its module. The two agree unless
--   the flags of `print.sh` differ from those of GHC's build. A field is a
--   letter: e for an equality, u for a value of an unlifted type, s for a
--   field that is evaluated, l for any other.
-- * @wired-in@ has the names of the functions that are built into GHC: their
--   source is not always what GHC runs. `Link.hs` stops at such a name if
--   there is no cut for it.
module PrintFields (printFields, wiredIn) where

import Data.List (sort)
import GHC.Core.Predicate (isCoVarType)
import GHC.Core.TyCo.Rep (scaledThing)
import GHC.Plugins
import PrintNames (printedAs)
#if __GLASGOW_HASKELL__ >= 1000
import GHC.Builtin.WiredIn.Ids (wiredInIds)
#else
import GHC.Types.Id.Make (wiredInIds)
#endif

printFields :: [TyCon] -> [CoreExpr] -> String
printFields tyCons es = unlines (sort [ fields dc ++ " " ++ global (dataConName dc) | dc <- nonDetEltsUniqSet (mkUniqSet (concatMap tyConDataCons tyCons ++ concatMap used es)) ])

fields :: DataCon -> String
fields dc = zipWith letter (dataConRepArgTys dc) (dataConRepStrictness dc) ++ "."
 where
  letter t m | isCoVarType (scaledThing t) = 'e'
             | mightBeUnliftedType (scaledThing t) = 'u'
             | isMarkedStrict m = 's'
             | otherwise = 'l'

used :: CoreExpr -> [DataCon]
used = \case
  Var v | Just dc <- isDataConId_maybe v -> [dc]
  App f a -> used f ++ used a
  Lam _ e -> used e
  Let (NonRec _ a) e -> used a ++ used e
  Let (Rec defs) e -> concatMap (used . snd) defs ++ used e
  Case e _ _ alts -> used e ++ concat [ [dc | DataAlt dc <- [c]] ++ used x | Alt c _ x <- alts ]
  Cast e _ -> used e
  Tick _ e -> used e
  _ -> []

global :: Name -> String
global n = maybe "" (\m -> printedAs m ++ ":") (nameModule_maybe n) ++ occNameString (nameOccName n)

-- | Two more names are not such ids, but GHC does not run their source
-- either. A `case` on the first is removed before machine code is generated;
-- its source is that same `case` again and does not terminate. The argument
-- of the second becomes an entry of a table, while its source throws. Both
-- have this name in every version, see PrintNames.hs.
wiredIn :: String
wiredIn = unlines (map (global . varName) wiredInIds ++ ["GHC.Internal.Unsafe.Coerce:unsafeEqualityProof", "GHC.Internal.StaticPtr.Internal:makeStatic"])
