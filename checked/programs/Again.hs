module Again (best) where

import Numeric.Natural

-- the first list with the least head, out of the given one and the others; the
-- list that `first` takes apart is used again
best :: [Natural] -> [[Natural]] -> [Natural]
best b [] = b
best b (h : t) = if first h < first b then best h t else best b t

first :: [Natural] -> Natural
first (x : _) = x
