{-# LANGUAGE ExtendedDefaultRules #-}
-- The worked examples of GHC.Internal.Data.Monoid of GHC's library, taken out of its documentation by a script, each as a binding; (c) The University of Glasgow and others, under the license in LICENSES/ghc-internal.txt.
module Manual_Data_Monoid_1 where

import qualified Prelude as P__
import Prelude
import Data.Int
import GHC.Internal.Data.Monoid


t_141 :: [P__.Int]  -- First String
t_141 = P__.map P__.fromEnum (P__.show (
    (
      First (Just "hello") <> First Nothing <> First (Just "world")
      )
  ))

t_144 :: [P__.Int]  -- First a
t_144 = P__.map P__.fromEnum (P__.show (
    (
      First Nothing <> mempty
      )
  ))

t_183 :: [P__.Int]  -- Last String
t_183 = P__.map P__.fromEnum (P__.show (
    (
      Last (Just "hello") <> Last Nothing <> Last (Just "world")
      )
  ))

t_186 :: [P__.Int]  -- Last a
t_186 = P__.map P__.fromEnum (P__.show (
    (
      Last Nothing <> mempty
      )
  ))

t_215 :: [P__.Int]  -- Ap Maybe [Integer]
t_215 = P__.map P__.fromEnum (P__.show (
    (
      Ap (Just [1, 2, 3]) <> Ap Nothing
      )
  ))

t_218 :: [P__.Int]  -- Ap [] (Sum Integer)
t_218 = P__.map P__.fromEnum (P__.show (
    (
      Ap [Sum 10, Sum 20] <> Ap [Sum 1, Sum 2]
      )
  ))

t_258 :: [P__.Int]  -- Ap [] Integer
t_258 = P__.map P__.fromEnum (P__.show (
    (
      Ap [10,20] + Ap [1,2]
      )
  ))

t_260 :: [P__.Int]  -- Ap [] Integer
t_260 = P__.map P__.fromEnum (P__.show (
    (
      Ap [1,2] + Ap [10,20]
      )
  ))

t_265 :: [P__.Int]  -- Ap [] Integer
t_265 = P__.map P__.fromEnum (P__.show (
    (
      Ap [] + negate (Ap [])
      )
  ))

t_267 :: [P__.Int]  -- Ap [] Int
t_267 = P__.map P__.fromEnum (P__.show (
    (
      fromInteger 0 :: Ap [] Int
      )
  ))

t_272 :: [P__.Int]  -- Ap [] Integer
t_272 = P__.map P__.fromEnum (P__.show (
    (
      Ap [1,2] * (3 + 4)
      )
  ))

t_274 :: [P__.Int]  -- Ap [] Integer
t_274 = P__.map P__.fromEnum (P__.show (
    (
      (Ap [1,2] * 3) + (Ap [1,2] * 4)
      )
  ))

