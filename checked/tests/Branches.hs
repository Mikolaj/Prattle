{-# LANGUAGE Arrows, ImplicitParams, LinearTypes, RecursiveDo, TypeFamilies #-}
-- | Functions, types and classes that were written down as hard cases while
-- Prattle was designed, one small example of each. Beside each is the value
-- that it should have, written by hand; `check.byHand` checks that GHC gives
-- it.
module Branches where

import Control.Arrow (returnA)
import Control.Monad.Fix (mfix)
import Data.List (isPrefixOf)
import Ints
import Numeric.Natural (Natural)

is :: Ints a => a -> a -> Int
is x said = if ints x == ints said then 1 else 0

-- ---- functions that are built during the run

-- | A loop that builds a longer function in each iteration.
grown :: Natural -> (Natural -> Natural) -> Natural
grown 0 k = k 0
grown n k = grown (n - 1) (\r -> k (r + 1))

-- | A recursive local function that is passed to `map`.
summed :: [Natural] -> [Natural]
summed xs = map go xs where go x = if x == 0 then 0 else x + go (x - 1)

-- | A function that is applied to its results.
power :: Natural -> (a -> a) -> a -> a
power 0 _ x = x
power n f x = power (n - 1) f (f x)

each_saidFunctions :: [Int]
each_saidFunctions =
  [ summed [0, 3, 10] `is` [0, 6, 55]
  , power 5 (* 2) 1 `is` (32 :: Int)
  -- functions of one, two and three arguments passed to zipWith
  , zipWith (\x -> if x > 1 then (+) x else (*) x) [1, 2] [5, 5] `is` [5, 7 :: Int]
  , zipWith (+) [1, 2] [5, 5 :: Int] `is` [6, 7]
  , map ($ 3) (zipWith (\a b c -> a * 100 + b * 10 + c) [1, 2] [5, 6]) `is` [153, 263 :: Int] ]

-- ---- recursion on something other than a part of the argument

-- | McCarthy's function, which calls itself on its result.
f91 :: Natural -> Natural
f91 n = if n > 100 then n - 10 else f91 (f91 (n + 11))

ackermann :: Natural -> Natural -> Natural
ackermann 0 n = n + 1
ackermann m 0 = ackermann (m - 1) 1
ackermann m n = ackermann (m - 1) (ackermann m (n - 1))

msort :: [Natural] -> [Natural]
msort [] = []
msort [x] = [x]
msort xs = let (a, b) = split xs in merge (msort a) (msort b)

split :: [a] -> ([a], [a])
split (x : y : r) = let (a, b) = split r in (x : a, y : b)
split xs = (xs, [])

merge :: [Natural] -> [Natural] -> [Natural]
merge (x : xs) (y : ys) = if x <= y then x : merge xs (y : ys) else y : merge (x : xs) ys
merge xs ys = xs ++ ys

-- | Primes by division: the test `p >= 2` keeps `p - 1` from throwing.
isPrime :: Natural -> Bool
isPrime p = p >= 2 && all (\d -> p `mod` d /= 0) [2 .. p - 1]

witness :: Natural -> Natural
witness n = head [d | d <- [2 ..], product [1 .. n] `mod` d == d - 1]

evens, odds :: Natural -> Bool
evens n = n == 0 || odds (n - 1)
odds n = n /= 0 && evens (n - 1)

-- | Two mutually recursive local functions that use variables from outside.
paired :: Natural -> Natural -> Natural
paired k n = one n where { one i = if i == 0 then k else two (i - 1) + 1; two i = if i == 0 then 0 else one (i - 1) * k }

each_saidRecursions :: [Int]
each_saidRecursions =
  [ msort [3, 1, 2, 3, 0] `is` [0, 1, 2, 3, 3]
  , map witness [0, 1, 2, 3, 4] `is` [2, 2, 3, 7, 5]
  , (evens 10, odds 7, evens 7) `is` (True, True, False)
  , paired 3 4 `is` 31 ]

-- | Without sharing these take too many steps: a value that is not kept is
-- computed again at each use.
t_saidShared :: [Int]
t_saidShared =
  [ map (`grown` id) [0, 1, 50] `is` [0, 1, 50]
  , map f91 [0, 50, 99, 100, 101, 200] `is` [91, 91, 91, 91, 91, 190]
  , [ackermann 2 3, ackermann 1 5, ackermann 0 0] `is` [9, 7, 1]
  , filter isPrime [0 .. 30] `is` [2, 3, 5, 7, 11, 13, 17, 19, 23, 29]
  , (case squares (M (1, 1, 1, 0)) 10 of M (a, b, c, d) -> (a, b, c, d)) `is` (89, 55, 55, 34)
  , depth (nestedTo 60 'x') `is` 60 ]

-- ---- types

data Nested a = Flat a | Pairs (Nested (a, a))

depth :: Nested a -> Natural
depth (Flat _) = 0
depth (Pairs n) = depth n + 1

nestedTo :: Natural -> a -> Nested a
nestedTo 0 x = Flat x
nestedTo n x = Pairs (nestedTo (n - 1) (x, x))

data Rose a = Rose a [Rose a]

total :: Rose Natural -> Natural
total (Rose n rs) = n + sum (map total rs)

-- | A value of an existential type, with its instance, inside another such
-- value.
data Some = forall a. Sized a => Some a
class Sized a where sized :: a -> Natural
instance Sized Bool where sized b = if b then 1 else 2
instance Sized Some where sized (Some x) = sized x * 10

wrapped :: Natural -> Some -> Some
wrapped 0 s = s
wrapped n s = wrapped (n - 1) (Some s)

data Exp a where { I :: Natural -> Exp Natural; B :: Bool -> Exp Bool; If :: Exp Bool -> Exp a -> Exp a -> Exp a }

evaluated :: Exp a -> a
evaluated e = case e of { I n -> n; B b -> b; If c x y -> if evaluated c then evaluated x else evaluated y }

only :: Exp Natural -> Natural
only (I n) = n
only (If _ x _) = only x

newtype Age = MkAge Natural
type family Shown a where { Shown Age = Bool; Shown Natural = Char }
class Shows a where shows' :: a -> Shown a
instance Shows Age where shows' (MkAge n) = n > 17
instance Shows Natural where shows' n = if n > 9 then 'z' else 'a'

data Doc = Text Natural | Column (Natural -> Doc)

laid :: Natural -> Doc -> Natural
laid n (Text m) = n + m
laid n (Column f) = laid (n + 1) (f n)

each_saidTypes :: [Int]
each_saidTypes =
  [ total (Rose 1 [Rose 2 [], Rose 3 [Rose 4 []]]) `is` 10
  , sized (Some (Some True)) `is` 100
  , sized (wrapped 5 (Some False)) `is` 2000000
  , evaluated (If (If (B True) (B False) (B True)) (I 1) (I 2)) `is` 2
  , only (If (B True) (I 7) (I 2)) `is` 7
  , (shows' (MkAge 20), fromEnum (shows' (3 :: Natural))) `is` (True, 97)
  , laid 3 (Column (\i -> Column (\j -> Text (i * 10 + j)))) `is` 39 ]

-- ---- classes

data V = V Natural
instance Num V where V a + V b = V (a + b)

-- | A function that works for every instance of a class of type constructors.
counted :: Monad m => Natural -> m a -> m [a]
counted n m = if n == 0 then pure [] else do { x <- m; xs <- counted (n - 1) m; pure (x : xs) }

newtype State s a = State (s -> (a, s))
instance Functor (State s) where fmap f (State g) = State (\s -> let (a, t) = g s in (f a, t))
instance Applicative (State s) where { pure a = State (\s -> (a, s)); State f <*> State g = State (\s -> let { (h, t) = f s; (a, u) = g t } in (h a, u)) }
instance Monad (State s) where State g >>= f = State (\s -> let { (a, t) = g s; State h = f a } in h t)

ticks :: Natural -> ([Natural], Natural)
ticks n = let State f = counted n (State (\s -> (s, s + 1))) in f 5

-- | A local loop that uses the class of the enclosing function.
groups :: Eq a => [a] -> [[a]]
groups [] = []
groups (x : xs) = go [x] xs where { go run (y : ys) | y == x = go (y : run) ys; go run ys = run : groups ys }

-- | A function that calls itself at a list of its argument's type, so that each
-- call builds a dictionary.
lines' :: Lined a => a -> Natural -> Natural
lines' x n = if n == 0 then lined x else lines' [x, x] (n - 1)
class Lined a where lined :: a -> Natural
instance Lined Bool where lined _ = 1
instance Lined a => Lined [a] where lined xs = sum (map lined xs) + 1

newtype M = M (Natural, Natural, Natural, Natural)
instance Semigroup M where M (a, b, c, d) <> M (e, f, g, h) = M (a * e + b * g, a * f + b * h, c * e + d * g, c * f + d * h)
instance Monoid M where mempty = M (1, 0, 0, 1)

-- | The power in any monoid, by repeated squaring.
squares :: Monoid a => a -> Natural -> a
squares x n | n == 0 = mempty | even n = squares (x <> x) (n `div` 2) | otherwise = x <> squares x (n - 1)

data Key = Key Natural deriving (Eq, Ord, Read)
data Order = LT' | EQ | GT | LT deriving (Eq, Ord)

ordered :: Order -> Natural
ordered o = case o of { LT' -> 1; Branches.EQ -> 2; Branches.GT -> 3; Branches.LT -> 4 }

each_saidClasses, each_throwsMethod :: [Int]
each_saidClasses =
  [ (case V 1 + V 2 of V n -> n) `is` 3
  , counted 2 (Just 'a' >>= Just . fromEnum) `is` Just [97, 97]
  , ticks 14 `is` ([5 .. 18], 19)
  , (groups [1, 1, 2, 3, 3 :: Int], map length (groups "aabccc")) `is` ([[1, 1], [2], [3, 3]], [2, 1, 3])
  , lines' True 3 `is` 15
  , (case mconcat [M (1, 1, 1, 0), M (2, 0, 0, 1), M (1, 0, 1, 1)] of M (a, b, c, d) -> (a, b, c, d)) `is` (3, 1, 2, 0)
  , (ordered (if compare (1 :: Int) 2 == Prelude.LT then Branches.LT else Branches.GT), Branches.GT < Branches.LT) `is` (4, True) ]
each_throwsMethod = [case signum (V 1) of V n -> fromIntegral n]

-- ---- language features that no other test uses

linear :: a %1 -> (a, Natural)
linear x = (x, 1)

each_saidForms :: [Int]
each_saidForms =
  [ (proc x -> do { y <- (+ 1) -< x; z <- (* 2) -< y; returnA -< (x, y + z) }) 3 `is` (3, 12 :: Int)
  , fmap (take 3) (mdo { xs <- Just (1 : ys); ys <- Just (2 : xs); pure xs }) `is` Just [1, 2, 1 :: Int]
  , fmap (take 3) (mfix (\xs -> [1 : xs, 2 : xs])) `is` [[1, 1, 1], [2, 2, 2 :: Int]]
  , linear True `is` (True, 1) ]

-- ---- small functions modelled on real programs

indent :: Natural -> String
indent n = go n (repeat '\t') where { go 0 _ = []; go k (c : cs) = c : go (k - 1) cs; go _ [] = [] }

isSpace' :: Char -> Bool
isSpace' c = c == ' ' || (fromIntegral (fromEnum c - fromEnum '\t') :: Word) <= 4

hex :: String -> Int
hex = go 0 where { go n (c : cs) = go (n * 16 + digit c) cs; go n [] = n; digit c = if c <= '9' then fromEnum c - 48 else fromEnum c - 87 }

each_saidReal :: [Int]
each_saidReal =
  [ map fromEnum (indent 3) `is` [9, 9, 9]
  , map (isSpace' . toEnum) [8, 9, 13, 14, 32, 160] `is` [False, True, True, False, True, False]
  , (hex "ff", hex "ffffffffffffffff", hex "10000000000000061") `is` (255, -1, 97)
  , ("ab" `isPrefixOf` "abc", let ?k = 7 in kept) `is` (True, 7) ]

kept :: (?k :: Int) => Int
kept = ?k
