{-# LANGUAGE ExtendedDefaultRules #-}
-- The worked examples of GHC.Internal.Unicode of GHC's library, taken out of its documentation by a script, each as a binding; (c) The University of Glasgow and others, under the license in LICENSES/ghc-internal.txt.
module Manual_Unicode_1 where

import qualified Prelude as P__
import Prelude
import GHC.Internal.Unicode


t_70 :: [P__.Int]  -- Bool
t_70 = P__.map P__.fromEnum (P__.show (
    (
      UppercaseLetter == UppercaseLetter
      )
  ))

t_72 :: [P__.Int]  -- Bool
t_72 = P__.map P__.fromEnum (P__.show (
    (
      UppercaseLetter == LowercaseLetter
      )
  ))

t_77 :: [P__.Int]  -- Bool
t_77 = P__.map P__.fromEnum (P__.show (
    (
      NonSpacingMark <= MathSymbol
      )
  ))

t_82 :: [P__.Int]  -- [GeneralCategory]
t_82 = P__.map P__.fromEnum (P__.show (
    (
      enumFromTo ModifierLetter SpacingCombiningMark
      )
  ))

t_87 :: [P__.Int]  -- GeneralCategory
t_87 = P__.map P__.fromEnum (P__.show (
    (
      read "DashPunctuation" :: GeneralCategory
      )
  ))

t_89 :: [P__.Int]  -- GeneralCategory
t_89 = P__.map P__.fromEnum (P__.show (
    (
      read "17" :: GeneralCategory
      )
  ))

t_94 :: [P__.Int]  -- String
t_94 = P__.map P__.fromEnum (P__.show (
    (
      show EnclosingMark
      )
  ))

t_99 :: [P__.Int]  -- GeneralCategory
t_99 = P__.map P__.fromEnum (P__.show (
    (
      minBound :: GeneralCategory
      )
  ))

t_101 :: [P__.Int]  -- GeneralCategory
t_101 = P__.map P__.fromEnum (P__.show (
    (
      maxBound :: GeneralCategory
      )
  ))

t_160 :: [P__.Int]  -- GeneralCategory
t_160 = P__.map P__.fromEnum (P__.show (
    (
      generalCategory 'a'
      )
  ))

t_162 :: [P__.Int]  -- GeneralCategory
t_162 = P__.map P__.fromEnum (P__.show (
    (
      generalCategory 'A'
      )
  ))

t_164 :: [P__.Int]  -- GeneralCategory
t_164 = P__.map P__.fromEnum (P__.show (
    (
      generalCategory '0'
      )
  ))

t_166 :: [P__.Int]  -- GeneralCategory
t_166 = P__.map P__.fromEnum (P__.show (
    (
      generalCategory '%'
      )
  ))

t_168 :: [P__.Int]  -- GeneralCategory
t_168 = P__.map P__.fromEnum (P__.show (
    (
      generalCategory '♥'
      )
  ))

t_170 :: [P__.Int]  -- GeneralCategory
t_170 = P__.map P__.fromEnum (P__.show (
    (
      generalCategory '\31'
      )
  ))

t_172 :: [P__.Int]  -- GeneralCategory
t_172 = P__.map P__.fromEnum (P__.show (
    (
      generalCategory ' '
      )
  ))

t_414 :: [P__.Int]  -- Bool
t_414 = P__.map P__.fromEnum (P__.show (
    (
      isPunctuation 'a'
      )
  ))

t_416 :: [P__.Int]  -- Bool
t_416 = P__.map P__.fromEnum (P__.show (
    (
      isPunctuation '7'
      )
  ))

t_418 :: [P__.Int]  -- Bool
t_418 = P__.map P__.fromEnum (P__.show (
    (
      isPunctuation '♥'
      )
  ))

t_420 :: [P__.Int]  -- Bool
t_420 = P__.map P__.fromEnum (P__.show (
    (
      isPunctuation '"'
      )
  ))

t_422 :: [P__.Int]  -- Bool
t_422 = P__.map P__.fromEnum (P__.show (
    (
      isPunctuation '?'
      )
  ))

t_424 :: [P__.Int]  -- Bool
t_424 = P__.map P__.fromEnum (P__.show (
    (
      isPunctuation '—'
      )
  ))

t_458 :: [P__.Int]  -- Bool
t_458 = P__.map P__.fromEnum (P__.show (
    (
      isSymbol 'a'
      )
  ))

t_460 :: [P__.Int]  -- Bool
t_460 = P__.map P__.fromEnum (P__.show (
    (
      isSymbol '6'
      )
  ))

t_462 :: [P__.Int]  -- Bool
t_462 = P__.map P__.fromEnum (P__.show (
    (
      isSymbol '='
      )
  ))

t_468 :: [P__.Int]  -- Bool
t_468 = P__.map P__.fromEnum (P__.show (
    (
      isSymbol '+'
      )
  ))

t_470 :: [P__.Int]  -- Bool
t_470 = P__.map P__.fromEnum (P__.show (
    (
      isSymbol '-'
      )
  ))

