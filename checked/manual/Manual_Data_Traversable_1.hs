{-# LANGUAGE ExtendedDefaultRules, ExplicitForAll #-}
-- The worked examples of Data.Traversable of GHC's library, taken out of its documentation by a script, each as a binding; (c) The University of Glasgow and others, under the license in LICENSES/ghc-internal.txt.
module Manual_Data_Traversable_1 where

import qualified Prelude as P__
import Prelude
import Data.Maybe
import Data.Either
import qualified Data.List as List
import Data.Traversable


t_191 :: [P__.Int]  -- [Integer]
t_191 = P__.map P__.fromEnum (P__.show (
  let
        incOdd n = if odd n then Just $ n + 1 else Nothing
  in
    (
      mapMaybe incOdd [1, 2, 3]
      )
  ))

t_193 :: [P__.Int]  -- Maybe [Integer]
t_193 = P__.map P__.fromEnum (P__.show (
  let
        incOdd n = if odd n then Just $ n + 1 else Nothing
  in
    (
      traverse incOdd [1, 3, 5]
      )
  ))

t_195 :: [P__.Int]  -- Maybe [Integer]
t_195 = P__.map P__.fromEnum (P__.show (
  let
        incOdd n = if odd n then Just $ n + 1 else Nothing
  in
    (
      traverse incOdd [1, 2, 3]
      )
  ))

t_215 :: [P__.Int]  -- Int
t_215 = P__.map P__.fromEnum (P__.show (
  let
        incOdd n = if odd n then Just $ n + 1 else Nothing
  in
    (
      List.length $ mapM (\n -> [1..n]) [1..6]
      )
  ))

t_217 :: [P__.Int]  -- Int
t_217 = P__.map P__.fromEnum (P__.show (
  let
        incOdd n = if odd n then Just $ n + 1 else Nothing
  in
    (
      List.product $ List.length . (\n -> [1..n]) <$> [1..6]
      )
  ))

t_226 :: [P__.Int]  -- [Maybe Integer]
t_226 = P__.map P__.fromEnum (P__.show (
  let
        incOdd n = if odd n then Just $ n + 1 else Nothing
  in
    (
      mapM (\n -> [1..n]) $ Just 3
      )
  ))

t_228 :: [P__.Int]  -- [[Integer]]
t_228 = P__.map P__.fromEnum (P__.show (
  let
        incOdd n = if odd n then Just $ n + 1 else Nothing
  in
    (
      mapM (\n -> [1..n]) [1..3]
      )
  ))

t_235 :: [P__.Int]  -- [[Integer]]
t_235 = P__.map P__.fromEnum (P__.show (
  let
        incOdd n = if odd n then Just $ n + 1 else Nothing
  in
    (
      mapM (\n -> [1..n]) $ [0..6] -- [1..0] is empty
      )
  ))

t_300 :: [P__.Int]  -- [[Integer]]
t_300 = P__.map P__.fromEnum (P__.show (
    (
      sequenceA [[0, 1, 2], [30, 40], [500]]
      )
  ))

t_316 :: [P__.Int]  -- Maybe [Integer]
t_316 = P__.map P__.fromEnum (P__.show (
    (
      sequence [Just 1,Just 2,Just 3]
      )
  ))

t_318 :: [P__.Int]  -- Maybe [Integer]
t_318 = P__.map P__.fromEnum (P__.show (
    (
      sequence [Just 1,Nothing,Just 3]
      )
  ))

t_320 :: [P__.Int]  -- Either a2 [Integer]
t_320 = P__.map P__.fromEnum (P__.show (
    (
      sequence [Right 1,Right 2,Right 3]
      )
  ))

t_322 :: [P__.Int]  -- Either String [Integer]
t_322 = P__.map P__.fromEnum (P__.show (
    (
      sequence [Right 1,Left "sorry",Right 3]
      )
  ))

t_330 :: [P__.Int]  -- [Integer]
t_330 = P__.map P__.fromEnum (P__.show (
    (
      catMaybes [Just 1,Nothing,Just 3]
      )
  ))

t_332 :: [P__.Int]  -- [Integer]
t_332 = P__.map P__.fromEnum (P__.show (
    (
      rights [Right 1,Left "sorry",Right 3]
      )
  ))

