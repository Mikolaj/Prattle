-- | Functions that the kit does not support, each for one reason. METHOD.md
-- names most of these limits; tests/taken.list has the message with which
-- each is refused.
module Refused where

import Data.Int (Int16, Int32, Int8)
import qualified Data.List as List
import qualified Data.Map as Map
import Numeric.Natural (Natural)

-- | A type that contains itself inside a function type.
data Next = Stop | Next (Natural -> Next)

next :: Next -> Natural -> Next
next Stop _ = Stop
next (Next f) n = f n

-- | A type that contains itself inside another type of the program, and inside
-- `Either`.
data Opt a = No | Yes a

data Under = Under Natural (Opt Under)

under :: Under -> Natural
under (Under n No) = n
under (Under n (Yes u)) = n + under u

data Sided = Sided Natural (Either Natural Sided)

sided :: Sided -> Natural
sided (Sided n (Left m)) = n + m
sided (Sided n (Right s)) = n + sided s

-- | A strict field whose type is a type variable; Strict.hs has the same
-- function over a lazy field.
data Decls name = None | Decl !name !Natural !(Decls name)

after :: Decls name -> Decls name -> Decls name
after None ds = ds
after (Decl x n es) ds = Decl x n (after es ds)

-- | A local loop that calls the enclosing function.
around :: [Natural] -> Natural
around [] = 0
around (x : xs) = go x
  where
    go n = if n == 0 then around xs else 1 + go (n - 1)

-- | Two mutually recursive functions, and two mutually recursive local loops.
evens, odds :: Natural -> Bool
evens n = n == 0 || odds (n - 1)
odds n = n /= 0 && evens (n - 1)

inside :: Natural -> Bool
inside from = even' from
  where
    even' n = n == 0 || odd' (n - 1)
    odd' n = n /= 0 && even' (n - 1)

-- | The narrow integer types as arguments.
next8 :: Int8 -> Int8
next8 n = if n == 127 then n else n + 1

next16 :: Int16 -> Int16
next16 n = if n == 32767 then n else n + 1

next32 :: Int32 -> Int32
next32 n = if n == 2147483647 then n else n + 1

-- | An existential type, an indexed type, and one with a parameter that is a
-- type constructor.
data Some = forall a. Some a (a -> Natural)

some :: Some -> Natural
some (Some x f) = f x

data Typed a where
  Number :: Natural -> Typed Natural
  Truth :: Bool -> Typed Bool

typed :: Typed a -> Natural
typed (Number n) = n
typed (Truth b) = if b then 1 else 0

newtype Fix f = Fix (f (Fix f))

fixed :: Fix Maybe -> Natural
fixed (Fix Nothing) = 0
fixed (Fix (Just f)) = 1 + fixed f

-- | A local loop with a type variable of its own, used at two types.
left :: [Natural] -> Natural
left xs = count 0 xs + count 0 [True, False]
  where
    count :: Natural -> [b] -> Natural
    count n [] = n
    count n (_ : ys) = count (n + 1) ys

-- | A function that is passed on, that does not have a value at every argument,
-- and whose condition is about an argument that is not given yet.
inits :: [[Natural]] -> [[Natural]]
inits xss = map init xss

-- | A loop of GHC's library that evaluates its accumulator, `scanl'` in
-- `inits`, at two types: nothing says that a value of a type variable is ever
-- evaluated.
startsOfBoth :: [Integer] -> [Bool] -> ([[Integer]], [[Bool]])
startsOfBoth xs ys = (List.inits xs, List.inits ys)

-- | A `foldr` whose result is a function.
folded :: [Natural] -> Natural
folded xs = foldr (\x k n -> k (n + x)) id xs 0

-- | A method with a type variable of its own.
class Keep a where
  keep :: a -> b -> b

instance Keep Bool where
  keep _ y = y

kept :: Keep a => a -> Natural -> Natural
kept x n = keep x n

-- | Classes of type constructors as constraints.
several :: Monad m => m Natural -> m [Natural]
several act = act >>= \x -> act >>= \y -> pure [x, y]

totalOf :: Foldable t => t Natural -> Natural
totalOf t = foldr (+) 0 t

-- | Loops of GHC's library that have no file in checked/library: `gcd` and `^`
-- at `Int`, and `gcd` at any `Integral`.
sharedInt :: Int -> Int -> Int
sharedInt a b = gcd a b

powerInt :: Int -> Int -> Int
powerInt b e = if e < 0 then 0 else b ^ e

common :: Integral a => a -> a -> a
common a b = gcd a b

-- | A function of a library that is not printed.
inserted :: Natural -> Natural -> Map.Map Natural Natural -> [(Natural, Natural)]
inserted k x m = Map.toAscList (Map.insert k x m)
