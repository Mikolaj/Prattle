{-# LANGUAGE GHC2024 #-}
-- | The sets of the logic as `Data.Set`, for a program whose measures return
-- these.
module LiquidSets where

import Data.Map (Map)
import Data.Map qualified as Map
import Data.Set (Set)
import Data.Set qualified as Set
import Liquid (Comes (..), Same (..))

elements_ :: Ord a => [a] -> Set a
elements_ = Set.fromList

union_, both_, without_ :: Ord a => Set a -> Set a -> Set a
union_ = Set.union
both_ = Set.intersection
without_ = Set.difference

isIn_ :: Ord a => a -> Set a -> Bool
isIn_ = Set.member

withElement :: Ord a => a -> Set a -> Set a
withElement = Set.insert

within_ :: Ord a => Set a -> Set a -> Bool
within_ = Set.isSubsetOf

single_ :: a -> Set a
single_ = Set.singleton

noElements :: Set a -> Bool
noElements = Set.null

empty_ :: Int -> Set a
empty_ _ = Set.empty

instance Comes a => Comes (Set a) where comes s = comes (Set.toList s)
instance (Comes k, Comes a) => Comes (Map k a) where comes m = comes (Map.toList m)
instance Same a => Same (Set a) where same s t = same (Set.toList s) (Set.toList t)
instance (Same k, Same a) => Same (Map k a) where same m n = same (Map.toList m) (Map.toList n)
