-- | Functions that are total only because an `Int` is below 2^63: the missing
-- case never occurs.
module Edge (down, next) where

down :: Int -> Int
down n
  | n <= 0 = 0
  | n <= 9223372036854775807 = down (n - 1)

next :: Int -> Int
next n
  | n < 9223372036854775807 = n + 1
  | n <= 9223372036854775807 = n
