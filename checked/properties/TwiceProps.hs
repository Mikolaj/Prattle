-- | What the functions of `Twice` are for: `joined` puts one text after the
-- other and a 0 after the numbers, `around` puts an element at both ends,
-- `raised` adds 1 to each number, and `negated` negates each truth value.
module TwiceProps where

import Data.List (stripPrefix)
import Numeric.Natural (Natural)
import Say
import Twice

-- | Each number lowered by 1; there is no result if one is 0, which has no
-- number below it.
lowered :: [Natural] -> Maybe [Natural]
lowered [] = Just []
lowered (n : ns) = if n == 0 then Nothing else case lowered ns of { Just ms -> Just (n - 1 : ms); Nothing -> Nothing }

-- | Whether two lists have the same length and differ at each place.
allDiffer :: [Bool] -> [Bool] -> Bool
allDiffer [] [] = True
allDiffer (a : as) (b : bs) = a /= b && allDiffer as bs
allDiffer _ _ = False

-- not proved: the proposition that the tool `says` prints for `p_aroundTurned` is not accepted by AnTT, and with it the module of all four
p_joinedParts :: String -> String -> [Natural] -> Say
p_joinedParts s t ns = case joined s t ns of (u, ms) -> (case stripPrefix s u of { Just v -> is (v == t); Nothing -> is False }) /\ is (reverse ms == 0 : reverse ns)

-- | Elements are distinguished by a function that gives a number for each; it
-- may be any function.
-- not proved: the proposition that the tool `says` prints for `p_aroundTurned` is not accepted by AnTT, and with it the module of all four
p_aroundTurned :: (a -> Natural) -> [a] -> a -> Say
p_aroundTurned f xs x = is (map f (reverse (around xs x)) == map f (around (reverse xs) x)) /\ (case around xs x of { y : ys -> is (f y == f x) /\ is (map f ys == map f xs ++ [f x]); [] -> is False })

-- not proved: the proposition that the tool `says` prints for `p_aroundTurned` is not accepted by AnTT, and with it the module of all four
p_raisedBack :: [Natural] -> Say
p_raisedBack ns = case lowered (raised ns) of { Just ms -> is (ms == ns); Nothing -> is False }

-- not proved: the proposition that the tool `says` prints for `p_aroundTurned` is not accepted by AnTT, and with it the module of all four
p_negatedDiffers :: [Bool] -> Say
p_negatedDiffers bs = is (allDiffer bs (negated bs))
