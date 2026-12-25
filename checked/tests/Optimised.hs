{-# LANGUAGE MagicHash, UnboxedTuples, EmptyCase #-}
-- | Where GHC's simple optimiser rewrites, and where it, or the printer after
-- it, could lose or add an evaluation.
module Optimised where

import Data.Coerce (coerce)
import Data.Functor.Identity (Identity (..))
import Data.Void (Void)
import GHC.Exts (Int (..), Int#, oneShot, (+#))

data Strict = Strict !Int Int
data Raw = Raw Int# Int

-- | Throws, at a type whose values are never thunks.
boom :: Int -> Int#
boom n = case undefined n of I# x -> x

ignore :: Int# -> Int
ignore _ = 5

through :: (Int -> Int) -> [Int]
through f = [(\x -> f x) `seq` 1]

never :: Int -> Int
never = undefined

-- a lambda is a value, whatever it calls: it must not be eta-reduced
t_eta, t_etaTop, t_etaLet, t_oneShot, t_section, t_section2, t_coerce :: [Int]
t_eta = through undefined
t_etaTop = [(\x -> never x) `seq` 2]
t_etaLet = let h = undefined :: Int -> Int in [(\x -> h x) `seq` 3]
t_oneShot = [oneShot (undefined :: Int -> Int) `seq` 4]
t_section = [((undefined :: Int -> Int -> Int) `id` 1 `seq` 5)]
t_section2 = [((undefined :: Int) `never2`) `seq` 6, (`never2` (undefined :: Int)) `seq` 7]
t_coerce = [(coerce (undefined :: Int -> Int) :: Identity Int -> Int) `seq` 8]

never2 :: Int -> Int -> Int
never2 = undefined

-- a constructor that is matched where it is built
t_known, t_knownStrict, t_knownRaw, t_knownTuple, t_knownSeq :: [Int]
t_known = case (undefined :: Int, 4) of (_, y) -> [y]
t_knownStrict = case Strict undefined 4 of Strict _ y -> [y]
t_knownRaw = case Raw (boom 1) 4 of Raw _ y -> [y]
t_knownTuple = case (# boom 1, 4 #) of (# _, y #) -> [y]
t_knownSeq = case Strict 1 undefined of Strict x _ -> [x]

-- an argument that is not used, or used once
t_unused, t_unusedRaw, t_unusedLambda, t_unusedLet, t_strictLet, t_once, t_twice, t_letRaw :: [Int]
t_unused = (\_ -> [1]) (undefined :: Int)
t_unusedRaw = [ignore (boom 1)]
t_unusedLambda = [(\_ -> 2) (boom 2)]
t_unusedLet = let x = undefined :: Int in [3]
t_strictLet = let !_ = undefined :: Int in [4]
t_once = let x = undefined :: Int in [if null t_unused then x else 5]
t_twice = let f x = x + 1 in [f (f 6)]
t_letRaw = let !x = boom 3 +# 1# in [if null t_unused then I# x else 7]

-- a `case` without alternatives throws, also where its type has no thunks
t_empty, t_emptyRaw, t_emptyRaw2 :: [Int]
t_empty = [(case (undefined :: Void) of {} :: Int) `seq` 1]
t_emptyRaw = [ignore (case (undefined :: Void) of {})]
t_emptyRaw2 = [I# (case (undefined :: Void) of {}) `seq` 1]

t_local :: [Int]
t_local = [go 3] where go n = if n == 0 then 0 else 2 + go (n - 1 :: Int)
