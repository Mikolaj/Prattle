-- Programs that depend on laziness: each of the lists `fibs`, `sieved` and
-- `primes` is infinite and is evaluated once under GHC, and `fibs` and `primes`
-- refer to themselves.
module Lazy where

import Data.List (genericIndex)
import Numeric.Natural (Natural)

-- | Every number of the list is the sum of two earlier ones.
fibs :: [Natural]
fibs = 0 : 1 : zipWith (+) fibs (tail fibs)

fib :: Natural -> Natural
fib n = genericIndex fibs n

-- | The sieve in its shortest form: each prime filters what comes after it.
sieved :: [Natural]
sieved = sieve [2 ..]
  where
    sieve :: [Natural] -> [Natural]
    sieve [] = []
    sieve (p : xs) = p : sieve (filter (\x -> x `mod` p /= 0) xs)

prime :: Natural -> Natural
prime n = genericIndex sieved n

-- | The real sieve of Eratosthenes, after Richard Bird: the multiples of the
-- primes are crossed out, and these primes come from the list that is being
-- built.
primes :: [Natural]
primes = 2 : minus [3 ..] (crossed primes)

crossed :: [Natural] -> [Natural]
crossed [] = []
crossed (p : ps) = p * p : merge (map (p *) [p + 1 ..]) (crossed ps)

minus :: [Natural] -> [Natural] -> [Natural]
minus (x : xs) (y : ys)
  | x < y = x : minus xs (y : ys)
  | x == y = minus xs ys
  | otherwise = minus (x : xs) ys
minus xs _ = xs

merge :: [Natural] -> [Natural] -> [Natural]
merge (x : xs) (y : ys)
  | x < y = x : merge xs (y : ys)
  | x == y = x : merge xs ys
  | otherwise = y : merge (x : xs) ys
merge [] ys = ys
merge xs [] = xs

crossedPrime :: Natural -> Natural
crossedPrime n = genericIndex primes n
