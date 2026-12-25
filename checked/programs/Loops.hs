-- | Callers of `dropWhile`, with a function that is written here, and of `zip`.
module Loops where
import Numeric.Natural (Natural)

late :: Natural -> [Natural] -> [Natural]
late n = dropWhile (< n)

paired :: [Natural] -> [Bool] -> [(Natural, Bool)]
paired = zip
