-- | Cases where GHC has a value and the machine deliberately has none. A
-- function that builds an exception has no value here, since GHC's
-- constructor has three fields, which a pattern can extract. With a
-- constructor without fields the machine would give the first argument
-- instead of the last one.
module Weaker where

import GHC.Exception (SomeException (..), errorCallException)

t_taken, t_error, t_undefined :: [Int]
t_taken = [last' 1 2 3 4]
t_error = [error "it throws"]
t_undefined = [undefined]

last' :: Int -> Int -> Int -> Int -> Int
last' _ _ _ d = case errorCallException "x" of SomeException _ -> d
