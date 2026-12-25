-- | A lift with a top floor: the floor that it reaches after these buttons.
module Lift (Button (..), ride) where

data Button = Up | Down | Stay

ride :: Int -> [Button] -> Int
ride top buttons = go 0 buttons
  where
    go :: Int -> [Button] -> Int
    go floor [] = floor
    go floor (Up : rest)
      | floor < top = go (floor + 1) rest
      | otherwise = go floor rest
    go floor (Down : rest)
      | floor > 0 = go (floor - 1) rest
      | otherwise = go floor rest
    go floor (Stay : rest) = go floor rest
