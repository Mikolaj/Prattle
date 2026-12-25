-- | What 'Lefts' should do, stated as equations that a wrong version does not
-- satisfy.
module LeftsProps where

import Data.Word (Word8)
import Lefts
import Numeric.Natural (Natural)
import Say

-- | The last digit counts once, everything before it ten times.
-- not proved: there is a draft, but AnTT has not checked it
p_digitsTypedOfLast :: [Word8] -> Word8 -> Say
p_digitsTypedOfLast ds d = is (digitsTyped True (ds ++ [d]) == digitsTyped True ds * 10 + fromIntegral d)

-- not proved: there is a draft, but AnTT has not checked it
p_digitsTypedWithoutFirst :: Word8 -> [Word8] -> Say
p_digitsTypedWithoutFirst d ds = is (digitsTyped False (d : ds) == digitsTyped True ds)

-- not proved: there is a draft, but AnTT has not checked it
p_digitsLooseAsTyped :: Bool -> [Word8] -> Say
p_digitsLooseAsTyped b ds = is (digitsLoose b ds == digitsTyped b ds)

-- not proved: there is a draft, but AnTT has not checked it
p_addedUpOfParts :: [Natural] -> [Natural] -> Say
p_addedUpOfParts xs ys = is (addedUp (xs ++ ys) == addedUp xs + addedUp ys)

-- not proved: there is a draft, but AnTT has not checked it
p_addedUpOfOne :: Natural -> Say
p_addedUpOfOne x = is (addedUp [x] == x)

-- not proved: there is a draft, but AnTT has not checked it
p_multipliedOfParts :: [Int] -> [Int] -> Say
p_multipliedOfParts xs ys = is (multiplied (xs ++ ys) == multiplied xs * multiplied ys)

-- not proved: there is a draft, but AnTT has not checked it
p_multipliedOfOne :: Int -> Say
p_multipliedOfOne x = is (multiplied [x] == x)

-- not proved: there is a draft, but AnTT has not checked it
p_sumAndCountOfNext :: Natural -> [Natural] -> Say
p_sumAndCountOfNext x xs = is (sumAndCount (x : xs) == (x + addedUp xs, 1 + snd (sumAndCount xs)))

-- | The other properties say what a digit adds, and what each number adds to
-- the count, but not what it is added to.
-- not proved: not attempted yet
p_startsAtNone :: Say
p_startsAtNone = is (digitsTyped True [] == 0) /\ is (digitsTyped False [] == 0) /\ is (sumAndCount [] == (0, 0))
