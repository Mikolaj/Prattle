-- | What the functions of `Lists` are for: `cut` gives two parts that together
-- are the list, the first as long as requested; `firsts` and `rest` are such
-- parts; `initial` is the part at the front that is below @n@; `added` adds
-- the numbers in pairs up to the end of the shorter list; `butLast` leaves
-- out the last character.
module ListsProps where

import Lists
import Say

-- | The length, as a number without an upper limit.
size :: [a] -> Integer
size [] = 0
size (_ : xs) = 1 + size xs

-- | @n@, but at most the length of the list and at least 0.
upTo :: Int -> Integer -> Integer
upTo n len = if n <= 0 then 0 else if toInteger n <= len then toInteger n else len

-- | The rest of the second list after the first one, if it begins with that.
after :: Eq a => [a] -> [a] -> Maybe [a]
after [] ys = Just ys
after (x : xs) (y : ys) = if x == y then after xs ys else Nothing
after _ [] = Nothing

-- | Whether the second list without some elements at its front is the first
-- one.
endOf :: String -> String -> Bool
endOf r xs = r == xs || case xs of { [] -> False; _ : ys -> endOf r ys }

allLow :: String -> Bool
allLow "" = True
allLow (c : s) = c <= 'm' && allLow s

negatives :: [Integer] -> [Integer]
negatives [] = []
negatives (x : xs) = (0 - x) : negatives xs

-- not proved: AnTT rejected the first draft, and the next one has not been run
p_cutParts :: Int -> [Bool] -> Say
p_cutParts n xs = case cut n xs of (a, b) -> is (a ++ b == xs) /\ is (size a == upTo n (size xs))

-- not proved: AnTT rejected the first draft, and the next one has not been run
p_firstsFront :: Int -> [Integer] -> Say
p_firstsFront n xs = is (size (firsts n xs) == upTo n (size xs)) /\ (case after (firsts n xs) xs of { Just _ -> is True; Nothing -> is False })

-- not proved: AnTT rejected the first draft, and the next one has not been run
p_restBack :: Int -> String -> Say
p_restBack n xs = is (endOf (rest n xs) xs) /\ is (size (rest n xs) == size xs - upTo n (size xs))

-- not proved: AnTT rejected the first draft, and the next one has not been run
p_initialStops :: String -> Say
p_initialStops s = is (allLow (initial s)) /\ (case after (initial s) s of { Just (c : _) -> is (c >= 'n'); Just "" -> is True; Nothing -> is False })

-- not proved: AnTT rejected the first draft, and the next one has not been run
p_addedBack :: [Integer] -> [Integer] -> Say
p_addedBack xs ys = (case after (added (added xs ys) (negatives ys)) xs of { Just _ -> is True; Nothing -> is False })
  /\ is (size (added xs ys) == (if size xs <= size ys then size xs else size ys))

-- not proved: AnTT rejected the first draft, and the next one has not been run
p_butLastBack :: String -> Char -> Say
p_butLastBack s c = is (butLast (s ++ [c]) == s)

-- | Each number of the first list minus the number at the same place in the
-- second list, up to the end of the shorter list.
lessEach :: [Integer] -> [Integer] -> [Integer]
lessEach (x : xs) (y : ys) = (x - y) : lessEach xs ys
lessEach _ _ = []

-- | Uses a subtraction that is not made from `added`: one made from it would
-- undo `added` even if `added` subtracted.
-- not proved: not attempted yet
p_addedLess :: [Integer] -> [Integer] -> Say
p_addedLess xs ys = case after (lessEach (added xs ys) xs) ys of { Just _ -> is True; Nothing -> is False }

-- | The letter at which it stops is tested explicitly, since a test seldom
-- draws it.
-- not proved: `p_initialStops` states it for every text
p_initialNamed :: Say
p_initialNamed = is (initial "mln" == "ml") /\ is (initial "no" == "")
