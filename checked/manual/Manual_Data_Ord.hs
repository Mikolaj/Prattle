{-# LANGUAGE ExtendedDefaultRules #-}
-- The worked examples of GHC.Internal.Data.Ord of GHC's library, taken out of its documentation by a script, each as a binding; (c) The University of Glasgow and others, under the license in LICENSES/ghc-internal.txt.
module Manual_Data_Ord where

import qualified Prelude as P__
import Prelude
import GHC.Internal.Data.Ord


t_62 :: [P__.Int]  -- Integer
t_62 = P__.map P__.fromEnum (P__.show (
    (
      clamp (0, 10) 2
      )
  ))

t_65 :: [P__.Int]  -- Char
t_65 = P__.map P__.fromEnum (P__.show (
    (
      clamp ('a', 'm') 'x'
      )
  ))

t_80 :: [P__.Int]  -- Ordering
t_80 = P__.map P__.fromEnum (P__.show (
    (
      compare True False
      )
  ))

t_83 :: [P__.Int]  -- Ordering
t_83 = P__.map P__.fromEnum (P__.show (
    (
      compare (Down True) (Down False)
      )
  ))

t_90 :: [P__.Int]  -- Int
t_90 = P__.map P__.fromEnum (P__.show (
    (
      minBound :: Int
      )
  ))

t_93 :: [P__.Int]  -- Down Int
t_93 = P__.map P__.fromEnum (P__.show (
    (
      minBound :: Down Int
      )
  ))

