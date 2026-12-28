{-# LANGUAGE ExtendedDefaultRules #-}
-- The worked examples of GHC.Internal.Text.Read of GHC's library, taken out of its documentation by a script, each as a binding; (c) The University of Glasgow and others, under the license in LICENSES/ghc-internal.txt.
module Manual_Text_Read where

import qualified Prelude as P__
import Prelude
import GHC.Internal.Text.Read


t_68 :: [P__.Int]  -- Either String Int
t_68 = P__.map P__.fromEnum (P__.show (
    (
      readEither "123" :: Either String Int
      )
  ))

t_71 :: [P__.Int]  -- Either String Int
t_71 = P__.map P__.fromEnum (P__.show (
    (
      readEither "hello" :: Either String Int
      )
  ))

t_90 :: [P__.Int]  -- Maybe Int
t_90 = P__.map P__.fromEnum (P__.show (
    (
      readMaybe "123" :: Maybe Int
      )
  ))

t_93 :: [P__.Int]  -- Maybe Int
t_93 = P__.map P__.fromEnum (P__.show (
    (
      readMaybe "hello" :: Maybe Int
      )
  ))

t_107 :: [P__.Int]  -- Int
t_107 = P__.map P__.fromEnum (P__.show (
    (
      read "123" :: Int
      )
  ))

t_110 :: [P__.Int]  -- Int
t_110 = P__.map P__.fromEnum (P__.show (
    (
      read "hello" :: Int
      )
  ))

