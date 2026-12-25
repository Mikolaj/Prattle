-- | A loop that terminates only because of a function that it is given, and a
-- caller of it.
module Walk where

-- | The places after this one, as long as they are on a road of a hundred
-- places.
walk :: (Int -> Int) -> Int -> [Int]
walk next from = go from
  where
    go x = let y = next x in if 0 <= y && y < 100 then y : go y else []

sevens :: Int -> [Int]
sevens from = walk (\x -> x + 7) from
