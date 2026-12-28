-- From liquidhaskell, tests/benchmarks/popl18/nople/pos/Ackermann.hs; Copyright
-- (c) 2013-2014, Ranjit Jhala, BSD-3-Clause, see LICENSES/liquidhaskell.txt and
-- THIRD-PARTY.md
module Ackermann where

{-@ reflect ack @-}
{-@ ack :: n:Nat -> x:Nat -> Nat / [n, x] @-}
ack :: Int -> Int -> Int
ack n x
  | n == 0
  = x + 2
  | x == 0
  = 2
  | otherwise
  = ack (n-1) (ack n (x-1))
