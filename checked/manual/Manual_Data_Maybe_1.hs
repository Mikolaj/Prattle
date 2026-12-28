{-# LANGUAGE ExtendedDefaultRules #-}
-- The worked examples of GHC.Internal.Data.Maybe of GHC's library, taken out of its documentation by a script, each as a binding; (c) The University of Glasgow and others, under the license in LICENSES/ghc-internal.txt.
module Manual_Data_Maybe_1 where

import qualified Prelude as P__
import Prelude
import GHC.Internal.Text.Read ( readMaybe )
import GHC.Internal.Data.Maybe


t_64 :: [P__.Int]  -- Integer
t_64 = P__.map P__.fromEnum (P__.show (
    (
      maybe 0 (*2) (readMaybe "5")
      )
  ))

t_66 :: [P__.Int]  -- Integer
t_66 = P__.map P__.fromEnum (P__.show (
    (
      maybe 0 (*2) (readMaybe "")
      )
  ))

t_73 :: [P__.Int]  -- String
t_73 = P__.map P__.fromEnum (P__.show (
    (
      maybe "" show (Just 5)
      )
  ))

t_75 :: [P__.Int]  -- String
t_75 = P__.map P__.fromEnum (P__.show (
    (
      maybe "" show Nothing
      )
  ))

t_171 :: [P__.Int]  -- Integer
t_171 = P__.map P__.fromEnum (P__.show (
    (
      fromMaybe 0 (readMaybe "5")
      )
  ))

t_173 :: [P__.Int]  -- Integer
t_173 = P__.map P__.fromEnum (P__.show (
    (
      fromMaybe 0 (readMaybe "")
      )
  ))

t_196 :: [P__.Int]  -- Integer
t_196 = P__.map P__.fromEnum (P__.show (
    (
      sum $ maybeToList (readMaybe "3")
      )
  ))

t_198 :: [P__.Int]  -- Integer
t_198 = P__.map P__.fromEnum (P__.show (
    (
      sum $ maybeToList (readMaybe "")
      )
  ))

t_256 :: [P__.Int]  -- [Maybe Int]
t_256 = P__.map P__.fromEnum (P__.show (
    (
      [readMaybe x :: Maybe Int | x <- ["1", "Foo", "3"] ]
      )
  ))

t_258 :: [P__.Int]  -- [Int]
t_258 = P__.map P__.fromEnum (P__.show (
    (
      catMaybes $ [readMaybe x :: Maybe Int | x <- ["1", "Foo", "3"] ]
      )
  ))

t_277 :: [P__.Int]  -- [Int]
t_277 = P__.map P__.fromEnum (P__.show (
  let
        readMaybeInt = readMaybe :: String -> Maybe Int
  in
    (
      mapMaybe readMaybeInt ["1", "Foo", "3"]
      )
  ))

t_279 :: [P__.Int]  -- [Int]
t_279 = P__.map P__.fromEnum (P__.show (
  let
        readMaybeInt = readMaybe :: String -> Maybe Int
  in
    (
      catMaybes $ map readMaybeInt ["1", "Foo", "3"]
      )
  ))

t_284 :: [P__.Int]  -- [Integer]
t_284 = P__.map P__.fromEnum (P__.show (
  let
        readMaybeInt = readMaybe :: String -> Maybe Int
  in
    (
      mapMaybe Just [1,2,3]
      )
  ))

