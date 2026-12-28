{-# LANGUAGE GHC2024, TypeFamilies, UndecidableSuperClasses, FlexibleContexts #-}
-- | What the logic of Liquid Haskell has and Haskell writes differently or not
-- at all: for the converted properties.
module Liquid where

import Data.Int (Int16, Int32, Int64, Int8)
import Data.Word (Word16, Word32, Word64, Word8)
import Data.Ratio (Ratio)
import Numeric.Natural (Natural)
import Say hiding ((==>))
import Stops
import System.IO.Unsafe (unsafePerformIO)

infixr 1 `implies_`
infixl 7 `over`

implies_ :: Bool -> Bool -> Bool
implies_ a b = not a || b

-- | `/` is one operator for integers and for other numbers.
class Divided a where over :: a -> a -> a
instance Divided Int where over = lfDiv
instance Divided Integer where over = lfDiv
instance Integral a => Divided (Ratio a) where over = (/)
instance Divided Double where over = (/)
instance Divided Float where over = (/)

-- | A number of the program as a number of the logic, whose integers are
-- unbounded. Floating-point numbers stay as they are, and `Translate.hs`
-- marks a property that has them.
class (Num (Exactly a), Ord (Exactly a)) => Exact a where { type Exactly a; exact_ :: a -> Exactly a }
instance Exact Int where { type Exactly Int = Integer; exact_ = toInteger }
instance Exact Integer where { type Exactly Integer = Integer; exact_ = id }
instance Exact Natural where { type Exactly Natural = Integer; exact_ = toInteger }
instance Exact Word where { type Exactly Word = Integer; exact_ = toInteger }
instance Exact Word8 where { type Exactly Word8 = Integer; exact_ = toInteger }
instance Exact Word16 where { type Exactly Word16 = Integer; exact_ = toInteger }
instance Exact Word32 where { type Exactly Word32 = Integer; exact_ = toInteger }
instance Exact Word64 where { type Exactly Word64 = Integer; exact_ = toInteger }
instance Exact Int8 where { type Exactly Int8 = Integer; exact_ = toInteger }
instance Exact Int16 where { type Exactly Int16 = Integer; exact_ = toInteger }
instance Exact Int32 where { type Exactly Int32 = Integer; exact_ = toInteger }
instance Exact Int64 where { type Exactly Int64 = Integer; exact_ = toInteger }
instance Exact Double where { type Exactly Double = Double; exact_ = id }
instance Exact Float where { type Exactly Float = Float; exact_ = id }

len :: [a] -> Int
len = length

anything :: a -> Say
anything _ = is True

-- | What a signature without a condition says of a result: that it has a value,
-- and that each part of it has one. Functions have no instance, since it says
-- nothing that a function has a value: it has to be applied. `Translate.hs`
-- writes the instances for the types of a program.
class Comes a where comes :: a -> Say

-- | That something has a value, for a type that has no parts, or none that a
-- program can inspect.
value_ :: a -> Say
value_ x = is (x `seq` True)

instance Comes Int where comes = value_
instance Comes Integer where comes = value_
instance Comes Natural where comes = value_
instance Comes Word where comes = value_
instance Comes Word8 where comes = value_
instance Comes Word16 where comes = value_
instance Comes Word32 where comes = value_
instance Comes Word64 where comes = value_
instance Comes Int8 where comes = value_
instance Comes Int16 where comes = value_
instance Comes Int32 where comes = value_
instance Comes Int64 where comes = value_
instance Comes Double where comes = value_
instance Comes Float where comes = value_
instance Comes Char where comes = value_
instance Comes (Ratio a) where comes = value_
instance Comes Bool where comes = value_
instance Comes Ordering where comes = value_
instance Comes () where comes = value_
instance Comes a => Comes [a] where comes xs = case xs of { [] -> is True; _ -> each xs comes }
instance Comes a => Comes (Maybe a) where comes m = case m of { Nothing -> is True; Just x -> comes x }
instance (Comes a, Comes b) => Comes (Either a b) where comes e = case e of { Left x -> comes x; Right y -> comes y }
instance (Comes a, Comes b) => Comes (a, b) where comes (a, b) = comes a /\ comes b
instance (Comes a, Comes b, Comes c) => Comes (a, b, c) where comes (a, b, c) = comes a /\ comes b /\ comes c
instance (Comes a, Comes b, Comes c, Comes d) => Comes (a, b, c, d) where comes (a, b, c, d) = comes a /\ comes b /\ comes c /\ comes d
instance (Comes a, Comes b, Comes c, Comes d, Comes e) => Comes (a, b, c, d, e) where comes (a, b, c, d, e) = comes a /\ comes b /\ comes c /\ comes d /\ comes e

-- | `=` of the logic, for a program with a handwritten instance of `Eq`: two
-- values are the same if they have the same constructor and the same parts.
class Same a where same :: a -> a -> Bool
instance Same Int where same = (==)
instance Same Integer where same = (==)
instance Same Natural where same = (==)
instance Same Word where same = (==)
instance Same Word8 where same = (==)
instance Same Word16 where same = (==)
instance Same Word32 where same = (==)
instance Same Word64 where same = (==)
instance Same Double where same = (==)
instance Same Float where same = (==)
instance Same Char where same = (==)
instance Eq a => Same (Ratio a) where same = (==)
instance Same Bool where same = (==)
instance Same Ordering where same = (==)
instance Same () where same = (==)
instance Same a => Same [a] where { same (x : xs) (y : ys) = same x y && same xs ys; same [] [] = True; same _ _ = False }
instance Same a => Same (Maybe a) where { same (Just x) (Just y) = same x y; same Nothing Nothing = True; same _ _ = False }
instance (Same a, Same b) => Same (Either a b) where { same (Left x) (Left y) = same x y; same (Right x) (Right y) = same x y; same _ _ = False }
instance (Same a, Same b) => Same (a, b) where same (a, b) (c, d) = same a c && same b d
instance (Same a, Same b, Same c) => Same (a, b, c) where same (a, b, c) (d, e, f) = same a d && same b e && same c f

-- | `[a]<{\x y -> ..}>`: the condition holds for each element and each later
-- one.
pairwise :: [a] -> (a -> a -> Say) -> Say
pairwise xs f = case xs of { [] -> is True; x : r -> each r (f x) /\ pairwise r f }

-- | The first of the drawn values that meets a condition; a test without such a
-- value is skipped.
fitting :: (b -> Say) -> (Natural -> b) -> b
fitting ok f = go 0 where go n = if n == 100 then passing False (f 0) else case ok (f n) 64 of { Yes -> f n; _ -> go (n + 1) }

-- | A bag: each element with the number of times that it occurs.
newtype Bag a = Bag [a]
instance Eq a => Eq (Bag a) where Bag xs == Bag ys = length xs == length ys && all (\x -> count_ x xs == count_ x ys) xs

count_ :: Eq a => a -> [a] -> Int
count_ x = length . filter (== x)

bagOf :: a -> Int -> Bag a
bagOf x n = Bag (replicate n x)

bagUnion, bagMax, bagMin :: Eq a => Bag a -> Bag a -> Bag a
bagUnion (Bag xs) (Bag ys) = Bag (xs ++ ys)
bagMax (Bag xs) (Bag ys) = Bag (xs ++ foldr less1 ys xs)
bagMin (Bag xs) (Bag ys) = Bag (foldr less1 xs (foldr less1 xs ys))

less1 :: Eq a => a -> [a] -> [a]
less1 x ys = case break (== x) ys of { (a, _ : b) -> a ++ b; (a, []) -> a }

bagCount :: Eq a => a -> Bag a -> Int
bagCount x (Bag xs) = count_ x xs

bagEmpty :: Int -> Bag a
bagEmpty _ = Bag []

bagWithin :: Eq a => Bag a -> Bag a -> Bool
bagWithin (Bag xs) (Bag ys) = all (\x -> count_ x xs <= count_ x ys) xs

-- | An argument that is a function may be called only where the condition on
-- its arguments holds; elsewhere the test stops.
called :: Say -> b -> b
called ok y = case ok 64 of { No -> error "called where the condition on its argument does not hold"; _ -> y }

-- | A function that stops where a condition on its arguments does not hold, for
-- the wrong programs: what is refused in them is often such a call.
needed :: String -> Say -> b -> b
needed name ok y = case ok 64 of { No -> error ("a call of " ++ name ++ " where a condition on its arguments does not hold"); _ -> y }

-- | Division and remainder as in the solver of Liquid Haskell, where the
-- remainder is never negative.
lfDiv, lfMod :: Integral a => a -> a -> a
lfDiv a b = if b < 0 then negate (a `div` negate b) else a `div` b
lfMod a b = a `mod` abs b

-- | A condition in a premise, in a declaration, or in a statement whose proof
-- is not run. In the logic each term has a value, even where a program has no
-- matching case or stops: a condition that stops is Unknown.
met_ :: Bool -> Say
met_ b n = tried Unknown (is b n)

-- | An argument that a premise determines, with its value: the tests of a
-- property use this value for it, see `Drawn.hs`.
data Given_ a p = Given_ a (a -> p)

-- | The value that an action returns when it is run.
ran_ :: IO a -> a
ran_ = unsafePerformIO
