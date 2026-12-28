{-# LANGUAGE ExtendedDefaultRules #-}
-- The worked examples of Data.Fixed of GHC's library, taken out of its documentation by a script, each as a binding; (c) The University of Glasgow and others, under the license in LICENSES/ghc-internal.txt.
module Manual_Data_Fixed where

import qualified Prelude as P__
import Prelude
import Data.Fixed


t_38 :: [P__.Int]  -- Milli
t_38 = P__.map P__.fromEnum (P__.show (
    (
      realToFrac (0.123456 :: Pico) :: Milli
      )
  ))

t_177 :: [P__.Int]  -- Milli
t_177 = P__.map P__.fromEnum (P__.show (
    (
      succ (0.000 :: Milli)
      )
  ))

t_182 :: [P__.Int]  -- Milli
t_182 = P__.map P__.fromEnum (P__.show (
    (
      pred (0.000 :: Milli)
      )
  ))

t_190 :: [P__.Int]  -- Pico
t_190 = P__.map P__.fromEnum (P__.show (
    (
      succ (0.000000000000 :: Pico)
      )
  ))

t_195 :: [P__.Int]  -- Pico
t_195 = P__.map P__.fromEnum (P__.show (
    (
      pred (0.000000000000 :: Pico)
      )
  ))

t_234 :: [P__.Int]  -- Bool
t_234 = P__.map P__.fromEnum (P__.show (
    (
      (0.2 * 0.6 :: Deci) * 0.9 == 0.2 * (0.6 * 0.9)
      )
  ))

t_237 :: [P__.Int]  -- Bool
t_237 = P__.map P__.fromEnum (P__.show (
    (
      (0.1 + 0.1 :: Deci) * 0.5 == 0.1 * 0.5 + 0.1 * 0.5
      )
  ))

t_288 :: [P__.Int]  -- String
t_288 = P__.map P__.fromEnum (P__.show (
    (
      showFixed True  (MkFixed 10000 :: Fixed E3)
      )
  ))

t_291 :: [P__.Int]  -- String
t_291 = P__.map P__.fromEnum (P__.show (
    (
      showFixed False (MkFixed 10000 :: Fixed E3)
      )
  ))

t_338 :: [P__.Int]  -- String
t_338 = P__.map P__.fromEnum (P__.show (
    (
      show (MkFixed 12345 :: Fixed E0)
      )
  ))

t_341 :: [P__.Int]  -- String
t_341 = P__.map P__.fromEnum (P__.show (
    (
      show (MkFixed 12345 :: Uni)
      )
  ))

t_357 :: [P__.Int]  -- String
t_357 = P__.map P__.fromEnum (P__.show (
    (
      show (MkFixed 12345 :: Fixed E1)
      )
  ))

t_360 :: [P__.Int]  -- String
t_360 = P__.map P__.fromEnum (P__.show (
    (
      show (MkFixed 12345 :: Deci)
      )
  ))

t_376 :: [P__.Int]  -- String
t_376 = P__.map P__.fromEnum (P__.show (
    (
      show (MkFixed 12345 :: Fixed E2)
      )
  ))

t_379 :: [P__.Int]  -- String
t_379 = P__.map P__.fromEnum (P__.show (
    (
      show (MkFixed 12345 :: Centi)
      )
  ))

t_395 :: [P__.Int]  -- String
t_395 = P__.map P__.fromEnum (P__.show (
    (
      show (MkFixed 12345 :: Fixed E3)
      )
  ))

t_398 :: [P__.Int]  -- String
t_398 = P__.map P__.fromEnum (P__.show (
    (
      show (MkFixed 12345 :: Milli)
      )
  ))

t_414 :: [P__.Int]  -- String
t_414 = P__.map P__.fromEnum (P__.show (
    (
      show (MkFixed 12345 :: Fixed E6)
      )
  ))

t_417 :: [P__.Int]  -- String
t_417 = P__.map P__.fromEnum (P__.show (
    (
      show (MkFixed 12345 :: Micro)
      )
  ))

t_433 :: [P__.Int]  -- String
t_433 = P__.map P__.fromEnum (P__.show (
    (
      show (MkFixed 12345 :: Fixed E9)
      )
  ))

t_436 :: [P__.Int]  -- String
t_436 = P__.map P__.fromEnum (P__.show (
    (
      show (MkFixed 12345 :: Nano)
      )
  ))

t_452 :: [P__.Int]  -- String
t_452 = P__.map P__.fromEnum (P__.show (
    (
      show (MkFixed 12345 :: Fixed E12)
      )
  ))

t_455 :: [P__.Int]  -- String
t_455 = P__.map P__.fromEnum (P__.show (
    (
      show (MkFixed 12345 :: Pico)
      )
  ))

