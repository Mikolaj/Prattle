{-# LANGUAGE ExtendedDefaultRules #-}
-- The worked examples of GHC.Internal.Data.Either of GHC's library, taken out of its documentation by a script, each as a binding; (c) The University of Glasgow and others, under the license in LICENSES/ghc-internal.txt.
module Manual_Data_Either_1 where

import qualified Prelude as P__
import Prelude
import GHC.Internal.Data.Either


t_65 :: [P__.Int]  -- Either String Int
t_65 = P__.map P__.fromEnum (P__.show (
  let
        s = Left "foo" :: Either String Int
  in
    (
      s
      )
  ))

t_68 :: [P__.Int]  -- Either String Int
t_68 = P__.map P__.fromEnum (P__.show (
  let
        s = Left "foo" :: Either String Int
  in
  let
        n = Right 3 :: Either String Int
  in
    (
      n
      )
  ))

t_80 :: [P__.Int]  -- Either String Int
t_80 = P__.map P__.fromEnum (P__.show (
  let
        s = Left "foo" :: Either String Int
  in
  let
        n = Right 3 :: Either String Int
  in
  let
        s = Left "foo" :: Either String Int
  in
  let
        n = Right 3 :: Either String Int
  in
    (
      fmap (*2) s
      )
  ))

t_82 :: [P__.Int]  -- Either String Int
t_82 = P__.map P__.fromEnum (P__.show (
  let
        s = Left "foo" :: Either String Int
  in
  let
        n = Right 3 :: Either String Int
  in
  let
        s = Left "foo" :: Either String Int
  in
  let
        n = Right 3 :: Either String Int
  in
    (
      fmap (*2) n
      )
  ))

t_174 :: [P__.Int]  -- Int
t_174 = P__.map P__.fromEnum (P__.show (
  let
        s = Left "foo" :: Either String Int
  in
  let
        n = Right 3 :: Either String Int
  in
    (
      either length (*2) s
      )
  ))

t_176 :: [P__.Int]  -- Int
t_176 = P__.map P__.fromEnum (P__.show (
  let
        s = Left "foo" :: Either String Int
  in
  let
        n = Right 3 :: Either String Int
  in
    (
      either length (*2) n
      )
  ))

t_192 :: [P__.Int]  -- [String]
t_192 = P__.map P__.fromEnum (P__.show (
  let
        list = [ Left "foo", Right 3, Left "bar", Right 7, Left "baz" ]
  in
    (
      lefts list
      )
  ))

t_207 :: [P__.Int]  -- [Integer]
t_207 = P__.map P__.fromEnum (P__.show (
  let
        list = [ Left "foo", Right 3, Left "bar", Right 7, Left "baz" ]
  in
    (
      rights list
      )
  ))

t_224 :: [P__.Int]  -- ([String], [Integer])
t_224 = P__.map P__.fromEnum (P__.show (
  let
        list = [ Left "foo", Right 3, Left "bar", Right 7, Left "baz" ]
  in
    (
      partitionEithers list
      )
  ))

t_231 :: [P__.Int]  -- Bool
t_231 = P__.map P__.fromEnum (P__.show (
  let
        list = [ Left "foo", Right 3, Left "bar", Right 7, Left "baz" ]
  in
  let
        list = [ Left "foo", Right 3, Left "bar", Right 7, Left "baz" ]
  in
    (
      partitionEithers list == (lefts list, rights list)
      )
  ))

t_248 :: [P__.Int]  -- Bool
t_248 = P__.map P__.fromEnum (P__.show (
    (
      isLeft (Left "foo")
      )
  ))

t_250 :: [P__.Int]  -- Bool
t_250 = P__.map P__.fromEnum (P__.show (
    (
      isLeft (Right 3)
      )
  ))

t_280 :: [P__.Int]  -- Bool
t_280 = P__.map P__.fromEnum (P__.show (
    (
      isRight (Left "foo")
      )
  ))

t_282 :: [P__.Int]  -- Bool
t_282 = P__.map P__.fromEnum (P__.show (
    (
      isRight (Right 3)
      )
  ))

t_311 :: [P__.Int]  -- Integer
t_311 = P__.map P__.fromEnum (P__.show (
    (
      fromLeft 1 (Left 3)
      )
  ))

t_313 :: [P__.Int]  -- Integer
t_313 = P__.map P__.fromEnum (P__.show (
    (
      fromLeft 1 (Right "foo")
      )
  ))

t_328 :: [P__.Int]  -- Integer
t_328 = P__.map P__.fromEnum (P__.show (
    (
      fromRight 1 (Right 3)
      )
  ))

t_330 :: [P__.Int]  -- Integer
t_330 = P__.map P__.fromEnum (P__.show (
    (
      fromRight 1 (Left "foo")
      )
  ))

