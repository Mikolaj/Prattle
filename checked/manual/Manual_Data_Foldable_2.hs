{-# LANGUAGE ExtendedDefaultRules, DeriveFoldable #-}
-- The worked examples of GHC.Internal.Data.Foldable of GHC's library, taken out of its documentation by a script, each as a binding; (c) The University of Glasgow and others, under the license in LICENSES/ghc-internal.txt.
module Manual_Data_Foldable_2 where

import qualified Prelude as P__
import Prelude
import GHC.Internal.Data.Monoid (Product (..), Sum (..))
import GHC.Internal.Data.Foldable

data Tree a = Empty | Leaf a | Node (Tree a) a (Tree a) deriving (Show, Foldable)

t_518 :: [P__.Int]  -- Int
t_518 = P__.map P__.fromEnum (P__.show (
    (
      length ['a', 'b', 'c']
      )
  ))

endless_520 :: [P__.Int]  -- Int
endless_520 = [P__.length (P__.show (
    (
      length [1..]
      )
  ))]

t_535 :: [P__.Int]  -- Bool
t_535 = P__.map P__.fromEnum (P__.show (
    (
      3 `elem` []
      )
  ))

t_538 :: [P__.Int]  -- Bool
t_538 = P__.map P__.fromEnum (P__.show (
    (
      3 `elem` [1,2]
      )
  ))

t_541 :: [P__.Int]  -- Bool
t_541 = P__.map P__.fromEnum (P__.show (
    (
      3 `elem` [1,2,3,4,5]
      )
  ))

t_548 :: [P__.Int]  -- Bool
t_548 = P__.map P__.fromEnum (P__.show (
    (
      3 `elem` [1..]
      )
  ))

endless_551 :: [P__.Int]  -- Bool
endless_551 = [P__.length (P__.show (
    (
      3 `elem` ([4..] ++ [3])
      )
  ))]

t_575 :: [P__.Int]  -- Integer
t_575 = P__.map P__.fromEnum (P__.show (
    (
      maximum [1..10]
      )
  ))

t_578 :: [P__.Int]  -- ()
t_578 = P__.map P__.fromEnum (P__.show (
    (
      maximum []
      )
  ))

t_581 :: [P__.Int]  -- ()
t_581 = P__.map P__.fromEnum (P__.show (
    (
      maximum Nothing
      )
  ))

t_609 :: [P__.Int]  -- Integer
t_609 = P__.map P__.fromEnum (P__.show (
    (
      minimum [1..10]
      )
  ))

t_612 :: [P__.Int]  -- ()
t_612 = P__.map P__.fromEnum (P__.show (
    (
      minimum []
      )
  ))

t_615 :: [P__.Int]  -- ()
t_615 = P__.map P__.fromEnum (P__.show (
    (
      minimum Nothing
      )
  ))

t_632 :: [P__.Int]  -- Integer
t_632 = P__.map P__.fromEnum (P__.show (
    (
      sum []
      )
  ))

t_635 :: [P__.Int]  -- Integer
t_635 = P__.map P__.fromEnum (P__.show (
    (
      sum [42]
      )
  ))

t_638 :: [P__.Int]  -- Integer
t_638 = P__.map P__.fromEnum (P__.show (
    (
      sum [1..10]
      )
  ))

t_641 :: [P__.Int]  -- Double
t_641 = P__.map P__.fromEnum (P__.show (
    (
      sum [4.1, 2.0, 1.7]
      )
  ))

endless_644 :: [P__.Int]  -- Integer
endless_644 = [P__.length (P__.show (
    (
      sum [1..]
      )
  ))]

t_659 :: [P__.Int]  -- Integer
t_659 = P__.map P__.fromEnum (P__.show (
    (
      product []
      )
  ))

t_662 :: [P__.Int]  -- Integer
t_662 = P__.map P__.fromEnum (P__.show (
    (
      product [42]
      )
  ))

t_665 :: [P__.Int]  -- Integer
t_665 = P__.map P__.fromEnum (P__.show (
    (
      product [1..10]
      )
  ))

t_668 :: [P__.Int]  -- Double
t_668 = P__.map P__.fromEnum (P__.show (
    (
      product [4.1, 2.0, 1.7]
      )
  ))

endless_671 :: [P__.Int]  -- Integer
endless_671 = [P__.length (P__.show (
    (
      product [1..]
      )
  ))]

io_971 :: IO ()  -- IO [Integer]
io_971 = (P__.>>= P__.print) (
  let
        f i acc = do { print i ; return $ i : acc }
  in
    (
      foldrM f [] [0..3]
      )
  )

io_1028 :: IO ()  -- IO [Integer]
io_1028 = (P__.>>= P__.print) (
  let
        f a e = do { print e ; return $ e : a }
  in
    (
      foldlM f [] [0..3]
      )
  )

io_1051 :: IO ()  -- IO ()
io_1051 = (
    (
      traverse_ print ["Hello", "world", "!"]
      )
  )

io_1071 :: IO ()  -- IO ()
io_1071 = (
    (
      for_ [1..4] print
      )
  )

io_1113 :: IO ()  -- IO ()
io_1113 = (
    (
      sequenceA_ [print "Hello", print "world", print "!"]
      )
  )

t_1144 :: [P__.Int]  -- Maybe String
t_1144 = P__.map P__.fromEnum (P__.show (
    (
      asum [Just "Hello", Nothing, Just "World"]
      )
  ))

t_1158 :: [P__.Int]  -- Maybe String
t_1158 = P__.map P__.fromEnum (P__.show (
    (
      msum [Just "Hello", Nothing, Just "World"]
      )
  ))

t_1170 :: [P__.Int]  -- [Integer]
t_1170 = P__.map P__.fromEnum (P__.show (
    (
      concat (Just [1, 2, 3])
      )
  ))

t_1173 :: [P__.Int]  -- [a]
t_1173 = P__.map P__.fromEnum (P__.show (
    (
      concat (Left 42)
      )
  ))

t_1176 :: [P__.Int]  -- [Integer]
t_1176 = P__.map P__.fromEnum (P__.show (
    (
      concat [[1, 2, 3], [4, 5], [6], []]
      )
  ))

t_1189 :: [P__.Int]  -- [Integer]
t_1189 = P__.map P__.fromEnum (P__.show (
    (
      concatMap (take 3) [[1..], [10..], [100..], [1000..]]
      )
  ))

t_1192 :: [P__.Int]  -- [Integer]
t_1192 = P__.map P__.fromEnum (P__.show (
    (
      concatMap (take 3) (Just [1..])
      )
  ))

t_1208 :: [P__.Int]  -- Bool
t_1208 = P__.map P__.fromEnum (P__.show (
    (
      and []
      )
  ))

t_1211 :: [P__.Int]  -- Bool
t_1211 = P__.map P__.fromEnum (P__.show (
    (
      and [True]
      )
  ))

t_1214 :: [P__.Int]  -- Bool
t_1214 = P__.map P__.fromEnum (P__.show (
    (
      and [False]
      )
  ))

t_1217 :: [P__.Int]  -- Bool
t_1217 = P__.map P__.fromEnum (P__.show (
    (
      and [True, True, False]
      )
  ))

t_1220 :: [P__.Int]  -- Bool
t_1220 = P__.map P__.fromEnum (P__.show (
    (
      and (False : repeat True) -- Infinite list [False,True,True,True,...
      )
  ))

