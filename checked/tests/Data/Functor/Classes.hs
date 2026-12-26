-- | A module of the program with the name of a module of `base`, which GHC's
-- `transformers` uses. See Packages.hs.
module Data.Functor.Classes where

eq1 :: a -> b -> c -> d -> Bool
eq1 _ _ _ _ = True

next :: Int -> Int
next n = n + 1
