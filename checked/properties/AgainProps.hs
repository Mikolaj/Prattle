-- | What `best` is for: from lists that are not empty it returns the first one
-- with the least head. `best` has no value if a list is empty, so the lists
-- are made from pairs.
-- free up to 36: best: the only input with an empty list that has a result is `best [] []`, and `best` is not meant for a list without a head
module AgainProps where

import Again
import Numeric.Natural (Natural)
import Say

type Full = (Natural, [Natural])

lists' :: [Full] -> [[Natural]]
lists' [] = []
lists' ((x, xs) : hs) = (x : xs) : lists' hs

picked :: Full -> [Full] -> [Natural]
picked (x, xs) hs = best (x : xs) (lists' hs)

-- | The list picked from these; the empty list if there are none.
pickedOf :: [Full] -> [Natural]
pickedOf [] = []
pickedOf (b : hs) = picked b hs

-- | Whether this list has a head that is not above the head of any of these.
least :: [Natural] -> [Full] -> Bool
least _ [] = True
least [] (_ : _) = False
least (m : ms) ((x, _) : hs) = m <= x && least (m : ms) hs

among' :: [Natural] -> [Full] -> Bool
among' _ [] = False
among' b ((x, xs) : hs) = b == x : xs || among' b hs

-- | The lists with @n@ added to each head.
raised :: Natural -> [Full] -> [Full]
raised _ [] = []
raised n ((x, xs) : hs) = (n + x, xs) : raised n hs

p_leastHead :: Full -> [Full] -> Say
p_leastHead b hs = is (least (picked b hs) (b : hs))

p_oneOfThem :: Full -> [Full] -> Say
p_oneOfThem b hs = is (among' (picked b hs) (b : hs))

-- | The lists before it have a larger head, those after it one that is not
-- smaller.
p_firstOfThem :: [Full] -> Natural -> [Natural] -> [Full] -> Say
p_firstOfThem before x xs after = is (pickedOf (raised (x + 1) before ++ (x, xs) : raised x after) == x : xs)
