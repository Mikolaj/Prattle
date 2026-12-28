-- | Small functions that were traced by hand while Prattle was designed: each
-- is a case that a wrong reading of GHC's Core gets wrong.
module Paper where

import Data.Maybe (fromMaybe)
import Data.Word (Word64, Word8)
import Numeric.Natural (Natural)

-- | It terminates because a remainder is smaller than the divisor.
gcd' :: Natural -> Natural -> Natural
gcd' a b = if b == 0 then a else gcd' b (a `rem` b)

-- | A default that throws where the key is absent, and is not evaluated where
-- the key is there.
look :: Natural -> [(Natural, Natural)] -> Natural
look k m = fromMaybe (error "absent") (lookup k m)

-- ---- loops with accumulators

-- | A sum that wraps around at 2 ^ 64.
summed :: [Word64] -> Word64
summed = go 0
  where
    go !acc [] = acc
    go !acc (x : xs) = go (acc + x) xs

added :: Natural -> Natural -> Natural
added acc n = if n == 0 then acc else added (acc + n) (n - 1)

fibs :: Natural -> Natural
fibs = go 0 1
  where
    go :: Natural -> Natural -> Natural -> Natural
    go a b i = if i == 0 then a else go b (a + b) (i - 1)

-- | Two arguments that are swapped.
exchanged :: Natural -> Natural -> Natural -> Natural
exchanged a b n = if n == 0 then a else exchanged b a (n - 1)

-- | A function that gets longer in each iteration, and its use.
longer :: Natural -> Natural
longer n = go n (\r -> r)
  where
    go :: Natural -> (Natural -> Natural) -> Natural
    go 0 k = k 0
    go m k = go (m - 1) (\r -> k (r + 1))

-- ---- alternatives

data Colour = Red | Green | Blue

-- | The inner `case` has no alternative for the constructor that the outer one
-- excludes.
inner :: Colour -> Natural
inner x = case x of
  Red -> 1
  _ -> 1 + (case x of { Green -> 2; Blue -> 3 })

-- | Clauses whose order matters, with a constructor in each of two columns.
ordered :: Maybe Natural -> Bool -> Natural
ordered Nothing True = 1
ordered (Just _) _ = 2
ordered Nothing False = 0

-- ---- a `let` whose right side throws on a path that does not use it

late :: Natural -> Natural
late n
  | n == 0 = 0
  | otherwise = q + 1
  where
    q = 100 `div` n

lateHere :: Natural -> Natural -> Natural
lateHere x y = let q = x `quot` y in case y of { 0 -> 0; _ -> q }

lateInside :: Natural -> [Natural] -> [Natural]
lateInside m xs = let q = 100 `div` m in map (\x -> if m == 0 then x else x + q) xs

lateHead :: [Natural] -> Natural
lateHead xs = let y = head xs in case xs of { [] -> 7; _ -> y + y }

lateBoth :: Integer -> Integer -> Integer
lateBoth a b = let { n = a * 2; d = b - 1 } in if d == 0 then 0 else n `quot` d

-- | Two recursive calls in a `let`, of which one is used.
one :: [Natural] -> Natural
one [] = 0
one (x : xs)
  | x > 0 = a
  | otherwise = b
  where
    a = one xs
    b = 1 + one xs

-- ---- nested loops of the library

squares, evenOnes :: Natural -> Natural
squares n = sum (map (\x -> x * x) [1 .. n])
evenOnes n = fromIntegral (length (filter even [1 .. n]))

-- | A local loop that is passed to `map`.
stairs :: [Natural] -> [Natural]
stairs xs = map go xs
  where
    go x = if x == 0 then 0 else x + go (x - 1)

-- | The number of words in a list of bytes, with a flag that says whether the
-- loop is inside one.
wordsIn :: [Word8] -> Int
wordsIn s = go False 0 s
  where
    go :: Bool -> Int -> [Word8] -> Int
    go _ n [] = n
    go inWord n (c : cs)
      | c == 32 || c == 10 = go False n cs
      | inWord = go True n cs
      | otherwise = go True (n + 1) cs

tabs :: Natural -> [Natural]
tabs n = cut n (repeat 9)
  where
    cut :: Natural -> [Natural] -> [Natural]
    cut _ [] = []
    cut m (x : xs) = if m == 0 then [] else x : cut (m - 1) xs
