{-# LANGUAGE ExtendedDefaultRules #-}
-- The worked examples of Data.List.NonEmpty of GHC's library, taken out of its documentation by a script, each as a binding; (c) The University of Glasgow and others, under the license in LICENSES/ghc-internal.txt.
module Manual_Data_List_NonEmpty where

import qualified Prelude as P__
import Prelude
import qualified Data.List as List
import Data.Ord (comparing)
import Data.List.NonEmpty


t_147 :: [P__.Int]  -- Ordering
t_147 = P__.map P__.fromEnum (P__.show (
    (
      compareLength ('a' :| []) 1
      )
  ))

t_149 :: [P__.Int]  -- Ordering
t_149 = P__.map P__.fromEnum (P__.show (
    (
      compareLength ('a' :| ['b']) 3
      )
  ))

t_151 :: [P__.Int]  -- Ordering
t_151 = P__.map P__.fromEnum (P__.show (
    (
      compareLength (0 :| [1..]) 100
      )
  ))

t_153 :: [P__.Int]  -- Ordering
t_153 = P__.map P__.fromEnum (P__.show (
    (
      compareLength undefined 0
      )
  ))

t_155 :: [P__.Int]  -- Ordering
t_155 = P__.map P__.fromEnum (P__.show (
    (
      compareLength ('a' :| 'b' : undefined) 1
      )
  ))

t_247 :: [P__.Int]  -- NonEmpty (Integer, String)
t_247 = P__.map P__.fromEnum (P__.show (
    (
      sortOn fst $ (2, "world") :| [(4, "!"), (1, "Hello")]
      )
  ))

t_250 :: [P__.Int]  -- NonEmpty [Char]
t_250 = P__.map P__.fromEnum (P__.show (
    (
      sortOn List.length ("jim" :| ["creed", "pam", "michael", "dwight", "kevin"])
      )
  ))

t_261 :: [P__.Int]  -- NonEmpty (Integer, Integer)
t_261 = P__.map P__.fromEnum (P__.show (
    (
      sortBy (comparing fst) $ (3, 1) :| [(2, 2), (1, 3)]
      )
  ))

t_266 :: [P__.Int]  -- NonEmpty (Integer, Integer)
t_266 = P__.map P__.fromEnum (P__.show (
    (
      (sortBy . comparing) fst $ (3, 1) :| [(2, 2), (1, 3)]
      )
  ))

t_461 :: [P__.Int]  -- [NonEmpty Char]
t_461 = P__.map P__.fromEnum (P__.show (
    (
      group "Mississippi"
      )
  ))

t_585 :: [P__.Int]  -- NonEmpty Integer
t_585 = P__.map P__.fromEnum (P__.show (
    (
      append (1 :| []) (2 :| [3])
      )
  ))

t_594 :: [P__.Int]  -- NonEmpty Integer
t_594 = P__.map P__.fromEnum (P__.show (
    (
      appendList (1 :| [2,3]) []
      )
  ))

t_597 :: [P__.Int]  -- NonEmpty Integer
t_597 = P__.map P__.fromEnum (P__.show (
    (
      appendList (1 :| [2,3]) [4,5]
      )
  ))

t_606 :: [P__.Int]  -- NonEmpty Integer
t_606 = P__.map P__.fromEnum (P__.show (
    (
      prependList [] (1 :| [2,3])
      )
  ))

t_609 :: [P__.Int]  -- NonEmpty Integer
t_609 = P__.map P__.fromEnum (P__.show (
    (
      prependList [negate 1, 0] (1 :| [2, 3])
      )
  ))

