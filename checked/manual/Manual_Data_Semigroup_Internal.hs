{-# LANGUAGE ExtendedDefaultRules #-}
-- The worked examples of GHC.Internal.Data.Semigroup.Internal of GHC's library, taken out of its documentation by a script, each as a binding; (c) The University of Glasgow and others, under the license in LICENSES/ghc-internal.txt.
module Manual_Data_Semigroup_Internal where

import qualified Prelude as P__
import Prelude
import GHC.Internal.Data.Semigroup.Internal


t_82 :: [P__.Int]  -- Dual String
t_82 = P__.map P__.fromEnum (P__.show (
    (
      Dual "Hello" <> Dual "World"
      )
  ))

t_85 :: [P__.Int]  -- Dual (Dual String)
t_85 = P__.map P__.fromEnum (P__.show (
    (
      Dual (Dual "Hello") <> Dual (Dual "World")
      )
  ))

t_126 :: [P__.Int]  -- [Char]
t_126 = P__.map P__.fromEnum (P__.show (
  let
        computation = Endo ("Hello, " ++) <> Endo (++ "!")
  in
    (
      appEndo computation "Haskell"
      )
  ))

t_130 :: [P__.Int]  -- Integer
t_130 = P__.map P__.fromEnum (P__.show (
  let
        computation = Endo ("Hello, " ++) <> Endo (++ "!")
  in
  let
        computation = Endo (*3) <> Endo (+1)
  in
    (
      appEndo computation 1
      )
  ))

t_192 :: [P__.Int]  -- All
t_192 = P__.map P__.fromEnum (P__.show (
    (
      mconcat (map (\x -> All (even x)) [2,4,6,7,8])
      )
  ))

t_195 :: [P__.Int]  -- All
t_195 = P__.map P__.fromEnum (P__.show (
    (
      All True <> mempty
      )
  ))

t_221 :: [P__.Int]  -- Any
t_221 = P__.map P__.fromEnum (P__.show (
    (
      Any True <> mempty <> Any False
      )
  ))

t_224 :: [P__.Int]  -- Any
t_224 = P__.map P__.fromEnum (P__.show (
    (
      mconcat (map (\x -> Any (even x)) [2,4,6,7,8])
      )
  ))

t_227 :: [P__.Int]  -- Any
t_227 = P__.map P__.fromEnum (P__.show (
    (
      Any False <> mempty
      )
  ))

t_253 :: [P__.Int]  -- Sum Integer
t_253 = P__.map P__.fromEnum (P__.show (
    (
      Sum 1 <> Sum 2 <> mempty
      )
  ))

t_256 :: [P__.Int]  -- Sum Integer
t_256 = P__.map P__.fromEnum (P__.show (
    (
      mconcat [ Sum n | n <- [3 .. 9]]
      )
  ))

t_301 :: [P__.Int]  -- Product Integer
t_301 = P__.map P__.fromEnum (P__.show (
    (
      Product 3 <> Product 4 <> mempty
      )
  ))

t_304 :: [P__.Int]  -- Product Integer
t_304 = P__.map P__.fromEnum (P__.show (
    (
      mconcat [ Product n | n <- [2 .. 10]]
      )
  ))

t_350 :: [P__.Int]  -- Alt Maybe Integer
t_350 = P__.map P__.fromEnum (P__.show (
    (
      Alt (Just 12) <> Alt (Just 24)
      )
  ))

t_353 :: [P__.Int]  -- Alt Maybe Integer
t_353 = P__.map P__.fromEnum (P__.show (
    (
      Alt Nothing <> Alt (Just 24)
      )
  ))

