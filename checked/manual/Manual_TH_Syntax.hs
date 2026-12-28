{-# LANGUAGE ExtendedDefaultRules #-}
-- The worked examples of GHC.Internal.TH.Syntax of GHC's library, taken out of its documentation by a script, each as a binding; (c) The University of Glasgow and others, under the license in LICENSES/ghc-internal.txt.
module Manual_TH_Syntax where

import qualified Prelude as P__
import Prelude
import GHC.Internal.TH.Syntax


t_1179 :: [P__.Int]  -- String
t_1179 = P__.map P__.fromEnum (P__.show (
    (
      nameBase (mkName "foo")
      )
  ))

t_1181 :: [P__.Int]  -- String
t_1181 = P__.map P__.fromEnum (P__.show (
    (
      nameBase (mkName "Module.foo")
      )
  ))

t_1192 :: [P__.Int]  -- Maybe String
t_1192 = P__.map P__.fromEnum (P__.show (
    (
      nameModule (mkName "foo")
      )
  ))

t_1194 :: [P__.Int]  -- Maybe String
t_1194 = P__.map P__.fromEnum (P__.show (
    (
      nameModule (mkName "Module.foo")
      )
  ))

t_1207 :: [P__.Int]  -- Maybe String
t_1207 = P__.map P__.fromEnum (P__.show (
    (
      namePackage (mkName "foo")
      )
  ))

t_1209 :: [P__.Int]  -- Maybe String
t_1209 = P__.map P__.fromEnum (P__.show (
    (
      namePackage (mkName "Module.foo")
      )
  ))

t_1223 :: [P__.Int]  -- Maybe NameSpace
t_1223 = P__.map P__.fromEnum (P__.show (
    (
      nameSpace (mkName "id")
      )
  ))

