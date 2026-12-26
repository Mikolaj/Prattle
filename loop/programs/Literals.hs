{-# LANGUAGE GHC2024 #-}
-- | A `case` on a literal, at an unknown number: the clause then has one branch
-- for each literal. `checked/tests/Literals.hs` has the same at known values.
module Literals where

import Data.Int (Int8)
import Data.Word (Word8)
import Numeric.Natural (Natural)

atNatural, atWord, atWord8, atChar, bigNatural :: Natural -> Natural
atNatural = \case { 7 -> 1; 0 -> 2; 3 -> 4; _ -> 5 }
bigNatural = \case { 18446744073709551616 -> 1; 18446744073709551615 -> 2; 0 -> 3; n -> n }
atWord n = case (fromIntegral n :: Word) of { 7 -> 1; 0 -> 2; 3 -> 4; _ -> 5 }
atWord8 n = case (fromIntegral n :: Word8) of { 7 -> 1; 0 -> 2; 255 -> 4; _ -> 5 }
atChar n = case toEnum (fromIntegral (n `mod` 200)) of { 'a' -> 1; '\0' -> 2; '\133' -> 4; _ -> 5 }

atInteger, bigInteger, atInt8 :: Integer -> Integer
atInteger = \case { 7 -> 1; 0 -> 2; -3 -> 4; _ -> 5 }
bigInteger = \case { 18446744073709551616 -> 1; -9223372036854775809 -> 2; -9223372036854775808 -> 3; n -> n }
atInt8 n = case (fromInteger n :: Int8) of { 7 -> 1; 0 -> 2; -128 -> 4; _ -> 5 }

atInt, belowInt :: Int -> Int
atInt = \case { 7 -> 1; 0 -> 2; 3 -> 4; _ -> 5 }
belowInt = \case { -3 -> 1; 0 -> 2; _ -> 5 }

-- | Two columns: the second literal is compared only where the first one
-- matches.
twoAt :: Int -> Natural -> Natural
twoAt 0 5 = 1
twoAt 1 _ = 2
twoAt 0 0 = 3
twoAt _ 5 = 4
twoAt _ n = n

-- | A list of a known shape, matched against literals.
listAt :: Natural -> Natural -> Natural
listAt a b = case [a, b] of { [0, 1] -> 1; [2, _] -> 2; [_, 0] -> 3; _ -> 4 }

-- | A loop that stops at a literal.
countDown :: Natural -> Natural -> Natural
countDown 0 m = m
countDown n m = countDown (n - 1) (m + 2)

-- | It has the name of a function in the copy from which clause.py shows a
-- clause.
literal_eq, plusLiteral :: Int -> Int
literal_eq n = if n == 7 then 0 else n
plusLiteral n = literal_eq (n + 1) + 2
