-- | Functions that use an infinite list, and some that only seem to, for the
-- tool that detects them and writes their files: `checked/tests/unending.sh`.
module Unending where

-- Names that also occur in the files of the kit for infinite lists.
data OpenList = Ended | Cell Int | Said Char OpenList

data Cells = Stops | Endless Integer

instance Eq Cells where
  Stops == Stops = True
  Endless m == Endless n = m == n
  _ == _ = False

alike :: Cells -> Cells -> Bool
alike a b = a == b

firsts :: Int -> [Integer]
firsts n = take n [0 ..]

part :: Int -> OpenList -> String
part n Ended = replicate n '.'
part n (Cell m) = take (n + m) (repeat 'x')
part n (Said c rest) = c : part n rest

cut :: OpenList -> [Cells]
cut Ended = take 2 (repeat Stops)
cut (Cell _) = [Endless 3]
cut (Said _ rest) = Stops : cut rest

has :: Integer -> [(Integer, OpenList)] -> [(OpenList, Integer)]
has n xs = zip (map snd xs) [n ..]

cells :: Int -> Integer -> [Integer]
cells n said = take n (map (+ said) [0 ..])

endless :: Integer -> [Integer]
endless n = n : endless n

counts :: Int -> [Integer]
counts part = take part (endless 7)

-- Uses in a program that was not written for the kit.
inFront :: Int -> Char -> String -> String
inFront n c s = replicate n c ++ s

filledUp :: Int -> Char -> String -> String
filledUp n c s = take n (s ++ repeat c)

bars :: [Int] -> [String]
bars [] = []
bars (x : xs) = replicate x '*' : bars xs

everyOther :: [a] -> [a]
everyOther xs = [x | (x, i) <- zip xs [0 :: Integer ..], even i]

around :: Int -> [a] -> [a]
around n xs = if null xs then [] else take n (cycle xs)

-- `map` gets a finite list here.
table :: [a] -> Integer -> Maybe a
table xs k = lookup k (map (\(x, i) -> (i, x)) (zip xs [0 ..]))

-- Elements of a type that contains itself and has numbers with bounds in it.
front :: Int -> [OpenList] -> OpenList -> [(OpenList, Integer)]
front n xs x = zip (take n (xs ++ repeat x)) [1 ..]

-- A finite list beside an infinite one.
given :: ([Integer], Bool) -> Int -> [Integer]
given p n = let ones = 1 : ones in case p of
  (a, b) -> if b then a else take n ones

-- Finite lists, or lists of which nothing says that they are infinite.
oneOf :: [Integer] -> [Integer]
oneOf xs = go xs
  where
    go (x : ys) | x > 3 = ys
    go (_ : ys) = go ys
    go [] = error "none"

merged :: [Integer] -> [Integer] -> [Integer]
merged [] ys = ys
merged xs [] = xs
merged (x : xs) (y : ys)
  | x <= y = x : merged xs (y : ys)
  | otherwise = y : merged (x : xs) ys

-- A function that calls itself without producing an element.
thrown :: Int -> [Integer]
thrown n = if n > 3 then error "more" else thrown (n + 1)

-- Each case that fails goes on with all that are left: this has to be computed
-- once, and not again at each place.
many :: Int -> Int -> Int -> [Integer] -> [Integer]
many 1 2 3 xs = xs
many 2 _ 3 (1 : xs) = xs
many _ 5 3 (2 : _ : xs) = xs
many 4 _ _ (3 : xs) = xs
many _ 7 _ (4 : 4 : xs) = xs
many 6 _ 9 (5 : xs) = xs
many _ 8 1 (6 : _ : xs) = xs
many 7 _ 4 (7 : xs) = xs
many _ 9 _ (8 : 1 : xs) = xs
many 8 _ 2 (9 : xs) = xs
many _ 1 2 (10 : xs) = xs
many 9 3 _ (11 : xs) = xs
many _ _ _ _ = error "none of these"

upwards :: Integer -> [Integer]
upwards n = n : upwards (n + 1)

-- If a type written by hand says that the list is infinite, nothing is known
-- about the rest, which `merged` returns.
behind :: Integer -> [Integer] -> [Integer]
behind n xs = n : merged xs [n]
