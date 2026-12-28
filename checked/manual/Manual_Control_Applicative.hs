{-# LANGUAGE ExtendedDefaultRules #-}
-- The worked examples of Control.Applicative of GHC's library, taken out of its documentation by a script, each as a binding; (c) The University of Glasgow and others, under the license in LICENSES/ghc-internal.txt.
module Manual_Control_Applicative where

import qualified Prelude as P__
import Prelude
import Control.Monad.Except
import Control.Applicative


t_138 :: [P__.Int]  -- Either String Int
t_138 = P__.map P__.fromEnum (P__.show (
  let
    canFail = throwError "it failed" :: Except String Int
  in
  let
    final = return 42                :: Except String Int
  in
    (
      runExcept $ canFail *> final
      )
  ))

t_141 :: [P__.Int]  -- Either String Int
t_141 = P__.map P__.fromEnum (P__.show (
  let
    canFail = throwError "it failed" :: Except String Int
  in
  let
    final = return 42                :: Except String Int
  in
    (
      runExcept $ optional canFail *> final
      )
  ))

