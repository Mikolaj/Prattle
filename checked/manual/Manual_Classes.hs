{-# LANGUAGE ExtendedDefaultRules #-}
-- The worked examples of GHC.Internal.Classes of GHC's library, taken out of its documentation by a script, each as a binding; (c) The University of Glasgow and others, under the license in LICENSES/ghc-internal.txt.
module Manual_Classes where

import qualified Prelude as P__
import Prelude
import GHC.Internal.Classes


t_307 :: [P__.Int]  -- Bool
t_307 = P__.map P__.fromEnum (P__.show (
    (
      0/0 == (0/0 :: Float)
      )
  ))

t_312 :: [P__.Int]  -- Bool
t_312 = P__.map P__.fromEnum (P__.show (
    (
      0 == (-0 :: Float)
      )
  ))

t_314 :: [P__.Int]  -- Bool
t_314 = P__.map P__.fromEnum (P__.show (
    (
      recip 0 == recip (-0 :: Float)
      )
  ))

t_327 :: [P__.Int]  -- Bool
t_327 = P__.map P__.fromEnum (P__.show (
    (
      0/0 == (0/0 :: Double)
      )
  ))

t_332 :: [P__.Int]  -- Bool
t_332 = P__.map P__.fromEnum (P__.show (
    (
      0 == (-0 :: Double)
      )
  ))

t_334 :: [P__.Int]  -- Bool
t_334 = P__.map P__.fromEnum (P__.show (
    (
      recip 0 == recip (-0 :: Double)
      )
  ))

