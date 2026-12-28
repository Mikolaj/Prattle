{-# LANGUAGE ExtendedDefaultRules #-}
-- The worked examples of Data.Bifoldable of GHC's library, taken out of its documentation by a script, each as a binding; (c) The University of Glasgow and others, under the license in LICENSES/ghc-internal.txt.
module Manual_Data_Bifoldable where

import qualified Prelude as P__
import Prelude
import Data.Char
import GHC.Internal.Data.Monoid (Product (..), Sum (..))
import Data.Bifoldable

data BiList a b = BiList [a] [b]
instance Bifoldable BiList where bifoldr f g z (BiList as bs) = foldr f (foldr g z bs) as

t_129 :: [P__.Int]  -- [Integer]
t_129 = P__.map P__.fromEnum (P__.show (
    (
      bifold (Right [1, 2, 3])
      )
  ))

t_132 :: [P__.Int]  -- [Integer]
t_132 = P__.map P__.fromEnum (P__.show (
    (
      bifold (Left [5, 6])
      )
  ))

t_135 :: [P__.Int]  -- [Integer]
t_135 = P__.map P__.fromEnum (P__.show (
    (
      bifold ([1, 2, 3], [4, 5])
      )
  ))

t_138 :: [P__.Int]  -- Product Integer
t_138 = P__.map P__.fromEnum (P__.show (
    (
      bifold (Product 6, Product 7)
      )
  ))

t_141 :: [P__.Int]  -- Sum Integer
t_141 = P__.map P__.fromEnum (P__.show (
    (
      bifold (Sum 6, Sum 7)
      )
  ))

t_157 :: [P__.Int]  -- [Int]
t_157 = P__.map P__.fromEnum (P__.show (
    (
      bifoldMap (take 3) (fmap digitToInt) ([1..], "89")
      )
  ))

t_160 :: [P__.Int]  -- [Int]
t_160 = P__.map P__.fromEnum (P__.show (
    (
      bifoldMap (take 3) (fmap digitToInt) (Left [1..])
      )
  ))

t_163 :: [P__.Int]  -- [Int]
t_163 = P__.map P__.fromEnum (P__.show (
    (
      bifoldMap (take 3) (fmap digitToInt) (Right "89")
      )
  ))

t_239 :: [P__.Int]  -- ()
t_239 = P__.map P__.fromEnum (P__.show (
    (
      bifoldr (flip const) (:) [] (undefined :: (Int, Word)) `seq` ()
      )
  ))

t_241 :: [P__.Int]  -- ()
t_241 = P__.map P__.fromEnum (P__.show (
    (
      foldr (:) [] (errorWithoutStackTrace "error!" :: (Int, Word)) `seq` ()
      )
  ))

t_297 :: [P__.Int]  -- Integer
t_297 = P__.map P__.fromEnum (P__.show (
    (
      bifoldr1 (+) (5, 7)
      )
  ))

t_300 :: [P__.Int]  -- Integer
t_300 = P__.map P__.fromEnum (P__.show (
    (
      bifoldr1 (+) (Right 7)
      )
  ))

t_303 :: [P__.Int]  -- Integer
t_303 = P__.map P__.fromEnum (P__.show (
    (
      bifoldr1 (+) (Left 5)
      )
  ))

t_311 :: [P__.Int]  -- Integer
t_311 = P__.map P__.fromEnum (P__.show (
    (
      bifoldr1 (+) (BiList [1, 2] [])
      )
  ))

t_316 :: [P__.Int]  -- Integer
t_316 = P__.map P__.fromEnum (P__.show (
    (
      bifoldr1 (+) (BiList [] [])
      )
  ))

t_359 :: [P__.Int]  -- Integer
t_359 = P__.map P__.fromEnum (P__.show (
    (
      bifoldl1 (+) (5, 7)
      )
  ))

t_362 :: [P__.Int]  -- Integer
t_362 = P__.map P__.fromEnum (P__.show (
    (
      bifoldl1 (+) (Right 7)
      )
  ))

t_365 :: [P__.Int]  -- Integer
t_365 = P__.map P__.fromEnum (P__.show (
    (
      bifoldl1 (+) (Left 5)
      )
  ))

t_373 :: [P__.Int]  -- Integer
t_373 = P__.map P__.fromEnum (P__.show (
    (
      bifoldl1 (+) (BiList [1, 2] [])
      )
  ))

t_378 :: [P__.Int]  -- Integer
t_378 = P__.map P__.fromEnum (P__.show (
    (
      bifoldl1 (+) (BiList [] [])
      )
  ))

io_397 :: IO ()  -- IO Integer
io_397 = (P__.>>= P__.print) (
    (
      bifoldlM (\a b -> print b >> pure a) (\a c -> print (show c) >> pure a) 42 ("Hello", True)
      )
  )

io_402 :: IO ()  -- IO Integer
io_402 = (P__.>>= P__.print) (
    (
      bifoldlM (\a b -> print b >> pure a) (\a c -> print (show c) >> pure a) 42 (Right True)
      )
  )

io_406 :: IO ()  -- IO Integer
io_406 = (P__.>>= P__.print) (
    (
      bifoldlM (\a b -> print b >> pure a) (\a c -> print (show c) >> pure a) 42 (Left "Hello")
      )
  )

io_425 :: IO ()  -- IO ()
io_425 = (
    (
      bitraverse_ print (print . show) ("Hello", True)
      )
  )

io_429 :: IO ()  -- IO ()
io_429 = (
    (
      bitraverse_ print (print . show) (Right True)
      )
  )

io_432 :: IO ()  -- IO ()
io_432 = (
    (
      bitraverse_ print (print . show) (Left "Hello")
      )
  )

io_447 :: IO ()  -- IO ()
io_447 = (
    (
      bifor_ ("Hello", True) print (print . show)
      )
  )

io_451 :: IO ()  -- IO ()
io_451 = (
    (
      bifor_ (Right True) print (print . show)
      )
  )

io_454 :: IO ()  -- IO ()
io_454 = (
    (
      bifor_ (Left "Hello") print (print . show)
      )
  )

io_490 :: IO ()  -- IO ()
io_490 = (
    (
      bisequence_ (print "Hello", print "World")
      )
  )

io_494 :: IO ()  -- IO ()
io_494 = (
    (
      bisequence_ (Left (print "Hello"))
      )
  )

io_497 :: IO ()  -- IO ()
io_497 = (
    (
      bisequence_ (Right (print "World"))
      )
  )

t_510 :: [P__.Int]  -- Maybe a
t_510 = P__.map P__.fromEnum (P__.show (
    (
      biasum (Nothing, Nothing)
      )
  ))

t_513 :: [P__.Int]  -- Maybe Integer
t_513 = P__.map P__.fromEnum (P__.show (
    (
      biasum (Nothing, Just 42)
      )
  ))

t_516 :: [P__.Int]  -- Maybe Integer
t_516 = P__.map P__.fromEnum (P__.show (
    (
      biasum (Just 18, Nothing)
      )
  ))

t_519 :: [P__.Int]  -- Maybe Integer
t_519 = P__.map P__.fromEnum (P__.show (
    (
      biasum (Just 18, Just 42)
      )
  ))

t_538 :: [P__.Int]  -- [Integer]
t_538 = P__.map P__.fromEnum (P__.show (
    (
      biList (18, 42)
      )
  ))

t_541 :: [P__.Int]  -- [Integer]
t_541 = P__.map P__.fromEnum (P__.show (
    (
      biList (Left 18)
      )
  ))

t_554 :: [P__.Int]  -- Bool
t_554 = P__.map P__.fromEnum (P__.show (
    (
      binull (18, 42)
      )
  ))

t_557 :: [P__.Int]  -- Bool
t_557 = P__.map P__.fromEnum (P__.show (
    (
      binull (Right 42)
      )
  ))

