-- | Functions over `Num`: functions of the program for any instance, at `Int`
-- and at `Natural`, where a subtraction may throw; and `fromIntegral` and
-- `even` of the library.
module Numbers where
import Numeric.Natural (Natural)

-- | For any instance.
total :: Num a => [a] -> a
total [] = 0
total (x : xs) = x + total xs

-- | For any instance: it has no value where the subtraction throws.
less :: Num a => a -> a -> a
less x y = x - y

totalInt :: [Int] -> Int
totalInt = total

totalNatural :: [Natural] -> Natural
totalNatural = total

lessInt :: Int -> Int -> Int
lessInt = less

lessNatural :: Natural -> Natural -> Natural
lessNatural = less

-- | This has no argument, and the theorem has no premise.
closedLess :: Natural
closedLess = less 7 3

wide :: Int -> Integer
wide = fromIntegral

narrow :: Integer -> Int
narrow = fromIntegral

isEven :: Int -> Bool
isEven = even
