{-# LANGUAGE ExtendedDefaultRules #-}
-- The worked examples of GHC.Internal.Data.OldList of GHC's library, taken out of its documentation by a script, each as a binding; (c) The University of Glasgow and others, under the license in LICENSES/ghc-internal.txt.
module Manual_Data_OldList_3 where

import qualified Prelude as P__
import Prelude
import GHC.Internal.Data.OldList


t_241 :: [P__.Int]  -- [Integer]
t_241 = P__.map P__.fromEnum (P__.show (
    (
      take 1 (dropWhileEnd (< 0) (1 : undefined))
      )
  ))

t_244 :: [P__.Int]  -- [Integer]
t_244 = P__.map P__.fromEnum (P__.show (
    (
      take 1 (reverse $ dropWhile (< 0) $ reverse (1 : undefined))
      )
  ))

t_249 :: [P__.Int]  -- Integer
t_249 = P__.map P__.fromEnum (P__.show (
    (
      last (dropWhileEnd (< 0) [undefined, 1])
      )
  ))

t_252 :: [P__.Int]  -- Integer
t_252 = P__.map P__.fromEnum (P__.show (
    (
      last (reverse $ dropWhile (< 0) $ reverse [undefined, 1])
      )
  ))

t_262 :: [P__.Int]  -- [Integer]
t_262 = P__.map P__.fromEnum (P__.show (
    (
      dropWhileEnd (> 10) [1..20]
      )
  ))

t_275 :: [P__.Int]  -- Maybe [Char]
t_275 = P__.map P__.fromEnum (P__.show (
    (
      stripPrefix "foo" "foobar"
      )
  ))

t_278 :: [P__.Int]  -- Maybe [Char]
t_278 = P__.map P__.fromEnum (P__.show (
    (
      stripPrefix "foo" "foo"
      )
  ))

t_281 :: [P__.Int]  -- Maybe [Char]
t_281 = P__.map P__.fromEnum (P__.show (
    (
      stripPrefix "foo" "barfoo"
      )
  ))

t_284 :: [P__.Int]  -- Maybe [Char]
t_284 = P__.map P__.fromEnum (P__.show (
    (
      stripPrefix "foo" "barfoobaz"
      )
  ))

t_299 :: [P__.Int]  -- Maybe Int
t_299 = P__.map P__.fromEnum (P__.show (
    (
      elemIndex 4 [0..]
      )
  ))

t_302 :: [P__.Int]  -- Maybe Int
t_302 = P__.map P__.fromEnum (P__.show (
    (
      elemIndex 'o' "haskell"
      )
  ))

endless_305 :: [P__.Int]  -- Maybe Int
endless_305 = [P__.length (P__.show (
    (
      elemIndex 0 [1..]
      )
  ))]

t_315 :: [P__.Int]  -- [Int]
t_315 = P__.map P__.fromEnum (P__.show (
    (
      elemIndices 'o' "Hello World"
      )
  ))

t_318 :: [P__.Int]  -- [Int]
t_318 = P__.map P__.fromEnum (P__.show (
    (
      elemIndices 1 [1, 2, 3, 1, 2, 3]
      )
  ))

t_330 :: [P__.Int]  -- Maybe Integer
t_330 = P__.map P__.fromEnum (P__.show (
    (
      find (> 4) [1..]
      )
  ))

t_333 :: [P__.Int]  -- Maybe Integer
t_333 = P__.map P__.fromEnum (P__.show (
    (
      find (< 0) [1..10]
      )
  ))

t_351 :: [P__.Int]  -- Maybe Int
t_351 = P__.map P__.fromEnum (P__.show (
    (
      findIndex odd [0, 2, 4, 6]
      )
  ))

t_354 :: [P__.Int]  -- Maybe Int
t_354 = P__.map P__.fromEnum (P__.show (
    (
      findIndex even [1..]
      )
  ))

endless_357 :: [P__.Int]  -- Maybe Int
endless_357 = [P__.length (P__.show (
    (
      findIndex odd [0, 2 ..]
      )
  ))]

t_387 :: [P__.Int]  -- Bool
t_387 = P__.map P__.fromEnum (P__.show (
    (
      "Hello" `isPrefixOf` "Hello World!"
      )
  ))

t_390 :: [P__.Int]  -- Bool
t_390 = P__.map P__.fromEnum (P__.show (
    (
      "Hello" `isPrefixOf` "Wello Horld!"
      )
  ))

t_396 :: [P__.Int]  -- Bool
t_396 = P__.map P__.fromEnum (P__.show (
    (
      [0..] `isPrefixOf` [1..]
      )
  ))

t_399 :: [P__.Int]  -- Bool
t_399 = P__.map P__.fromEnum (P__.show (
    (
      [0..] `isPrefixOf` [0..99]
      )
  ))

t_402 :: [P__.Int]  -- Bool
t_402 = P__.map P__.fromEnum (P__.show (
    (
      [0..99] `isPrefixOf` [0..]
      )
  ))

endless_405 :: [P__.Int]  -- Bool
endless_405 = [P__.length (P__.show (
    (
      [0..] `isPrefixOf` [0..]
      )
  ))]

t_410 :: [P__.Int]  -- Bool
t_410 = P__.map P__.fromEnum (P__.show (
    (
      isPrefixOf [] undefined
      )
  ))

t_423 :: [P__.Int]  -- Bool
t_423 = P__.map P__.fromEnum (P__.show (
    (
      "ld!" `isSuffixOf` "Hello World!"
      )
  ))

t_426 :: [P__.Int]  -- Bool
t_426 = P__.map P__.fromEnum (P__.show (
    (
      "World" `isSuffixOf` "Hello World!"
      )
  ))

t_431 :: [P__.Int]  -- Bool
t_431 = P__.map P__.fromEnum (P__.show (
    (
      [0..] `isSuffixOf` [0..99]
      )
  ))

endless_434 :: [P__.Int]  -- Bool
endless_434 = [P__.length (P__.show (
    (
      [0..99] `isSuffixOf` [0..]
      )
  ))]

t_478 :: [P__.Int]  -- Bool
t_478 = P__.map P__.fromEnum (P__.show (
    (
      isInfixOf "Haskell" "I really like Haskell."
      )
  ))

t_481 :: [P__.Int]  -- Bool
t_481 = P__.map P__.fromEnum (P__.show (
    (
      isInfixOf "Ial" "I really like Haskell."
      )
  ))

t_487 :: [P__.Int]  -- Bool
t_487 = P__.map P__.fromEnum (P__.show (
    (
      [20..50] `isInfixOf` [0..]
      )
  ))

t_490 :: [P__.Int]  -- Bool
t_490 = P__.map P__.fromEnum (P__.show (
    (
      [0..] `isInfixOf` [20..50]
      )
  ))

endless_493 :: [P__.Int]  -- Bool
endless_493 = [P__.length (P__.show (
    (
      [0..] `isInfixOf` [0..]
      )
  ))]

t_516 :: [P__.Int]  -- [Integer]
t_516 = P__.map P__.fromEnum (P__.show (
    (
      nub [1,2,3,4,3,2,1,2,4,3,5]
      )
  ))

t_519 :: [P__.Int]  -- [Char]
t_519 = P__.map P__.fromEnum (P__.show (
    (
      nub "hello, world!"
      )
  ))

t_530 :: [P__.Int]  -- [Integer]
t_530 = P__.map P__.fromEnum (P__.show (
    (
      nubBy (\x y -> mod x 3 == mod y 3) [1,2,4,5,6]
      )
  ))

t_533 :: [P__.Int]  -- [Integer]
t_533 = P__.map P__.fromEnum (P__.show (
    (
      nubBy (/=) [2, 7, 1, 8, 2, 8, 1, 8, 2, 8]
      )
  ))

