{-# LANGUAGE ExtendedDefaultRules #-}
-- The worked examples of GHC.Internal.Float of GHC's library, taken out of its documentation by a script, each as a binding; (c) The University of Glasgow and others, under the license in LICENSES/ghc-internal.txt.
module Manual_Float where

import qualified Prelude as P__
import Prelude
import GHC.Internal.Float


t_395 :: [P__.Int]  -- Bool
t_395 = P__.map P__.fromEnum (P__.show (
    (
      (0.1 + 0.1 :: Float) + 0.5 == 0.1 + (0.1 + 0.5)
      )
  ))

t_397 :: [P__.Int]  -- Bool
t_397 = P__.map P__.fromEnum (P__.show (
    (
      (0.1 + 0.2 :: Float) * 0.9 == 0.1 * 0.9 + 0.2 * 0.9
      )
  ))

t_399 :: [P__.Int]  -- Bool
t_399 = P__.map P__.fromEnum (P__.show (
    (
      (0.1 * 0.1 :: Float) * 0.9 == 0.1 * (0.1 * 0.9)
      )
  ))

t_435 :: [P__.Int]  -- Rational
t_435 = P__.map P__.fromEnum (P__.show (
    (
      toRational (1/0 :: Float)
      )
  ))

t_437 :: [P__.Int]  -- Rational
t_437 = P__.map P__.fromEnum (P__.show (
    (
      toRational (0/0 :: Float)
      )
  ))

t_457 :: [P__.Int]  -- Bool
t_457 = P__.map P__.fromEnum (P__.show (
    (
      0 == (-0 :: Float)
      )
  ))

t_459 :: [P__.Int]  -- Bool
t_459 = P__.map P__.fromEnum (P__.show (
    (
      recip 0 == recip (-0 :: Float)
      )
  ))

t_461 :: [P__.Int]  -- [Float]
t_461 = P__.map P__.fromEnum (P__.show (
    (
      map (/ 0) [-1, 0, 1 :: Float]
      )
  ))

t_463 :: [P__.Int]  -- [Float]
t_463 = P__.map P__.fromEnum (P__.show (
    (
      map (* 0) $ map (/ 0) [-1, 0, 1 :: Float]
      )
  ))

t_491 :: [P__.Int]  -- [Int]
t_491 = P__.map P__.fromEnum (P__.show (
    (
      [ f x | f <- [round, floor, ceiling], x <- [-1/0, 0/0, 1/0 :: Float] ] :: [Int]
      )
  ))

t_493 :: [P__.Int]  -- [(Int, Float)]
t_493 = P__.map P__.fromEnum (P__.show (
    (
      map properFraction [-1/0, 0/0, 1/0] :: [(Int, Float)]
      )
  ))

t_649 :: [P__.Int]  -- Bool
t_649 = P__.map P__.fromEnum (P__.show (
    (
      (0.1 + 0.1) + 0.4 == 0.1 + (0.1 + 0.4)
      )
  ))

t_651 :: [P__.Int]  -- Bool
t_651 = P__.map P__.fromEnum (P__.show (
    (
      (0.1 + 0.2) * 0.3 == 0.1 * 0.3 + 0.2 * 0.3
      )
  ))

t_653 :: [P__.Int]  -- Bool
t_653 = P__.map P__.fromEnum (P__.show (
    (
      (0.1 * 0.1) * 0.3 == 0.1 * (0.1 * 0.3)
      )
  ))

t_691 :: [P__.Int]  -- Rational
t_691 = P__.map P__.fromEnum (P__.show (
    (
      toRational (1/0)
      )
  ))

t_693 :: [P__.Int]  -- Rational
t_693 = P__.map P__.fromEnum (P__.show (
    (
      toRational (0/0)
      )
  ))

t_713 :: [P__.Int]  -- Bool
t_713 = P__.map P__.fromEnum (P__.show (
    (
      0 == (-0 :: Double)
      )
  ))

t_715 :: [P__.Int]  -- Bool
t_715 = P__.map P__.fromEnum (P__.show (
    (
      recip 0 == recip (-0 :: Double)
      )
  ))

t_717 :: [P__.Int]  -- [Double]
t_717 = P__.map P__.fromEnum (P__.show (
    (
      map (/ 0) [-1, 0, 1]
      )
  ))

t_719 :: [P__.Int]  -- [Double]
t_719 = P__.map P__.fromEnum (P__.show (
    (
      map (* 0) $ map (/ 0) [-1, 0, 1]
      )
  ))

t_780 :: [P__.Int]  -- [Int]
t_780 = P__.map P__.fromEnum (P__.show (
    (
      [ f x | f <- [round, floor, ceiling], x <- [-1/0, 0/0, 1/0] ] :: [Int]
      )
  ))

t_782 :: [P__.Int]  -- [(Int, Double)]
t_782 = P__.map P__.fromEnum (P__.show (
    (
      map properFraction [-1/0, 0/0, 1/0] :: [(Int, Double)]
      )
  ))

t_962 :: [P__.Int]  -- [Float]
t_962 = P__.map P__.fromEnum (P__.show (
    (
      [0..1.5 :: Float]
      )
  ))

t_981 :: [P__.Int]  -- [Double]
t_981 = P__.map P__.fromEnum (P__.show (
    (
      [0..1.5]
      )
  ))

t_1712 :: [P__.Int]  -- Int
t_1712 = P__.map P__.fromEnum (P__.show (
    (
      clamp (-10) 5
      )
  ))

