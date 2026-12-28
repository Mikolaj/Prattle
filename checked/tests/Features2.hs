{-# LANGUAGE MagicHash, NoFieldSelectors, QuantifiedConstraints, RequiredTypeArguments, TypeData, TypeFamilies, UndecidableInstances #-}
-- | More forms of the language, and functions of a program that have the same
-- names as functions of the library.
module Features2 where

import Ints
import qualified Prelude as P
import Prelude hiding (filter, lookup, (.), Maybe (..))

class (a ~ Int) => K a where { k0 :: a -> Int; k1 :: a -> a -> Int; k1 x y = k0 x * 10 + y }
instance K Int where k0 n = n + 1
t_eqsuper :: [Int]
t_eqsuper = [k0 (3 :: Int), k1 (3 :: Int) 4]
useK :: K a => a -> Int
useK a = k1 a a
x_eqsuper2 :: Int
x_eqsuper2 = useK (5 :: Int)
t_eqsuper2 :: [Int]
t_eqsuper2 = ints x_eqsuper2
class (forall x. Two (f x), One' f) => Q f where { q1, q2 :: f Int -> Int }
class Two a where { two :: a -> Int; two' :: a -> Int }
class One' f where one' :: f a -> Int
data Box a = Box a
instance Two (Box a) where { two _ = 2; two' _ = 22 }
instance One' Box where one' _ = 1
instance Q Box where { q1 (Box n) = n; q2 b = two b + two' b + one' b }
useQ :: Q f => f Int -> Int
useQ b = q1 b * 1000 + q2 b * 10 + two' b + one' b
x_quantified :: Int
x_quantified = useQ (Box 3)
t_quantified :: [Int]
t_quantified = ints x_quantified
data family DF a
data instance DF Int = DI Int | DJ
newtype instance DF Bool = DB Bool
t_datafam :: [Int]
t_datafam = [case DI 3 of { DI n -> n; DJ -> 0 }, case DJ of { DI n -> n; DJ -> 7 }, case DB True of DB b -> if b then 1 else 0]
data Rec = Rec { size :: Int, other' :: Int }
sized :: Int -> Int
sized n = n * 100
t_nofield :: [Int]
t_nofield = [sized 3, case (Rec 1 2) { size = 5 } of Rec { size = s, other' = o } -> s * 10 + o]
filter :: Int -> Int
filter n = n + 1
lookup, insert, missing, raise :: Int -> Int
lookup n = n + 2
insert n = n + 3
raise n = n + 4
missing n = n + 5
data Maybe a = Just a | Nothing
t_own_names :: [Int]
t_own_names = [filter 1, lookup 1, insert 1, raise 1, case Just 3 of { Nothing -> 0; Just n -> n }, case (Nothing :: Maybe Int) of { Just n -> n; Nothing -> 9 }]
ff_2, ff :: Int -> Int
ff_2 n = n
ff n = n + 1
t_numbered :: [Int]
t_numbered = [ff 1, ff_2 1]
x_type_arg :: Int
x_type_arg = tyarg (Int) 3 + tyarg Bool 4
t_type_arg :: [Int]
t_type_arg = ints x_type_arg
tyarg :: forall a -> Int -> Int
tyarg (type a) n = n + 1
x_higher :: Int
x_higher = twice (twice (\n -> n * 2)) 3 where { twice g = \x -> g (g x) }
t_higher :: [Int]
t_higher = ints x_higher
x_over :: Int
x_over = (case True of { True -> \a b -> a - b; False -> \_ _ -> 0 }) 9 4
t_over :: [Int]
t_over = ints x_over
