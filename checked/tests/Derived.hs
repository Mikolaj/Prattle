-- | Instances that GHC derives, at types of the program, and instances of the
-- library.
module Derived where

import Data.Word (Word8)
import Ints
import Numeric.Natural (Natural)

data K = A | B | C | D deriving (Eq, Ord, Enum, Bounded)
data R = R { num :: Int, kind :: K, nat :: Natural } deriving (Eq, Ord)
data T a = L | N a (T a) (T a) | One { only :: a } deriving (Eq, Ord)
data V = V deriving (Eq, Ord)
newtype W = W Integer deriving (Eq, Ord)
data P a b = P a b | Q b deriving (Eq, Ord)
rel :: Ord a => a -> a -> ([Bool], Ordering)
rel x y = ([x == y, x /= y, x < y, x <= y, x > y, x >= y], compare x y)
who :: K -> Int
who k = case k of { A -> 1; B -> 2; C -> 3; D -> 4 }
rows :: Ord a => [a] -> [([Bool], Ordering)]
rows xs = go xs where { go [] = []; go (y : ys) = with y xs (go ys); with _ [] r = r; with y (z : zs) r = rel y z : with y zs r }
x_kinds :: [([Bool], Ordering)]
x_kinds = rows [A, B, C, D]
t_kinds :: [Int]
t_kinds = ints x_kinds
t_minmax :: [Int]
t_minmax = [who (max A C), who (max D B), who (min A C), who (min D B), who (max B B), num (max (R 1 A 2) (R 1 B 1)), who (kind (max (R 1 A 2) (R 1 B 1)))]
x_records :: [([Bool], Ordering)]
x_records = rows [R 1 A 2, R 1 B 0, R 1 A 3, R (-1) D 9, R 1 A 2]
t_records :: [Int]
t_records = ints x_records
x_trees :: [([Bool], Ordering)]
x_trees = rows [L, N 1 L L, N 1 (N 0 L L) L, One 1, One (2 :: Int), N 1 L (One 5)]
t_trees :: [Int]
t_trees = ints x_trees
x_units :: [([Bool], Ordering)]
x_units = rows [V, V]
t_units :: [Int]
t_units = ints x_units
x_wrapped :: [([Bool], Ordering)]
x_wrapped = rows [W 3, W (-18446744073709551617), W 18446744073709551617]
t_wrapped :: [Int]
t_wrapped = ints x_wrapped
x_pairs :: [([Bool], Ordering)]
x_pairs = rows [P A (W 1), P B (W 0), Q (W 1), Q (W 2), P A (W 1)]
t_pairs :: [Int]
t_pairs = ints x_pairs
x_tuples :: [Bool]
x_tuples = [(1 :: Int, B) == (1, B), (1 :: Int, B) /= (1, C), (2 :: Int, B) == (1, B)]
t_tuples :: [Int]
t_tuples = ints x_tuples
x_lists :: [Bool]
x_lists = [[A, B] == [A, B], [A] == [A, B], [A, B] /= [A, C], [] == [A], ([] :: [K]) == []]
t_lists :: [Int]
t_lists = ints x_lists
x_tupleOrd :: Ordering
x_tupleOrd = compare (1 :: Int, B) (1, C)
t_tupleOrd :: [Int]
t_tupleOrd = ints x_tupleOrd
x_listOrd :: Ordering
x_listOrd = compare [1 :: Int, 2] [1, 3]
t_listOrd :: [Int]
t_listOrd = ints x_listOrd
x_ordering :: Bool
x_ordering = compare A B == LT
t_ordering :: [Int]
t_ordering = ints x_ordering
x_bool :: Bool
x_bool = (True == False) || True < False
t_bool :: [Int]
t_bool = ints x_bool
x_enum :: Int
x_enum = fromEnum C + who (succ A)
t_enum :: [Int]
t_enum = ints x_enum
t_range :: [Int]
t_range = [who k | k <- [A ..]]
x_bound :: Int
x_bound = who maxBound
t_bound :: [Int]
t_bound = ints x_bound
x_natrange :: [Natural]
x_natrange = [3 .. 6]
t_natrange :: [Int]
t_natrange = ints x_natrange
x_natsucc :: Natural
x_natsucc = succ 3
t_natsucc :: [Int]
t_natsucc = ints x_natsucc
t_intrange :: [Int]
t_intrange = [3 .. 6]
x_even :: [Bool]
x_even = [even (4 :: Natural), even (3 :: Natural), even (-4 :: Integer), even (-3 :: Integer)]
t_even :: [Int]
t_even = ints x_even
x_even_int :: Bool
x_even_int = even (4 :: Int)
t_even_int :: [Int]
t_even_int = ints x_even_int
x_power :: (Integer, Natural, Int)
x_power = ((-3) ^ (5 :: Natural), 2 ^ (10 :: Integer), 3 ^ (41 :: Natural))
t_power :: [Int]
t_power = ints x_power
x_power0 :: Integer
x_power0 = 0 ^ (0 :: Integer)
t_power0 :: [Int]
t_power0 = ints x_power0
x_powerneg :: Integer
x_powerneg = 2 ^ (-1 :: Integer)
t_powerneg :: [Int]
t_powerneg = ints x_powerneg
x_power_int :: Integer
x_power_int = 2 ^ (3 :: Int)
t_power_int :: [Int]
t_power_int = ints x_power_int
x_length :: Int
x_length = length [A, B]
t_length :: [Int]
t_length = ints x_length
x_sum :: (Int, Natural)
x_sum = (sum [1, 2, 3], foldr (+) 0 [4, 5])
t_sum :: [Int]
t_sum = ints x_sum
x_foldl :: Int
x_foldl = foldl (-) 10 [1, 2]
t_foldl :: [Int]
t_foldl = ints x_foldl
