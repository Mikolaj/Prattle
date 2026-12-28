{-# LANGUAGE TypeFamilies #-}
-- | Classes and types that a program defines itself: constructors with the
-- names of those of `Ordering`, instances of `Num` and of `Monoid`, a class
-- of type constructors, an indexed type, a type family.
module Classes where

import Numeric.Natural (Natural)

-- ---- constructors with the same names as those of the library, in a module that also uses `compare`

data Order = LT | EQ | GT

data Sign = Minus | EQ' | GT'

turned :: Order -> Order
turned o = case o of { Classes.LT -> Classes.GT; Classes.EQ -> Classes.EQ; Classes.GT -> Classes.LT }

ordered :: Natural -> Natural -> Order
ordered a b = case compare a b of { Prelude.LT -> Classes.LT; Prelude.EQ -> Classes.EQ; Prelude.GT -> Classes.GT }

signOf :: Natural -> Natural -> Sign
signOf a b = case ordered a b of { Classes.LT -> Minus; Classes.EQ -> EQ'; Classes.GT -> GT' }

-- ---- instances of `Num` that the program defines, one with a single method and one with all of them

newtype Euro = Euro Natural

instance Num Euro where Euro a + Euro b = Euro (a + b)

data Pair = Pair Integer Integer

instance Num Pair where
  Pair a b + Pair c d = Pair (a + c) (b + d)
  Pair a b * Pair c d = Pair (a * c) (b * d)
  negate (Pair a b) = Pair (negate a) (negate b)
  abs (Pair a b) = Pair (abs a) (abs b)
  signum (Pair a b) = Pair (signum a) (signum b)
  fromInteger n = Pair n n

both :: Euro -> Euro -> Euro
both a b = a + b

paired :: Pair -> Pair -> Pair
paired a b = a * b + negate a

-- ---- a monoid that the program defines, and the power of any monoid

data Matrix = Matrix Natural Natural Natural Natural

instance Semigroup Matrix where Matrix a b c d <> Matrix e f g h = Matrix (a * e + b * g) (a * f + b * h) (c * e + d * g) (c * f + d * h)

instance Monoid Matrix where mempty = Matrix 1 0 0 1

times :: Matrix -> Matrix -> Matrix
times m n = m <> n

power :: Monoid a => a -> Natural -> a
power x n = if n == 0 then mempty else x <> power x (n - 1)

powerOf :: Matrix -> Natural -> Matrix
powerOf m n = power m n

-- ---- a function for every instance of a class of type constructors, and its use

class Container f where
  empty :: f Natural
  insert :: Natural -> f Natural -> f Natural

newtype Pile a = Pile [a]

instance Container Pile where
  empty = Pile []
  insert x (Pile xs) = Pile (x : xs)

filled :: Container f => Natural -> f Natural
filled n = if n == 0 then empty else insert n (filled (n - 1))

pile :: Natural -> Pile Natural
pile n = filled n

counted :: Monad m => Natural -> m a -> m [a]
counted n m = if n == 0 then pure [] else m >>= \x -> counted (n - 1) m >>= \xs -> pure (x : xs)

-- | A local loop that uses the class of the enclosing function.
groups :: Eq a => [a] -> [[a]]
groups [] = []
groups (x : xs) = go [x] xs
  where
    go run (y : ys) = if y == x then go (y : run) ys else [run]
    go run [] = [run]

groupsOf :: [Natural] -> [[Natural]]
groupsOf xs = groups xs

-- ---- an indexed type, and a type family

data Exp a where
  I :: Natural -> Exp Natural
  B :: Bool -> Exp Bool
  If :: Exp Bool -> Exp a -> Exp a -> Exp a

evaluated :: Exp Natural -> Natural
evaluated e = go e
  where
    go :: Exp b -> b
    go x = case x of { I n -> n; B b -> b; If c y z -> if go c then go y else go z }

newtype Age = Age Natural

class Shown a where
  type Form a
  shown :: a -> Form a

instance Shown Age where
  type Form Age = Bool
  shown (Age n) = n > 17

grownUp :: Age -> Bool
grownUp a = shown a
