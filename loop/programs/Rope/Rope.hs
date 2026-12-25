{-# LANGUAGE GHC2024 #-}
-- | Weights on a rope: `Int`, and a type that contains itself.
module Rope (Rope (..), weight, above) where

data Rope = End | Hang Int Rope deriving (Eq, Show)

-- | The sum of the weights, of which only the lowest 64 bits are kept.
weight :: Rope -> Int
weight End = 0
weight (Hang w r) = w + weight r

-- | The weights that are more than a limit.
above :: Int -> Rope -> Rope
above _ End = End
above n (Hang w r) = if n < w then Hang w (above n r) else above n r
