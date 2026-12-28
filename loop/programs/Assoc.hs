-- | A map from `Int` as a list of pairs, in ascending order of the keys, with
-- each key once. The functions have the same names as in `Data.Map`.
module Assoc where

import Prelude hiding (lookup)

type Map a = [(Int, a)]

lookup :: Int -> Map a -> Maybe a
lookup _ [] = Nothing
lookup k ((j, x) : m) = case compare k j of { LT -> Nothing; EQ -> Just x; GT -> lookup k m }

findWithDefault :: a -> Int -> Map a -> a
findWithDefault none k m = case lookup k m of { Nothing -> none; Just x -> x }

member, notMember :: Int -> Map a -> Bool
member k m = case lookup k m of { Nothing -> False; Just _ -> True }
notMember k m = not (member k m)

keys :: Map a -> [Int]
keys = map fst

elems :: Map a -> [a]
elems = map snd

insert :: Int -> a -> Map a -> Map a
insert = insertWith const

-- | Where the key is already there, the new value is the function applied to
-- the given value and the old one.
insertWith :: (a -> a -> a) -> Int -> a -> Map a -> Map a
insertWith _ k x [] = [(k, x)]
insertWith f k x ((j, y) : m) = case compare k j of
  LT -> (k, x) : (j, y) : m
  EQ -> (k, f x y) : m
  GT -> (j, y) : insertWith f k x m

-- | Where both have a key, the value of the first one is used.
union :: Map a -> Map a -> Map a
union m n = foldl' (\both (k, x) -> insert k x both) n m

-- | If several pairs have the same key, the last one is used.
fromList :: [(Int, a)] -> Map a
fromList = fromListWith const

fromListWith :: (a -> a -> a) -> [(Int, a)] -> Map a
fromListWith f = foldl' (\m (k, x) -> insertWith f k x m) []
