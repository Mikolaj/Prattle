-- of: right liquidhaskell tests/benchmarks/esop2013-submission/Array.hs zeroEveryOther
-- The signature, and those definitions in this file that come from its
-- measures, are from there: BSD-3-Clause, Copyright (c) 2013-2014, Ranjit
-- Jhala, see originals/liquidhaskell/LICENSE.
-- | zeroEveryOther :: i -> n -> a -> ..: if the elements at the even places
-- below i are 0, where i is even and not negative, then so are those at the
-- even places below n in the result. The refinement of a `Vec` says where the
-- function inside may be called and what it returns there; elsewhere it stops
-- the test. The module does not claim termination (`--no-termination`), and
-- for n = 2^63 - 1 the function does not terminate.
module ZeroEveryOtherProps where

import Array
import Say

p_zeroEveryOther :: Int -> Int -> Say
p_zeroEveryOther i n = is (0 <= i && even i) ==> tested (n < 1000) (each (evens n) (\v -> is (get v (zeroEveryOther i n (V inside)) == 0)))
  where inside v = if 0 <= v && v < i && even v then 0 else error "called outside of its domain"

evens :: Int -> [Int]
evens n = takeWhile (< n) [0, 2 ..]
