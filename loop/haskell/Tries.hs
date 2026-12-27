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

below :: Natural -> [Integer] -> Tries Natural
below n near = also [fromInteger x | x <- near, 0 <= x, x < toInteger n] (Just . pick [(6, (`mod` 12)), (2, (`mod` n)), (1, \k -> n - 1 - k `mod` 3)])

-- | In one of five tries, one of these values.
also :: [a] -> Tries a -> Tries a
also xs as k = if null xs || mix 15 k `mod` 5 /= 0 then as k else Just (xs !! fromIntegral (mix 16 k `mod` fromIntegral (length xs)))

-- | Numbers that include some near the numeric literals in the source of a
-- function.
nearNaturals, nearBytes :: [Integer] -> Tries Natural
nearNaturals near = also [fromInteger x | x <- near, 0 <= x] naturals
nearBytes near = also [fromInteger x | x <- near, 0 <= x, x < 256] bytes

nearIntegers, nearWideInts :: [Integer] -> Tries Integer
nearIntegers near = also near integers
nearWideInts near k = toInteger <$> nearInts near k

nearInts :: [Integer] -> Tries Int
nearInts near = also [fromInteger x | x <- near, toInteger (minBound :: Int) <= x, x <= toInteger (maxBound :: Int)] ints

-- | Characters as numbers. First, one after the other, all characters of the
-- strings in the pool, those with numbers near the ones in the function,
-- and the edges: a function of one character is tested at all of them. GHC
-- accepts a surrogate, such as 0xD800, as a character.
chars :: [String] -> [Integer] -> Tries Natural
chars pool all_ = \k -> case drop (fromIntegral (min k 100000)) first of
  c : _ -> Just c
  [] -> Just (pick ways k)
  where
    first = known ++ near ++ edges
    near = [fromInteger x | x <- all_, 0 <= x, x < 0x110000]
    ways = [(6, oneOf known), (4, oneOf near), (2, oneOf edges), (2, (`mod` 128)), (1, (`mod` 0x110000))]
    known = foldr (\c cs -> c : filter (/= c) cs) [] (concatMap numbers pool)
    oneOf xs = if null xs then (`mod` 256) else \i -> xs !! fromIntegral (i `mod` fromIntegral (length xs))

edges :: [Natural]
edges = [0, 9, 10, 13, 32, 47, 48, 57, 58, 64, 65, 90, 91, 96, 97, 122, 123, 127, 128, 160, 233, 255, 256, 0x20AC, 0xD7FF, 0xD800, 0xDFFF, 0xFFFF, 0x10000, 0x1F600, 0x10FFFF]

numbers :: String -> [Natural]
numbers = map (fromIntegral . fromEnum)

-- | Strings as lists of such numbers: first the empty one, each edge alone and
-- each string of the pool; then these with changes, their words, lines and
-- other parts, two of them together, and a few characters.
texts :: [String] -> [Integer] -> Tries [Natural]
texts pool near = \k -> case drop (fromIntegral (min k 100000)) known of
  t : _ -> Just t
  [] -> Just (pick ways k)
  where
    draw = chars pool near
    known = [] : map (: []) edges ++ map numbers pool
    whole i = if null pool then few i else numbers (pool !! fromIntegral (i `mod` fromIntegral (length pool)))
    char i = maybe 0 id (draw (100000 + i))
    few i = [char (mix (100 + n) i) | n <- [1 .. fromIntegral (i `mod` 5)]]
    place t i = fromIntegral (i `mod` fromIntegral (length t + 1))
    ways =
      -- the first six are frequent, so that sometimes two strings of one try
      -- are the same
      [ (6, \i -> whole (i `mod` 6)), (6, whole), (1, const []), (1, few)
      , (2, \i -> let t = whole (mix 20 i) in take (place t (mix 21 i)) t)
      , (2, \i -> let t = whole (mix 20 i) in drop (place t (mix 21 i)) t)
      , (3, \i -> let t = whole (mix 20 i); (a, b) = splitAt (place t (mix 21 i)) t in reverse (takeWhile (> 32) (reverse a)) ++ takeWhile (> 32) b)
      , (1, \i -> let t = whole (mix 20 i); (a, b) = splitAt (place t (mix 21 i)) t in reverse (takeWhile (/= 10) (reverse a)) ++ takeWhile (/= 10) b)
      , (2, \i -> let t = whole (mix 20 i); (a, b) = splitAt (place t (mix 21 i)) t in a ++ char (mix 22 i) : drop 1 b)
      , (1, \i -> let t = whole (mix 20 i); (a, b) = splitAt (place t (mix 21 i)) t in a ++ char (mix 22 i) : b)
      , (2, \i -> whole (mix 20 i) ++ char (mix 22 i) : whole (mix 21 i)) ]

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

-- | In two tries out of three one side goes through its first 200 values,
-- combined with any value of the other: for strings and characters these are
-- the edges and known ones, though not all of them where there are more.
pairs :: Tries a -> Tries b -> Tries (a, b)
pairs as bs k = case k `quotRem` 3 of
  (i, 0) -> (,) <$> as (i `rem` 200) <*> bs (mix 7 k)
  (i, 1) -> (,) <$> as (mix 6 k) <*> bs (i `rem` 200)
  _ -> (,) <$> as (mix 6 k) <*> bs (mix 7 k)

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
