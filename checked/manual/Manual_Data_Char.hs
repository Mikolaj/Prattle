{-# LANGUAGE ExtendedDefaultRules #-}
-- The worked examples of Data.Char of GHC's library, taken out of its documentation by a script, each as a binding; (c) The University of Glasgow and others, under the license in LICENSES/ghc-internal.txt.
module Manual_Data_Char where

import qualified Prelude as P__
import Prelude
import Data.Char


t_77 :: [P__.Int]  -- [Int]
t_77 = P__.map P__.fromEnum (P__.show (
    (
      map digitToInt ['0'..'9']
      )
  ))

t_83 :: [P__.Int]  -- [Int]
t_83 = P__.map P__.fromEnum (P__.show (
    (
      map digitToInt ['a'..'f']
      )
  ))

t_85 :: [P__.Int]  -- [Int]
t_85 = P__.map P__.fromEnum (P__.show (
    (
      map digitToInt ['A'..'F']
      )
  ))

t_90 :: [P__.Int]  -- Int
t_90 = P__.map P__.fromEnum (P__.show (
    (
      digitToInt 'G'
      )
  ))

t_92 :: [P__.Int]  -- Int
t_92 = P__.map P__.fromEnum (P__.show (
    (
      digitToInt '♥'
      )
  ))

t_131 :: [P__.Int]  -- Bool
t_131 = P__.map P__.fromEnum (P__.show (
    (
      isLetter 'a'
      )
  ))

t_133 :: [P__.Int]  -- Bool
t_133 = P__.map P__.fromEnum (P__.show (
    (
      isLetter 'A'
      )
  ))

t_135 :: [P__.Int]  -- Bool
t_135 = P__.map P__.fromEnum (P__.show (
    (
      isLetter 'λ'
      )
  ))

t_137 :: [P__.Int]  -- Bool
t_137 = P__.map P__.fromEnum (P__.show (
    (
      isLetter '0'
      )
  ))

t_139 :: [P__.Int]  -- Bool
t_139 = P__.map P__.fromEnum (P__.show (
    (
      isLetter '%'
      )
  ))

t_141 :: [P__.Int]  -- Bool
t_141 = P__.map P__.fromEnum (P__.show (
    (
      isLetter '♥'
      )
  ))

t_143 :: [P__.Int]  -- Bool
t_143 = P__.map P__.fromEnum (P__.show (
    (
      isLetter '\31'
      )
  ))

t_151 :: [P__.Int]  -- Bool
t_151 = P__.map P__.fromEnum (P__.show (
  let
        chars = [(chr 0)..]
  in
  let
        letters = map isLetter chars
  in
  let
        alphas = map isAlpha chars
  in
    (
      letters == alphas
      )
  ))

t_182 :: [P__.Int]  -- Bool
t_182 = P__.map P__.fromEnum (P__.show (
    (
      isMark 'a'
      )
  ))

t_184 :: [P__.Int]  -- Bool
t_184 = P__.map P__.fromEnum (P__.show (
    (
      isMark '0'
      )
  ))

t_190 :: [P__.Int]  -- [Bool]
t_190 = P__.map P__.fromEnum (P__.show (
    (
      map isMark "ò"
      )
  ))

t_195 :: [P__.Int]  -- Bool
t_195 = P__.map P__.fromEnum (P__.show (
    (
      isMark '✓'
      )
  ))

t_224 :: [P__.Int]  -- Bool
t_224 = P__.map P__.fromEnum (P__.show (
    (
      isNumber 'a'
      )
  ))

t_226 :: [P__.Int]  -- Bool
t_226 = P__.map P__.fromEnum (P__.show (
    (
      isNumber '%'
      )
  ))

t_228 :: [P__.Int]  -- Bool
t_228 = P__.map P__.fromEnum (P__.show (
    (
      isNumber '3'
      )
  ))

t_233 :: [P__.Int]  -- Bool
t_233 = P__.map P__.fromEnum (P__.show (
    (
      and $ map isNumber ['0'..'9']
      )
  ))

t_238 :: [P__.Int]  -- Bool
t_238 = P__.map P__.fromEnum (P__.show (
    (
      isNumber 'Ⅸ'
      )
  ))

t_266 :: [P__.Int]  -- Bool
t_266 = P__.map P__.fromEnum (P__.show (
    (
      isSeparator 'a'
      )
  ))

t_268 :: [P__.Int]  -- Bool
t_268 = P__.map P__.fromEnum (P__.show (
    (
      isSeparator '6'
      )
  ))

t_270 :: [P__.Int]  -- Bool
t_270 = P__.map P__.fromEnum (P__.show (
    (
      isSeparator ' '
      )
  ))

t_276 :: [P__.Int]  -- Bool
t_276 = P__.map P__.fromEnum (P__.show (
    (
      isSeparator '\n'
      )
  ))

t_278 :: [P__.Int]  -- Bool
t_278 = P__.map P__.fromEnum (P__.show (
    (
      isSeparator '\t'
      )
  ))

t_283 :: [P__.Int]  -- Bool
t_283 = P__.map P__.fromEnum (P__.show (
    (
      isSeparator '\160'
      )
  ))

