-- | The result of `show` for numbers, truth values, lists, and a type with a
-- derived instance.
module Shown where

shownInt :: Int -> String
shownInt n = show n

shownBool :: Bool -> String
shownBool b = show b

shownInts :: [Int] -> String
shownInts ns = show ns

data Colour = Red | Green | Mixed Int Int
  deriving (Show, Eq)

shownColour :: Colour -> String
shownColour c = show c
