{-# LANGUAGE ExtendedDefaultRules #-}
-- The worked examples of GHC.Internal.Numeric of GHC's library, taken out of its documentation by a script, each as a binding; (c) The University of Glasgow and others, under the license in LICENSES/ghc-internal.txt.
module Manual_Numeric where

import qualified Prelude as P__
import Prelude
import GHC.Internal.Numeric


t_91 :: [P__.Int]  -- [(Integer, String)]
t_91 = P__.map P__.fromEnum (P__.show (
    (
      readBin "10011"
      )
  ))

t_98 :: [P__.Int]  -- [(Integer, String)]
t_98 = P__.map P__.fromEnum (P__.show (
    (
      readOct "0644"
      )
  ))

t_105 :: [P__.Int]  -- [(Integer, String)]
t_105 = P__.map P__.fromEnum (P__.show (
    (
      readDec "0644"
      )
  ))

t_113 :: [P__.Int]  -- [(Integer, String)]
t_113 = P__.map P__.fromEnum (P__.show (
    (
      readHex "deadbeef"
      )
  ))

t_243 :: [P__.Int]  -- String
t_243 = P__.map P__.fromEnum (P__.show (
    (
      showHFloat (212.21 :: Double) ""
      )
  ))

t_245 :: [P__.Int]  -- String
t_245 = P__.map P__.fromEnum (P__.show (
    (
      showHFloat (-12.76 :: Float) ""
      )
  ))

t_247 :: [P__.Int]  -- String
t_247 = P__.map P__.fromEnum (P__.show (
    (
      showHFloat (-0 :: Double) ""
      )
  ))

