-- | Small callers of loops of GHC's library, so that a tree includes the hand
-- file of each loop.
module Loops where
import Numeric.Natural (Natural)

late :: Natural -> [Natural] -> [Natural]
late n = dropWhile (< n)

paired :: [Natural] -> [Bool] -> [(Natural, Bool)]
paired = zip

above :: Natural -> [Natural] -> [Natural]
above n = filter (> n)

backwards :: [Natural] -> [Natural]
backwards ns = reverse ns

before :: Natural -> [Natural] -> ([Natural], [Natural])
before n ns = break (== n) ns
