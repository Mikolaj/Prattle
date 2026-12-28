-- | Recursion that is not on a part of the argument: on the function's result,
-- on two numbers in lexicographic order, on parts that another function
-- computes, on a value that the function builds, and twice in one iteration;
-- also functions that call each other.
module Recursions where

import Numeric.Natural (Natural)

-- | McCarthy's function: 91 up to 101.
f91 :: Natural -> Natural
f91 n = if n > 100 then n - 10 else f91 (f91 (n + 11))

ackermann :: Natural -> Natural -> Natural
ackermann m n
  | m == 0 = n + 1
  | n == 0 = ackermann (m - 1) 1
  | otherwise = ackermann (m - 1) (ackermann m (n - 1))

split :: [Natural] -> ([Natural], [Natural])
split (x : y : r) = let (a, b) = split r in (x : a, y : b)
split xs = (xs, [])

merge :: [Natural] -> [Natural] -> [Natural]
merge (x : xs) (y : ys) = if x <= y then x : merge xs (y : ys) else y : merge (x : xs) ys
merge [] ys = ys
merge xs [] = xs

msort :: [Natural] -> [Natural]
msort [] = []
msort [x] = [x]
msort xs = let (a, b) = split xs in merge (msort a) (msort b)

isPrime :: Natural -> Bool
isPrime p = p >= 2 && all (\d -> p `mod` d /= 0) [2 .. p - 1]

-- | The first divisor of n from m + 2 on, if m + 2 is at most n; otherwise a
-- number above n.
divisor :: Natural -> Natural -> Natural
divisor m n = if m >= n || n `mod` (m + 2) == 0 then m + 2 else divisor (m + 1) n

data Cmd = Push Natural | Choose Natural Arms

data Block = End | Then Cmd Block

data Arms = None | Arm Block Arms

-- | It calls itself on a block that it builds.
pushes :: Block -> Natural
pushes End = 0
pushes (Then (Push _) b) = 1 + pushes b
pushes (Then (Choose _ None) b) = pushes b
pushes (Then (Choose n (Arm a arms)) b) = if n == 0 then pushes a + pushes b else pushes (Then (Choose (n - 1) arms) b)

-- | A counting loop that calls itself twice in each iteration.
paths :: Natural -> Natural -> Natural
paths top x = if x >= top then 1 else paths top (x + 1) + paths top (x + 2)

evens, odds :: Natural -> Bool
evens n = n == 0 || odds (n - 1)
odds n = n /= 0 && evens (n - 1)

-- | Two mutually recursive local functions, without and with a variable from
-- outside.
evenHere :: Natural -> Bool
evenHere from = even' from
  where
    even' n = n == 0 || odd' (n - 1)
    odd' n = n /= 0 && even' (n - 1)

paired :: Natural -> Natural -> Natural
paired k n = one n
  where
    one i = if i == 0 then k else two (i - 1) + 1
    two i = if i == 0 then 0 else one (i - 1) * k
