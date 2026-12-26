{-# LANGUAGE GHC2024 #-}
-- | Hints for `every`: from a place to a value, mixed as by a random generator
-- but the same in each run. Small values are frequent, and so are the least
-- and greatest values of `Int`. It is not guaranteed that every value has a
-- place, and these hints are not part of a claim.
module Tries where

import Data.Bits (shiftR, xor)
import Data.Word (Word64)
import Numeric.Natural (Natural)

type Tries a = Natural -> Maybe a

-- | The k-th number of the n-th stream (splitmix64).
mix :: Word64 -> Natural -> Natural
mix n k = fromIntegral (z2 `xor` (z2 `shiftR` 31))
  where
    z0 = (fromIntegral k + 1) * 0x9e3779b97f4a7c15 + n * 0xd1342543de82ef95
    z1 = (z0 `xor` (z0 `shiftR` 30)) * 0xbf58476d1ce4e5b9
    z2 = (z1 `xor` (z1 `shiftR` 27)) * 0x94d049bb133111eb

pick :: [(Natural, Natural -> a)] -> Natural -> a
pick ways k = go (mix 1 k `mod` sum (map fst ways)) ways
  where
    go n ((m, f) : rest) = if n < m then f (mix 2 k) else go (n - m) rest
    go _ [] = error "pick"

naturals :: Tries Natural
naturals = Just . pick [(6, (`mod` 4)), (6, (`mod` 12)), (1, (`mod` 1000)), (1, id)]

-- | Below 256, like a `Word8` in AnTT.
bytes :: Tries Natural
bytes = Just . pick [(6, (`mod` 4)), (2, (`mod` 256)), (1, \k -> 255 - k `mod` 3)]

integers :: Tries Integer
integers = Just . pick [(8, \k -> toInteger (k `mod` 13) - 3), (1, \k -> toInteger (k `mod` 2001) - 1000), (1, \k -> 2 ^ (63 :: Int) - 2 + toInteger (k `mod` 5)), (1, \k -> 1 - 2 ^ (63 :: Int) - toInteger (k `mod` 5))]

ints :: Tries Int
ints = Just . pick [(12, \k -> fromIntegral (k `mod` 11) - 1), (1, \k -> fromIntegral (k `mod` 2001) - 1000), (1, \k -> maxBound - fromIntegral (k `mod` 3)), (1, \k -> minBound + fromIntegral (k `mod` 3))]

among :: [a] -> Tries a
among [] _ = Nothing
among xs k = Just (xs !! fromIntegral (mix 3 k `mod` fromIntegral (length xs)))

-- | These values before the others, for a function with a case at a value that
-- the others seldom include.
firstly :: [a] -> Tries a -> Tries a
firstly xs more k = if k < n then Just (xs !! fromIntegral k) else more (k - n)
  where n = fromIntegral (length xs)

truths :: Tries Bool
truths = among [False, True]

options :: Tries a -> Tries (Maybe a)
options as k = if mix 4 k `mod` 4 == 0 then Just Nothing else Just <$> as (mix 5 k)

pairs :: Tries a -> Tries b -> Tries (a, b)
pairs as bs k = (,) <$> as (mix 6 k) <*> bs (mix 7 k)

with :: Tries (a -> b) -> Tries a -> Tries b
with fs as k = (<$>) <$> fs (mix 8 k) <*> Just (as (mix 9 k)) >>= id

lists :: Tries a -> Tries [a]
lists as k = traverse (\i -> as (mix (100 + fromIntegral i) k)) [1 .. pick [(1, const 0), (2, const 1), (6, (`mod` 5)), (2, (`mod` 12))] (mix 10 k)]

mixed :: [Tries a] -> Tries a
mixed ways k = (ways !! fromIntegral (mix 11 k `mod` fromIntegral (length ways))) (mix 12 k)

-- | Values of a recursive type, given the generators that do not use the type,
-- and those that do, which get the values one level less deep; at most ten
-- levels.
nested :: [Tries a] -> (Tries a -> [Tries a]) -> Tries a
nested flat deep = go (10 :: Int)
  where go n k = if n == 0 || mix 13 k `mod` 4 == 0 then mixed flat (mix 14 k) else mixed (deep (go (n - 1))) (mix 14 k)

-- | Functions that return an arbitrary value for each argument, and the same
-- value for the same argument.
functions :: Show a => Tries b -> Tries (a -> b)
functions bs k = const (\x -> let n = foldl (\h c -> (h * 131 + fromIntegral (fromEnum c)) `mod` 1000003) 7 (show x) in go (mix n (mix 13 k))) <$> bs 0
  where go n = maybe (go (n + 1)) id (bs n)

fewNaturals :: Tries Natural
fewNaturals = Just . (`mod` 40) . mix 14

fewIntegers :: Tries Integer
fewIntegers k = subtract 5 . toInteger <$> fewNaturals k

fewInts :: Tries Int
fewInts k = fromInteger <$> fewIntegers k

wideInts :: Tries Integer
wideInts k = toInteger <$> ints k
