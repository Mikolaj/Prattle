{-# LANGUAGE ExtendedDefaultRules #-}
-- The worked examples of Data.Foldable of GHC's library, taken out of its documentation by a script, each as a binding; (c) The University of Glasgow and others, under the license in LICENSES/ghc-internal.txt.
module Manual_Data_Foldable where

import qualified Prelude as P__
import Prelude
import qualified Data.List as List
import Data.Foldable


t_146 :: [P__.Int]  -- Integer
t_146 = P__.map P__.fromEnum (P__.show (
    (
      foldl' (+) 0 [1..100]
      )
  ))

t_148 :: [P__.Int]  -- Bool
t_148 = P__.map P__.fromEnum (P__.show (
    (
      foldr (&&) True (List.repeat False)
      )
  ))

t_412 :: [P__.Int]  -- [Integer]
t_412 = P__.map P__.fromEnum (P__.show (
  let
    myconcat = foldr (\x z -> foldr (:) z x) []
  in
    (
      List.take 15 $ myconcat $ List.map (\i -> [0..i]) [0..]
      )
  ))

