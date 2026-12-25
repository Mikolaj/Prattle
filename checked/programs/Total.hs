module Total (total) where

import Numeric.Natural (Natural)

total :: [Natural] -> Natural
total xs = foldr (\x rest -> x + rest) 0 xs
