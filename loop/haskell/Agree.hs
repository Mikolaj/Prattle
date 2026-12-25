{-# LANGUAGE GHC2024 #-}
-- | Compares two values of which one may be an exception. This is only for runs
-- by GHC: no claim that Prattle reads uses it.
module Agree (agree, full) where

import Control.Exception (SomeException, evaluate, try)
import System.IO.Unsafe (unsafePerformIO)

-- | The value, if everything in it that `==` inspects can be evaluated.
outcome :: Eq a => a -> Maybe a
outcome x = unsafePerformIO (either (\e -> const Nothing (e :: SomeException)) (const (Just x)) <$> try (evaluate (x == x)))
{-# NOINLINE outcome #-}

-- | @agree x y@: where y has a value, x has the same one.
agree :: Eq a => a -> a -> Bool
agree x y = case outcome y of
  Nothing -> True
  Just v -> outcome x == Just v

-- | @full x y@: where x has a value, y has one.
full :: Eq a => a -> a -> Bool
full x y = case (outcome x, outcome y) of
  (Just _, Nothing) -> False
  _ -> True
