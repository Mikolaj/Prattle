{-# LANGUAGE MagicHash #-}
-- | A value that is matched and then used again: GHC's simple optimiser
-- replaces it by the variable of the `case`, `wild`. All such variables that
-- no pass has renamed are the same variable for GHC, so the printer must not
-- have one of its own that is equal to it: until 2026-12-25 it had one, and
-- `after` gave 4004 on the machine.
module Wild where

import Data.Bits (clearBit, shiftL)
import GHC.Exts (Int (..), Int#, Word#, isTrue#, eqWord#, plusWord#, (+#), (==#), (*#))
import GHC.Num.Integer (Integer (..))
import GHC.Num.Natural (Natural (..))

-- what the linker has to refuse, and with which messages: test.py reads these
-- lines
-- refused t_clear t_shift: no form for the foreign call

-- library functions with such code; the linker refuses both, since cuts.core
-- has no meaning for shifting a `Natural` or clearing one of its bits
t_shift, t_clear :: [Int]
t_shift = [fromIntegral (shiftL (0 :: Natural) 5)]
t_clear = [fromIntegral (clearBit (5 :: Natural) 100)]

-- a number that is returned from inside a pattern match
kept :: Natural -> Natural
kept v@(NS x) | isTrue# (x `eqWord#` 5##) = 1
              | otherwise = v
kept v = v

keptWhole :: Integer -> Integer
keptWhole v@(IS x) | isTrue# (x ==# 5#) = 1
                   | otherwise = v
keptWhole v = v

t_kept, t_keptWhole, t_keptBig :: [Int]
t_kept = [fromIntegral (kept 7)]
t_keptWhole = [fromIntegral (keptWhole 7)]
t_keptBig = [fromIntegral (kept (2 ^ (64 :: Int)) `div` 2 ^ (60 :: Int))]

-- the same variable beside an argument that is evaluated before the call
minus :: Int# -> Int# -> Int
minus a b = I# (10# *# a +# b)

bare :: Int# -> Int
bare 0# = 0
bare n = minus n (n +# 1#)

boxed :: Int -> Int
boxed v@(I# x) = second v (x +# 1#)

second :: Int -> Int# -> Int
second v y = v + 100 * I# y

letted :: Int# -> Int
letted 0# = 0
letted n = let !y = n +# 1# in minus n y

t_bare, t_boxed, t_letted :: [Int]
t_bare = [bare 3#]
t_boxed = [boxed 3]
t_letted = [letted 3#]

-- both are a number for the machine, so a wrong one is not noticed: 3004 is
-- 4004 there, a value that GHC does not give
both :: Natural -> Word# -> Natural
both v w = v * 1000 + NS w

after :: Natural -> Natural
after v@(NS x) = both v (x `plusWord#` 1##)
after v = v

t_after :: [Int]
t_after = [fromIntegral (after 3)]
