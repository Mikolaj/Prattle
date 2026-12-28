{-# LANGUAGE ExtendedDefaultRules #-}
-- The worked examples of GHC.Internal.Data.OldList of GHC's library, taken out of its documentation by a script, each as a binding; (c) The University of Glasgow and others, under the license in LICENSES/ghc-internal.txt.
module Manual_Data_OldList_7 where

import qualified Prelude as P__
import Prelude
import GHC.Internal.Data.OldList
import GHC.Internal.Data.Maybe
import GHC.Internal.Data.Bits        ( (.&.) )
import GHC.Internal.Unicode      ( isSpace )
import GHC.Internal.Data.Ord         ( comparing )
import GHC.Internal.Data.Tuple       ( fst, snd )
import GHC.Internal.Num
import GHC.Internal.Real
import GHC.Internal.List
import GHC.Internal.Base


t_257 :: [P__.Int]  -- [Char]
t_257 = P__.map P__.fromEnum (P__.show (
    (
      dropWhileEnd isSpace "foo\n"
      )
  ))

t_348 :: [P__.Int]  -- Maybe Int
t_348 = P__.map P__.fromEnum (P__.show (
    (
      findIndex isSpace "Hello World!"
      )
  ))

t_1857 :: [P__.Int]  -- [(Integer, Integer)]
t_1857 = P__.map P__.fromEnum (P__.show (
    (
      sortBy (comparing fst) [(3, 1), (2, 2), (1, 3)]
      )
  ))

t_1862 :: [P__.Int]  -- [(Integer, Integer)]
t_1862 = P__.map P__.fromEnum (P__.show (
    (
      (sortBy . comparing) fst [(3, 1), (2, 2), (1, 3)]
      )
  ))

