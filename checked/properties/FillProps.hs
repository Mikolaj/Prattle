-- | What `fill` is for: the lines have the words in their order, no line is
-- empty, each line fits or is one word, no line has room for the next word,
-- and no other way has fewer lines.
-- The first four together determine the result.
module FillProps where

import Fill (fill, takeLine)
import Numeric.Natural (Natural)
import Say

joined :: [[Natural]] -> [Natural]
joined [] = []
joined (l : ls) = l ++ joined ls

-- | The columns that a line takes, with one blank between two words.
columns :: [Natural] -> Natural
columns [] = 0
columns [w] = w
columns (w : ws) = w + 1 + columns ws

fits :: Natural -> [Natural] -> Bool
fits _ [] = False
fits _ [_] = True
fits width ws = columns ws <= width

allFit :: Natural -> [[Natural]] -> Bool
allFit _ [] = True
allFit width (l : ls) = fits width l && allFit width ls

full :: Natural -> [[Natural]] -> Bool
full width (l : (w : ws) : ls) = columns l + 1 + w > width && full width ((w : ws) : ls)
full _ _ = True

-- | The number of lines, as a `Natural`: `length` returns an `Int`, which is
-- below 0 from 2^63 lines on.
count :: [[Natural]] -> Natural
count [] = 0
count (_ : ls) = 1 + count ls

p_keepsWords :: Natural -> [Natural] -> Say
p_keepsWords width ws = is (joined (fill width ws) == ws)

p_linesFit :: Natural -> [Natural] -> Say
p_linesFit width ws = is (allFit width (fill width ws))

p_linesFull :: Natural -> [Natural] -> Say
p_linesFull width ws = is (full width (fill width ws))

p_fewestLines :: Natural -> [[Natural]] -> Say
p_fewestLines width other = is (allFit width other) ==> is (count (fill width (joined other)) <= count other)

-- refuted, which no test shows: it is false for 2^63 lines or more, where the `Int` that `length` returns is negative; no test can have that many, and `p_fewestLines` counts in `Natural`
p_fewestLinesInt :: Natural -> [[Natural]] -> Say
p_fewestLinesInt width other = is (allFit width other) ==> is (length (fill width (joined other)) <= length other)

p_takesFront :: Natural -> Natural -> [Natural] -> Say
p_takesFront width used ws = case takeLine width used ws of (line, rest) -> is (line ++ rest == ws)

-- | The words that are taken fit, if any are taken, and the next one does not.
p_takesAll :: Natural -> Natural -> [Natural] -> Say
p_takesAll width used ws = case takeLine width used ws of (line, rest) -> is (none line || taken used line <= width) /\ is (stuck width (taken used line) rest)

none :: [Natural] -> Bool
none ws = case ws of { [] -> True; _ : _ -> False }

stuck :: Natural -> Natural -> [Natural] -> Bool
stuck width n rest = case rest of { [] -> True; w : _ -> n + 1 + w > width }

-- | The columns that are used after these words, with a blank before each.
taken :: Natural -> [Natural] -> Natural
taken used [] = used
taken used (w : ws) = taken (used + 1 + w) ws
