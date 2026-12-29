-- | Functions at which three provers, who had only the public documents, got
-- stuck: the kit once refused them, or printed a clause for them that AnTT
-- refuses. `checked/tests/written.sh provers` has the tool write their files
-- with nothing by hand and compares each plain function with GHC. Those that
-- are still refused are in `checked/refused/Refused.hs`.
module Stopped where

import Data.Either (rights)
import Data.List (genericLength, genericTake, inits, insertBy, sort)

-- A function over a data type with a type variable, called at closed types.
mistake :: Either Bool a -> Maybe Bool
mistake (Left r) = Just r
mistake _ = Nothing

mistakes :: [Either Bool Integer] -> Either Bool String -> [Maybe Bool]
mistakes xs y = mistake y : map mistake xs

-- The same over a type that contains itself, directly and in a list.
data Tree a = Leaf | Node (Tree a) a (Tree a)

size :: Tree a -> Integer
size Leaf = 0
size (Node l _ r) = size l + 1 + size r

sizes :: Tree Integer -> Tree String -> Integer
sizes x y = size x + size y

data Many a = Many a [Many a]

top :: Many a -> a
top (Many a _) = a

tops :: Many Integer -> Many String -> (Integer, String)
tops x y = (top x, top y)

-- A data type of GHC's library that no signature here names: `inits` passes it
-- to `map` and `scanl'`.
starts :: [Integer] -> [[Integer]]
starts xs = inits xs

-- `sum` passes on the `+` of an instance; `genericLength` gets the whole
-- instance.
average :: [(String, Integer)] -> (Integer, Integer)
average xs = (sum (map snd xs), genericLength xs)

-- The scrutinee is the result of a function that takes an instance.
firstOf :: Integer -> [Integer] -> Integer
firstOf n xs = case genericTake n xs of
  x : _ -> x
  [] -> 0

-- A function that is passed on inside another one: the order in `insertBy`, and
-- that in `foldr`.
largest :: Integer -> [Integer] -> [Integer]
largest n xs = genericTake (n - sum xs) (foldr (insertBy (\a b -> compare b a)) [] xs)

-- A loop that has no file: `start.sh` has to report this, since `put.sh` tries
-- for minutes.
ordered :: [Integer] -> [Integer]
ordered xs = sort xs

-- Loops of GHC's library that have a file in `checked/library/`, each at two
-- types: a type written into one of these files fits at most one use.
inserted :: Integer -> [Integer] -> String -> ([Integer], String)
inserted n ns s = (insertBy compare n ns, insertBy (\a b -> compare b a) 'c' s)

rightOnes :: [Either Bool Integer] -> [Either Integer String] -> ([Integer], [String])
rightOnes xs ys = (rights xs, rights ys)

taken :: Integer -> [Integer] -> Int -> String -> ([Integer], String)
taken n xs k s = (genericTake n xs, genericTake k s)

counted :: [Integer] -> String -> (Integer, Int)
counted xs s = (genericLength xs, genericLength s)
