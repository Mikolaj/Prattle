{-# LANGUAGE GHC2024 #-}
-- | Names that the plugin recognises by their spelling, given to functions of
-- the program, and strict fields beside equalities and dictionaries.
module Spelled where

-- | GHC generates the name `ds` for the pair two lines below, and puts it
-- before this `ds`, which needs it.
ds, t_left, t_right :: [Int]
ds = if null t_left then [] else [7]
(t_left, t_right) = both 5

-- | A call, so that GHC's simple optimiser does not take the pair apart and
-- `ds` stays.
both :: Int -> ([Int], [Int])
both n = ([n], [n + 1])

patError, recSelError :: Int -> [Int]
patError n = [n + 1]
recSelError n = [n * 2]

t_own, t_own2 :: [Int]
t_own = patError 2
t_own2 = recSelError 4

data Typed a where
  Number :: !Int -> Typed Int
  Truth :: !Bool -> Typed Bool

value :: Typed a -> a
value (Number n) = n
value (Truth b) = b

t_typed, t_typedBad, t_dictionary :: [Int]
t_typed = [value (Number (2 + 3))]
t_typedBad = case Number (2 `quot` 0) of Number _ -> [7]

data Shown where
  Shown :: Show a => a -> !Int -> Shown

t_dictionary = case Shown True (1 + 1) of Shown _ n -> [n]

-- | The method names of the two instances are chosen so that one of them is
-- equal to another one with a number added.
class Shape a where area, area_2 :: a -> Int
newtype Square = Square Int
newtype Strip = Strip Int
instance Shape Square where { area (Square n) = n * n; area_2 (Square n) = n + 1 }
instance Shape Strip where { area (Strip n) = n; area_2 (Strip n) = n + 2 }

t_methods :: [Int]
t_methods = [area (Square 5), area_2 (Square 5), area (Strip 5), area_2 (Strip 5)]
