-- | Two nested loops and a caller: only for the kit.
module Two (outer, twice) where

twice :: [Int] -> [Int] -> Int
twice xs ys = up 0 xs
  where
    up :: Int -> [Int] -> Int
    up s [] = s
    up s (x : rest) = up (down s ys) rest
      where
        down :: Int -> [Int] -> Int
        down t [] = t
        down t (y : more) = if y == x then down (t + 1) more else down t more

outer :: [Int] -> Int
outer xs = twice xs xs + 1
