{-# LANGUAGE ExtendedDefaultRules #-}
-- The worked examples of GHC.Internal.Data.Maybe of GHC's library, taken out of its documentation by a script, each as a binding; (c) The University of Glasgow and others, under the license in LICENSES/ghc-internal.txt.
module Manual_Data_Maybe where

import qualified Prelude as P__
import Prelude
import GHC.Internal.Data.Maybe


t_53 :: [P__.Int]  -- Bool
t_53 = P__.map P__.fromEnum (P__.show (
    (
      maybe False odd (Just 3)
      )
  ))

t_56 :: [P__.Int]  -- Bool
t_56 = P__.map P__.fromEnum (P__.show (
    (
      maybe False odd Nothing
      )
  ))

t_89 :: [P__.Int]  -- Bool
t_89 = P__.map P__.fromEnum (P__.show (
    (
      isJust (Just 3)
      )
  ))

t_92 :: [P__.Int]  -- Bool
t_92 = P__.map P__.fromEnum (P__.show (
    (
      isJust (Just ())
      )
  ))

t_95 :: [P__.Int]  -- Bool
t_95 = P__.map P__.fromEnum (P__.show (
    (
      isJust Nothing
      )
  ))

t_100 :: [P__.Int]  -- Bool
t_100 = P__.map P__.fromEnum (P__.show (
    (
      isJust (Just Nothing)
      )
  ))

t_113 :: [P__.Int]  -- Bool
t_113 = P__.map P__.fromEnum (P__.show (
    (
      isNothing (Just 3)
      )
  ))

t_116 :: [P__.Int]  -- Bool
t_116 = P__.map P__.fromEnum (P__.show (
    (
      isNothing (Just ())
      )
  ))

t_119 :: [P__.Int]  -- Bool
t_119 = P__.map P__.fromEnum (P__.show (
    (
      isNothing Nothing
      )
  ))

t_124 :: [P__.Int]  -- Bool
t_124 = P__.map P__.fromEnum (P__.show (
    (
      isNothing (Just Nothing)
      )
  ))

t_138 :: [P__.Int]  -- Integer
t_138 = P__.map P__.fromEnum (P__.show (
    (
      fromJust (Just 1)
      )
  ))

t_141 :: [P__.Int]  -- Integer
t_141 = P__.map P__.fromEnum (P__.show (
    (
      2 * (fromJust (Just 10))
      )
  ))

t_144 :: [P__.Int]  -- Integer
t_144 = P__.map P__.fromEnum (P__.show (
    (
      2 * (fromJust Nothing)
      )
  ))

t_161 :: [P__.Int]  -- String
t_161 = P__.map P__.fromEnum (P__.show (
    (
      fromMaybe "" (Just "Hello, World!")
      )
  ))

t_164 :: [P__.Int]  -- String
t_164 = P__.map P__.fromEnum (P__.show (
    (
      fromMaybe "" Nothing
      )
  ))

t_186 :: [P__.Int]  -- [Integer]
t_186 = P__.map P__.fromEnum (P__.show (
    (
      maybeToList (Just 7)
      )
  ))

t_189 :: [P__.Int]  -- [a]
t_189 = P__.map P__.fromEnum (P__.show (
    (
      maybeToList Nothing
      )
  ))

t_212 :: [P__.Int]  -- Maybe a
t_212 = P__.map P__.fromEnum (P__.show (
    (
      listToMaybe []
      )
  ))

t_215 :: [P__.Int]  -- Maybe Integer
t_215 = P__.map P__.fromEnum (P__.show (
    (
      listToMaybe [9]
      )
  ))

t_218 :: [P__.Int]  -- Maybe Integer
t_218 = P__.map P__.fromEnum (P__.show (
    (
      listToMaybe [1,2,3]
      )
  ))

t_224 :: [P__.Int]  -- [Integer]
t_224 = P__.map P__.fromEnum (P__.show (
    (
      maybeToList $ listToMaybe [5]
      )
  ))

t_226 :: [P__.Int]  -- [a]
t_226 = P__.map P__.fromEnum (P__.show (
    (
      maybeToList $ listToMaybe []
      )
  ))

t_231 :: [P__.Int]  -- [Integer]
t_231 = P__.map P__.fromEnum (P__.show (
    (
      maybeToList $ listToMaybe [1,2,3]
      )
  ))

t_248 :: [P__.Int]  -- [Integer]
t_248 = P__.map P__.fromEnum (P__.show (
    (
      catMaybes [Just 1, Nothing, Just 3]
      )
  ))

