-- | What the functions of `Loops` are for: `late` leaves out what is below its
-- number at the front and nothing else; `paired` pairs two lists place by
-- place, up to the end of the shorter one; `above` keeps what is above its
-- number, `backwards` reverses a list, and `before` splits one where its
-- number first occurs.
module LoopsProps where

import Loops
import Numeric.Natural (Natural)
import Say

-- | Whether the second list without some elements at its front, each below @n@,
-- is the first one.
lessFront :: Natural -> [Natural] -> [Natural] -> Bool
lessFront n ys xs = xs == ys || case xs of { [] -> False; x : r -> x < n && lessFront n ys r }

lefts :: [(Natural, Bool)] -> [Natural]
lefts [] = []
lefts ((x, _) : ps) = x : lefts ps

rights :: [(Natural, Bool)] -> [Bool]
rights [] = []
rights ((_, y) : ps) = y : rights ps

-- not proved: there is a draft, but AnTT has not checked it
p_lateStarts :: Natural -> [Natural] -> Say
p_lateStarts n xs = case late n xs of { [] -> is True; y : _ -> is (n <= y) }

-- not proved: there is a draft, but AnTT has not checked it
p_lateKeeps :: Natural -> [Natural] -> Say
p_lateKeeps n xs = is (lessFront n (late n xs) xs)

-- not proved: there is a draft, but AnTT has not checked it
p_pairedBack :: [(Natural, Bool)] -> Say
p_pairedBack ps = is (lefts (paired (lefts ps) (rights ps)) == lefts ps) /\ is (rights (paired (lefts ps) (rights ps)) == rights ps)

-- not proved: there is a draft, but AnTT has not checked it
p_pairedShorter :: [(Natural, Bool)] -> [Natural] -> [Bool] -> Say
p_pairedShorter ps xs ys = is (lefts (paired (lefts ps ++ xs) (rights ps)) == lefts ps) /\ is (rights (paired (lefts ps) (rights ps ++ ys)) == rights ps)

-- | The other half of each pair, where one list is longer.
-- not proved: not attempted yet
p_pairedOther :: [(Natural, Bool)] -> [Natural] -> [Bool] -> Say
p_pairedOther ps xs ys = is (rights (paired (lefts ps ++ xs) (rights ps)) == rights ps) /\ is (lefts (paired (lefts ps) (rights ps ++ ys)) == lefts ps)

-- not proved: not attempted yet
p_above_members :: Natural -> Natural -> [Natural] -> Say
p_above_members m n ns = is (count m (above n ns) == (if m > n then count m ns else 0))

-- not proved: not attempted yet
p_above_in_place :: Natural -> [Natural] -> [Natural] -> Say
p_above_in_place n ms ns = is (above n (ms ++ ns) == above n ms ++ above n ns)

-- not proved: not attempted yet
p_backwards_twice :: [Natural] -> Say
p_backwards_twice ns = is (backwards (backwards ns) == ns)

-- not proved: not attempted yet
p_backwards_append :: [Natural] -> [Natural] -> Say
p_backwards_append ms ns = is (backwards (ms ++ ns) == backwards ns ++ backwards ms)

-- not proved: not attempted yet
p_before_parts :: Natural -> [Natural] -> Say
p_before_parts n ns = case before n ns of
  (xs, ys) -> is (xs ++ ys == ns) /\ is (notElem n xs) /\ is (take 1 ys == [n | elem n ns])

count :: Natural -> [Natural] -> Int
count m ns = length (filter (== m) ns)
