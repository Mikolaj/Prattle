{-# LANGUAGE ExtendedDefaultRules, DeriveFoldable #-}
-- The worked examples of GHC.Internal.Data.Foldable of GHC's library, taken out of its documentation by a script, each as a binding; (c) The University of Glasgow and others, under the license in LICENSES/ghc-internal.txt.
module Manual_Data_Foldable_5 where

import qualified Prelude as P__
import Prelude
import GHC.Internal.Data.Monoid (Product (..), Sum (..))
import qualified Data.ByteString.Lazy as L
import qualified Data.ByteString.Builder as B
import GHC.Internal.Data.Foldable

data Tree a = Empty | Leaf a | Node (Tree a) a (Tree a) deriving (Show, Foldable)

t_168 :: [P__.Int]  -- L.ByteString
t_168 = P__.map P__.fromEnum (P__.show (
  let
        bld :: Int -> B.Builder; bld i = B.intDec i <> B.word8 0x20
  in
  let
        lbs = B.toLazyByteString $ foldMap bld [0..]
  in
    (
      L.take 64 lbs
      )
  ))

