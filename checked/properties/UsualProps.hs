-- | What the functions of `Usual` are for: `summed` and `counted` of two lists
-- joined are the sums of the results for both, and for one element they are
-- the element and 1; `upto` has the numbers from 1 to its argument, in order;
-- `isYes` holds for one word.
module UsualProps where

import Numeric.Natural (Natural)
import Say
import Usual

has :: Int -> [Int] -> Bool
has _ [] = False
has k (x : xs) = k == x || has k xs

rising :: [Int] -> Bool
rising [] = True
rising (x : xs) = follows x xs && rising xs

follows :: Int -> [Int] -> Bool
follows _ [] = True
follows x (y : _) = x < y

-- not proved: AnTT rejected the first draft, and the next one has not been run
p_summedParts :: Natural -> [Natural] -> [Natural] -> Say
p_summedParts x xs ys = is (summed (xs ++ ys) == summed xs + summed ys) /\ is (summed [x] == x)

-- not proved: AnTT rejected the first draft, and the next one has not been run
p_countedParts :: Bool -> [Bool] -> [Bool] -> Say
p_countedParts b xs ys = is (counted (xs ++ ys) == counted xs + counted ys) /\ is (counted [b] == 1)

-- not proved: AnTT rejected the first draft, and the next one has not been run
p_uptoHas :: Int -> Int -> Say
p_uptoHas k n = tested (n < 1000) $ is (has k (upto n) == (1 <= k && k <= n))

-- not proved: AnTT rejected the first draft, and the next one has not been run
p_uptoRises :: Int -> Say
p_uptoRises n = tested (n < 1000) $ is (rising (upto n))

-- | That `isYes` does not hold for this text, unless it is the word "yes".
onlyYes :: String -> Bool
onlyYes s = not (isYes s) || s == "yes"

-- | The word, longer ones, and three that differ from it at one place.
-- not proved: AnTT rejected the first draft, and the next one has not been run
p_isYesOnly :: Char -> String -> Say
p_isYesOnly c s = is (isYes "yes") /\ is (onlyYes s) /\ is (onlyYes ("yes" ++ s)) /\ is (onlyYes (c : "es") && onlyYes ('y' : c : "s") && onlyYes ("ye" ++ [c]))

-- | The word partly or completely in capitals, with a text in front, and cut
-- short: `p_isYesOnly` covers these words, but its tests do not draw them.
-- not proved: `p_isYesOnly` states it for every text
p_isYesSpelled :: Bool -> Bool -> Bool -> Char -> String -> Say
p_isYesSpelled a b c d s = is (onlyYes [if a then 'Y' else 'y', if b then 'E' else 'e', if c then 'S' else 's']) /\ is (onlyYes (d : s ++ "yes")) /\ is (onlyYes "y") /\ is (onlyYes "ye")
