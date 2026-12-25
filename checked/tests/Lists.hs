module Lists where
import Data.List (foldl', intercalate, intersperse, isPrefixOf, sort)
import Data.Maybe (mapMaybe)
b :: Bool -> Int
b x = if x then 1 else 0
o :: Ordering -> Int
o x = case x of { LT -> 0; EQ -> 1; GT -> 2 }
xs :: [Int]
xs = [minBound, -9, -8, -1, 0, 1, 2, 7, 8, maxBound]
t_quot, t_rem, t_div, t_mod, t_quotRem, t_divMod, t_zero, t_over, t_overrem, t_even, t_power, t_length, t_elem, t_maximum, t_none, t_product :: [Int]
t_quot = [quot x y | x <- xs, y <- xs, y /= 0, y /= -1]
t_rem = [rem x y | x <- xs, y <- xs, y /= 0]
t_div = [div x y | x <- xs, y <- xs, y /= 0, y /= -1]
t_mod = [mod x y | x <- xs, y <- xs, y /= 0]
t_quotRem = concat [[q, r] | x <- xs, y <- [-7, -2, 3, 8], let (q, r) = quotRem x y]
t_divMod = concat [[q, r] | x <- xs, y <- [-7, -2, 3, 8], let (q, r) = divMod x y]
t_zero = [div 7 (length "" )]
t_over = [quot minBound (-1)]
t_overrem = [rem minBound (-1), mod minBound (-1)]
t_even = [b (even x) | x <- xs]
t_power = [3 ^ (5 :: Int), 2 ^ (64 :: Int), (-3) ^ (3 :: Int)]
t_length = [length xs, length "", length [undefined, 1 :: Int]]
t_elem = [b (elem 7 xs), b (elem 6 xs), b (notElem 6 xs), b (elem (Just 'a') [Nothing, Just 'a'])]
t_maximum = [maximum xs, minimum xs, maximum [3], fst (maximum [(1, 'a'), (2, 'b'), (2, 'a')])]
t_none = [maximum []]
t_product = [product [2, 3, 7], sum xs, foldl' (-) 10 [1, 2]]
t_eqList, t_eqPair, t_eqMaybe, t_ordList, t_ordPair, t_ordMaybe, t_ordering, t_word8, t_enum, t_sort, t_shown, t_negated :: [Int]
t_eqList = [b ([1, 2] == [1, 2 :: Int]), b ([1, 2] == [1 :: Int]), b ([[1], []] /= [[1], [2 :: Int]]), b ("ab" == "ab")]
t_eqPair = [b ((1, 'a') == (1 :: Int, 'a')), b ((1, 'a') == (1 :: Int, 'b')), b ((1, True, "x") == (1 :: Int, True, "x"))]
t_eqMaybe = [b (Just 1 == Just (1 :: Int)), b (Just 1 == (Nothing :: Maybe Int)), b (Nothing == (Nothing :: Maybe Int))]
t_ordList = [o (compare x y) | x <- ls, y <- ls] ++ [b (x < y) | x <- ls, y <- ls] where ls = [[], [1], [1, 2], [2], [1, -3 :: Int]]
t_ordPair = [o (compare x y) | x <- ls, y <- ls] ++ [b (x <= y) | x <- ls, y <- ls] where ls = [(1, 'b'), (1, 'a'), (0, 'c'), (2 :: Int, 'a')]
t_ordMaybe = [o (compare x y) | x <- ls, y <- ls] ++ [b (max x y == x) | x <- ls, y <- ls] where ls = [Nothing, Just 1, Just (2 :: Int)]
t_ordering = [o (compare LT GT), b (LT == EQ), b (True < False), o (compare 'a' 'b'), o (compare (3 :: Integer) (-3))]
t_word8 = [fromEnum (quot 200 7 + 250 * 3 - 9 `mod` (4 :: Word))]
t_enum = [1, 3 .. 9] ++ [5, 4 .. 1] ++ map fromEnum ['a' .. 'e'] ++ [fromEnum (succ False), fromEnum (toEnum 2 :: Ordering)]
t_sort = sort [3, 1, 2, 3, -1] ++ [b (isPrefixOf [1] [1, 2 :: Int])]
t_shown = map fromEnum (show (-120 :: Int) ++ show (Just [True]) ++ show (12345678901234567890123 :: Integer))
t_negated = [negate minBound, abs (-3), signum (-3)]
-- the elements, separators and list tails that GHC does not evaluate are
-- undefined
t_intersperse, t_intercalate, t_unwords, t_mapMaybe, t_scanl :: [Int]
t_intersperse = [length (intersperse undefined [undefined, undefined, 1 :: Int]), length (intersperse undefined "")] ++ intersperse undefined [7] ++ take 3 (intersperse 0 (1 : 2 : undefined))
t_intercalate = [length (intercalate [undefined] [[undefined], [], [3 :: Int]])] ++ intercalate undefined [[4, 5]] ++ take 1 (intercalate undefined ([6] : undefined))
t_unwords = [length (unwords [[undefined], [undefined, undefined], ""]), length (unwords [])] ++ map fromEnum (take 1 (unwords ("a" : undefined)))
t_mapMaybe = [length (mapMaybe (const (Just undefined)) [undefined, 1 :: Int] :: [Int]), length (mapMaybe (const Nothing) [undefined :: Int, undefined] :: [Int])] ++ take 1 (mapMaybe Just (8 : undefined))
t_scanl = [length (scanl undefined (5 :: Int) [undefined :: Int, undefined])] ++ take 1 (scanl undefined 5 (undefined :: [Int])) ++ take 2 (scanl (+) 5 (3 : undefined))
