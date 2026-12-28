{-# LANGUAGE ExtendedDefaultRules #-}
-- The worked examples of Data.List of GHC's library, taken out of its documentation by a script, each as a binding; (c) The University of Glasgow and others, under the license in LICENSES/ghc-internal.txt.
module Manual_Data_List where

import qualified Prelude as P__
import Prelude
import Data.List


t_207 :: [P__.Int]  -- [GHC.Internal.Base.NonEmpty Char]
t_207 = P__.map P__.fromEnum (P__.show (
    (
      inits1 "abc"
      )
  ))

t_210 :: [P__.Int]  -- [GHC.Internal.Base.NonEmpty a]
t_210 = P__.map P__.fromEnum (P__.show (
    (
      inits1 []
      )
  ))

t_215 :: [P__.Int]  -- [GHC.Internal.Base.NonEmpty Integer]
t_215 = P__.map P__.fromEnum (P__.show (
    (
      take 3 $ inits1 [1..]
      )
  ))

t_230 :: [P__.Int]  -- [GHC.Internal.Base.NonEmpty a]
t_230 = P__.map P__.fromEnum (P__.show (
    (
      tails1 undefined
      )
  ))

t_233 :: [P__.Int]  -- [GHC.Internal.Base.NonEmpty Integer]
t_233 = P__.map P__.fromEnum (P__.show (
    (
      drop 1 (tails1 [undefined, 1, 2])
      )
  ))

t_238 :: [P__.Int]  -- [GHC.Internal.Base.NonEmpty Char]
t_238 = P__.map P__.fromEnum (P__.show (
    (
      tails1 "abc"
      )
  ))

t_241 :: [P__.Int]  -- [GHC.Internal.Base.NonEmpty Integer]
t_241 = P__.map P__.fromEnum (P__.show (
    (
      tails1 [1, 2, 3]
      )
  ))

t_244 :: [P__.Int]  -- [GHC.Internal.Base.NonEmpty a]
t_244 = P__.map P__.fromEnum (P__.show (
    (
      tails1 []
      )
  ))

t_260 :: [P__.Int]  -- Ordering
t_260 = P__.map P__.fromEnum (P__.show (
    (
      compareLength [] 0
      )
  ))

t_262 :: [P__.Int]  -- Ordering
t_262 = P__.map P__.fromEnum (P__.show (
    (
      compareLength [] 1
      )
  ))

t_264 :: [P__.Int]  -- Ordering
t_264 = P__.map P__.fromEnum (P__.show (
    (
      compareLength ['a'] 1
      )
  ))

t_266 :: [P__.Int]  -- Ordering
t_266 = P__.map P__.fromEnum (P__.show (
    (
      compareLength ['a', 'b'] 1
      )
  ))

t_268 :: [P__.Int]  -- Ordering
t_268 = P__.map P__.fromEnum (P__.show (
    (
      compareLength [0..] 100
      )
  ))

t_270 :: [P__.Int]  -- Ordering
t_270 = P__.map P__.fromEnum (P__.show (
    (
      compareLength undefined (-1)
      )
  ))

t_272 :: [P__.Int]  -- Ordering
t_272 = P__.map P__.fromEnum (P__.show (
    (
      compareLength ('a' : undefined) 0
      )
  ))

