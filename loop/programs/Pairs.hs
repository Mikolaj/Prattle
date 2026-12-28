-- | Pairs of a plain and a fast function that give the same result for every
-- list of `Integer`: the plain one says what is to be computed, and the fast
-- one takes fewer steps. At a type with a largest number the two of a pair
-- may differ, since they leave its range at different places.
module Pairs where

import Data.List (inits, sort, tails)

-- ---- runs and places in a list

-- | The largest sum of a run, including the empty one: over all runs, and in
-- one pass.
runPlain, runFast :: [Integer] -> Integer
runPlain xs = maximum [sum run | rest <- tails xs, run <- inits rest]
runFast = go 0 0
  where
    go top _ [] = top
    go top here (x : xs) = let h = max 0 (here + x) in go (max top h) h xs

-- | The largest product of a run, including the empty one. The fast one also
-- keeps the least product, since a negative number swaps the two.
productPlain, productFast :: [Integer] -> Integer
productPlain xs = maximum (1 : [product run | rest <- tails xs, run <- inits rest])
productFast = go 1 1 1
  where
    go top _ _ [] = top
    go top hi lo (x : xs) = let { a = hi * x; b = lo * x; h = max x (max a b); l = min x (min a b) } in go (max top h) h l xs

-- | The sum without the first and the last number: directly, and as a
-- difference of two prefix sums.
rangePlain, rangeFast :: [Integer] -> Integer
rangePlain xs = sum (drop 1 (take (length xs - 1) xs))
rangeFast xs = let { ps = scanl (+) 0 xs; n = length xs } in if n < 2 then 0 else ps !! (n - 1) - ps !! 1

-- | The number of places, including both ends, where the sum on the left is
-- smaller than the sum on the right.
balancePlain, balanceFast :: [Integer] -> Integer
balancePlain xs = fromIntegral (length [() | k <- [0 .. length xs], sum (take k xs) < sum (drop k xs)])
balanceFast xs = go 0 (sum xs) xs 0
  where
    tick l r n = if l < r then n + 1 else n
    go l r [] n = tick l r n
    go l r (y : ys) n = go (l + y) (r - y) ys (tick l r n)

-- | The first place where the left part weighs at least as much as the right
-- one. The weights are the numbers modulo 64.
halfPlain, halfFast :: [Integer] -> Integer
halfPlain xs0 = fromIntegral (length (takeWhile (\k -> sum (take k xs) < sum (drop k xs)) [0 .. length xs]))
  where
    xs = map (`mod` 64) xs0
halfFast xs0 = go 0 0 xs
  where
    xs = map (`mod` 64) xs0
    t = sum xs
    go _ n [] = n
    go l n (y : ys) = if 2 * l >= t then n else go (l + y) (n + 1) ys

-- ---- two numbers of a list

-- | The largest profit of one purchase and a later sale: over all pairs, and
-- with the lowest price so far.
tradePlain, tradeFast :: [Integer] -> Integer
tradePlain xs = maximum (0 : [y - x | (x : rest) <- tails xs, y <- rest])
tradeFast [] = 0
tradeFast (x0 : xs0) = go x0 0 xs0
  where
    go _ top [] = top
    go low top (x : xs) = go (min low x) (max top (x - low)) xs

-- | The largest profit of any number of purchases and sales, one after another:
-- over all plans, and as the sum of the rises.
risesPlain, risesFast :: [Integer] -> Integer
risesPlain xs = go xs
  where
    go [] = 0
    go (x : r) = maximum (go r : [y - x + go (y : r') | (y : r') <- tails r, y > x])
risesFast xs = sum (zipWith (\x y -> max 0 (y - x)) xs (drop 1 xs))

-- | The least distance between two of the numbers, at most 100: over all pairs,
-- and between neighbours in the sorted list.
closestPlain, closestFast :: [Integer] -> Integer
closestPlain xs = minimum (100 : [abs (x - y) | (x : rest) <- tails xs, y <- rest])
closestFast xs = let ys = sort xs in minimum (100 : zipWith (-) (drop 1 ys) ys)

-- | The largest sum of the numbers at two different places.
twoPlain, twoFast :: [Integer] -> Integer
twoPlain xs = if length xs < 2 then 0 else maximum [x + y | (x : r) <- tails xs, y <- r]
twoFast xs = if length xs < 2 then 0 else let (a : b : _) = reverse (sort xs) in a + b

-- ---- one number computed from a list

sumPlain, sumFast :: [Integer] -> Integer
sumPlain = foldr (+) 0
sumFast = foldl (+) 0

-- | The largest absolute value: from each number, and from only the largest and
-- the least one.
sizePlain, sizeFast :: [Integer] -> Integer
sizePlain xs = maximum (0 : map abs xs)
sizeFast xs = max (maximum (0 : xs)) (negate (minimum (0 : xs)))

-- | The mean, rounded down: with the sum and the length, and in one pass.
meanPlain, meanFast :: [Integer] -> Integer
meanPlain xs = if null xs then 0 else sum xs `div` fromIntegral (length xs)
meanFast = go 0 0
  where
    go q r xs = step q r 0 xs
    step q r n [] = if n == (0 :: Int) then 0 else q + r `div` fromIntegral n
    step q r n (x : xs) = step q (r + x) (n + 1) xs

-- | Whether the mean of the rest, rounded down, is at least the first number:
-- with a division, and with a product.
reachPlain, reachFast :: [Integer] -> Integer
reachPlain (t : xs) | not (null xs) = if sum xs `div` fromIntegral (length xs) >= t then 1 else 0
reachPlain _ = 0
reachFast (t : xs) | not (null xs) = if sum xs >= t * fromIntegral (length xs) then 1 else 0
reachFast _ = 0

-- | The sum of the squared distances from the mean, times the square of the
-- length.
spreadPlain, spreadFast :: [Integer] -> Integer
spreadPlain xs = let n = fromIntegral (length xs) in sum [(n * x - sum xs) * (n * x - sum xs) | x <- xs]
spreadFast xs = let { n = fromIntegral (length xs); s = sum xs } in n * (n * sum (map (\x -> x * x) xs) - s * s)

-- | The least sum of the distances to one of the numbers: over all of them, and
-- at the middle one in the sorted list.
distancePlain, distanceFast :: [Integer] -> Integer
distancePlain xs = if null xs then 0 else minimum [sum [abs (x - m) | x <- xs] | m <- xs]
distanceFast xs = if null xs then 0 else sum [if x < m then m - x else x - m | x <- ys]
  where
    ys = sort xs
    m = ys !! (length ys `div` 2)

-- | The cheapest way over stones, one or two at a time and ending on the last
-- one: over all ways, and with the costs of the last two stones.
stonesPlain, stonesFast :: [Integer] -> Integer
stonesPlain xs = minimum (map sum (ways xs))
  where
    ways [] = [[]]
    ways [x] = [[x]]
    ways (x : y : r) = map (x :) (ways (y : r)) ++ map (y :) (ways r)
stonesFast = go 0 0 True
  where
    go _ b _ [] = b
    go a b first (x : xs) = let c = if first then x else min (a + x) (b + x) in go b c False xs

-- ---- arithmetic: the arguments come in a list, and a list of another length gives 0

-- | The middle of two numbers, rounded down.
middlePlain, middleFast :: [Integer] -> Integer
middlePlain [a, b] = (a + b) `div` 2
middlePlain _ = 0
middleFast [a, b] = a + (b - a) `div` 2
middleFast _ = 0

-- | A power: as a product, and by repeated squaring.
powerPlain, powerFast :: [Integer] -> Integer
powerPlain [b, e] = product (replicate (fromIntegral (e `mod` 8)) b)
powerPlain _ = 0
powerFast [b, e] = go 1 b (fromIntegral (e `mod` 8) :: Int)
  where
    go acc _ 0 = acc
    go acc x n = go (if odd n then acc * x else acc) (x * x) (n `div` 2)
powerFast _ = 0

-- | The order of the fractions a / b and c / d: by products, and by integer
-- parts, where the remainders are inverted and compared again.
fractionPlain, fractionFast :: [Integer] -> Integer
fractionPlain [a, b, c, d] | b > 0 && d > 0 = signOf (compare (a * d) (c * b))
fractionPlain _ = 0
fractionFast [a, b, c, d] | b > 0 && d > 0 = signOf (cmp a b c d)
  where
    cmp p q r s = compare x y <> (if m == 0 || n == 0 then compare (signum m) (signum n) else cmp s n q m)
      where
        (x, m) = p `divMod` q
        (y, n) = r `divMod` s
fractionFast _ = 0

signOf :: Num a => Ordering -> a
signOf LT = -1
signOf EQ = 0
signOf GT = 1

-- | 1 + 2 + .. + n, with n below 16.
trianglePlain, triangleFast :: [Integer] -> Integer
trianglePlain [x] = sum [1 .. x `mod` 16]
trianglePlain _ = 0
triangleFast [x] = let n = x `mod` 16 in n * (n + 1) `div` 2
triangleFast _ = 0

-- | The number of ways to choose k of n things: by the rows of Pascal's
-- triangle, and with a division in each step.
choosePlain, chooseFast :: [Integer] -> Integer
choosePlain [n0, k0] = if k > n then 0 else row !! k
  where
    n = fromIntegral (n0 `mod` 11) :: Int
    k = fromIntegral (k0 `mod` 11) :: Int
    row = iterate (\r -> zipWith (+) (0 : r) (r ++ [0])) [1] !! n
choosePlain _ = 0
chooseFast [n0, k0] = if k > n then 0 else foldl (\c i -> c * (n - k + i) `div` i) 1 [1 .. k]
  where
    n = n0 `mod` 11
    k = k0 `mod` 11
chooseFast _ = 0

-- | The least common multiple: as the first multiple of one that the other
-- divides, and by the greatest common divisor.
multiplePlain, multipleFast :: [Integer] -> Integer
multiplePlain [a0, b0] = head [m | m <- iterate (+ a) a, m `mod` b == 0]
  where
    a = a0 `mod` 12 + 1
    b = b0 `mod` 12 + 1
multiplePlain _ = 0
multipleFast [a0, b0] = a * b `div` g a b
  where
    a = a0 `mod` 12 + 1
    b = b0 `mod` 12 + 1
    g x y = if y == 0 then x else g y (x `mod` y)
multipleFast _ = 0

-- ---- two of the pairs over any `Integral`

runPlainAny, runFastAny :: Integral a => [a] -> a
runPlainAny xs = maximum [sum run | rest <- tails xs, run <- inits rest]
runFastAny = go 0 0
  where
    go top _ [] = top
    go top here (x : xs) = let h = max 0 (here + x) in go (max top h) h xs

fractionPlainAny, fractionFastAny :: Integral a => [a] -> a
fractionPlainAny [a, b, c, d] | b > 0 && d > 0 = signOf (compare (a * d) (c * b))
fractionPlainAny _ = 0
fractionFastAny [a, b, c, d] | b > 0 && d > 0 = signOf (cmp a b c d)
  where
    cmp p q r s = compare x y <> (if m == 0 || n == 0 then compare (signum m) (signum n) else cmp s n q m)
      where
        (x, m) = p `divMod` q
        (y, n) = r `divMod` s
fractionFastAny _ = 0
