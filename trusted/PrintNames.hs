-- | The name under which the printer writes a module. This is written by hand,
-- since `Link.hs` finds a definition by this name, and the scripts find
-- a type by it: if two modules were written under one name, one would be
-- mistaken for the other.
module PrintNames (printedAs) where

import Control.Monad.Trans.Maybe (MaybeT)
import Data.IntSet (IntSet)
import Data.List (stripPrefix)
import qualified Data.Typeable as Typeable
import GHC.Plugins

-- | Up to 9.12 the lowest modules of GHC's library are in the packages
-- ghc-prim and ghc-bignum, and later in ghc-internal under other
-- names: @GHC.Types@ is then @GHC.Internal.Types@, and @GHC.Num.Natural@
-- is @GHC.Internal.Bignum.Natural@. The later names are printed for every
-- version, so the hand files and the scripts, which use the printed files,
-- have only these. `print.sh` converts such a name back to that of the
-- source, and `make.sh` stops if two modules of a library would get the same
-- name.
--
-- A module of a package that is not printed (`make.sh`) has the package in its
-- name, so that a module of the program with the same name is not mistaken for
-- it: `Link.hs` then has no module of that name, and `codes.py` no type. The
-- same holds for a module of another version of a package that is printed: it
-- has the version in its name.
printedAs :: Module -> String
printedAs m
  | package == "ghc-prim", Just rest <- stripPrefix "GHC." name = "GHC.Internal." ++ rest
  | package == "ghc-bignum", Just rest <- stripPrefix "GHC.Num." name = "GHC.Internal.Bignum." ++ rest
  | package `elem` ["main", "ghc-internal", "ghc-prim", "ghc-bignum"] || unit `elem` printed = name
  | package `elem` ["transformers", "containers"] = name ++ '@' : unit
  | otherwise = name ++ '@' : package
 where
  name = moduleNameString (moduleName m)
  unit = unitString (moduleUnit m)
  package = plain unit
  -- without its version and the hash of a build
  plain = \case { '-' : r | isVersion (takeWhile (/= '-') r) -> ""; c : r -> c : plain r; "" -> "" }
  isVersion s = s /= "" && all (`elem` "0123456789.") s
  -- for `transformers` and `containers`, the units that come with GHC, which
  -- `print.sh` prints: `plugin.sh` links the printer with them, and the
  -- representation of a type at run time has the name of its unit
  printed = [Typeable.tyConPackage (Typeable.typeRepTyCon t) | t <- [Typeable.typeRep (Typeable.Proxy @MaybeT), Typeable.typeRep (Typeable.Proxy @IntSet)]]
