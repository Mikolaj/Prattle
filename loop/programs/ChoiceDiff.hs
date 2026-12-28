-- | A program with more than one right answer: it computes a shortest edit
-- script from one text to another, of which there may be many. There are two
-- prototypes that take any of them, a judge that says whether a script is
-- right, two fast programs, and a wrong version, which was meant to give the
-- same scripts as one of these.
module ChoiceDiff where

import Assoc (Map)
import Assoc qualified as Map
import Data.List (scanl')
import Numeric.Natural (Natural)

-- | Only equality matters for the lines of a text, so a line is a number here.
type Line = Natural

data Step = First Line | Second Line | Both Line deriving Eq

edits :: [Step] -> Int
edits s = length [() | step <- s, isEdit step]

isEdit :: Step -> Bool
isEdit step = case step of { Both _ -> False; _ -> True }

-- | The prototype: a line of the first text is removed, or one of the second is
-- added, or equal lines are kept.
diff :: [Line] -> [Line] -> [Step]
diff [] ys = map Second ys
diff xs [] = map First xs
diff (x : xs) (y : ys) = foldr shorter one [Both x : diff xs ys | x == y]
  where
    one = shorter (First x : diff xs (y : ys)) (Second y : diff (x : xs) ys)

shorter :: [Step] -> [Step] -> [Step]
shorter p q = case compare (edits p) (edits q) of
  LT -> p
  GT -> q
  EQ -> anyOf p q

-- | Either is fine. This one takes the first.
anyOf :: [Step] -> [Step] -> [Step]
anyOf p _ = p

-- | The version that one would write first: equal lines are kept at once. That
-- is right, but it leaves fewer choices.
greedy :: [Line] -> [Line] -> [Step]
greedy [] ys = map Second ys
greedy xs [] = map First xs
greedy (x : xs) (y : ys)
  | x == y = Both x : greedy xs ys
  | otherwise = shorter (First x : greedy xs (y : ys)) (Second y : greedy (x : xs) ys)

judge :: [Line] -> [Line] -> [Step] -> Bool
judge xs ys s = s `elem` scripts xs ys && all ((edits s <=) . edits) (scripts xs ys)

scripts :: [Line] -> [Line] -> [[Step]]
scripts [] ys = [map Second ys]
scripts xs [] = [map First xs]
scripts (x : xs) (y : ys) = [Both x : s | x == y, s <- scripts xs ys]
  ++ map (First x :) (scripts xs (y : ys)) ++ map (Second y :) (scripts (x : xs) ys)

-- | How many lines of the first text have been used, what is left of both
-- texts, and the script so far in reverse order.
data Point = Point !Int [Line] [Line] [Step]

-- | Myers: after n iterations, the furthest point with n edits on each
-- diagonal.
fast :: [Line] -> [Line] -> [Step]
fast as bs = go [(0, slide (Point 0 as bs []))]
  where
    go :: Map Point -> [Step]
    go front = case [s | Point _ [] [] s <- Map.elems front] of
      s : _ -> reverse s
      [] -> go (Map.fromListWith further (concatMap edit front))
    edit (k, Point i xs ys s) = [(k + 1, slide (Point (i + 1) xs' ys (First x : s))) | x : xs' <- [xs]]
      ++ [(k - 1, slide (Point i xs ys' (Second y : s))) | y : ys' <- [ys]]
    further p@(Point i _ _ _) q@(Point j _ _ _) = if i > j then p else q
    slide (Point i (x : xs) (y : ys) s) | x == y = slide (Point (i + 1) xs ys (Both x : s))
    slide p = p

-- | Hirschberg: needs memory for only one row. The first text is split in the
-- middle, and the second where the total cost of both parts is least.
halves :: [Line] -> [Line] -> [Step]
halves [] ys = map Second ys
halves [x] ys = case break (== x) ys of
  (before, y : after) -> map Second before ++ Both y : map Second after
  _ -> First x : map Second ys
halves xs ys = halves a c ++ halves b d
  where
    (a, b) = splitAt (length xs `div` 2) xs
    (_, cut) = minimum (zip (zipWith (+) (row a ys) (reverse (row (reverse b) (reverse ys)))) [0 ..])
    (c, d) = splitAt cut ys

-- | The number of edits from a text to each prefix of the other.
row :: [Line] -> [Line] -> [Int]
row xs ys = foldl' next [0 .. length ys] xs
  where
    next above x = case above of
      [] -> []
      corner : _ -> scanl' cell (corner + 1) (zip3 ys above (drop 1 above))
        where
          cell l (y, c, u) = if x == y then c else 1 + min l u

-- | What has to hold for every two texts; of long texts only the beginning is
-- used, since the prototypes and the judge try all scripts.
allRight :: [Line] -> [Line] -> Bool
allRight as bs = all (judge xs ys) [diff xs ys, greedy xs ys, fast xs ys, halves xs ys]
  where
    xs = take 5 as
    ys = take 5 bs

-- ---- a wrong version

-- | The prototype with one rule for the choice, which was meant to give the
-- script of `fast` for every two texts. From a b b to b b c b, as numbers
-- from [0, 1, 1] to [1, 1, 2, 1], it does not: `fast` removes a, keeps b b
-- and adds c b, and this one adds b, removes a, keeps b, adds c and keeps
-- b. Both scripts are right, with three edits.
diffWrong :: [Line] -> [Line] -> [Step]
diffWrong [] ys = map Second ys
diffWrong xs [] = map First xs
diffWrong (x : xs) (y : ys) = foldr shorterWrong one [Both x : diffWrong xs ys | x == y]
  where
    one = shorterWrong (First x : diffWrong xs (y : ys)) (Second y : diffWrong (x : xs) ys)

shorterWrong :: [Step] -> [Step] -> [Step]
shorterWrong p q = case compare (edits p) (edits q) of
  LT -> p
  GT -> q
  EQ -> if oneChooser p q then p else q

-- | Whether the first script is preferred: comparing the edits from the end,
-- the script whose last different edit removes a line; if the edits are the
-- same, the one that keeps lines earlier.
oneChooser :: [Step] -> [Step] -> Bool
oneChooser p q = key p <= key q
  where
    key s = (reverse [case step of { Second _ -> True; _ -> False } | step <- s, isEdit step], map isEdit s)

-- | Whether the two give the same script: they do not for the two texts above.
sameScript :: [Line] -> [Line] -> Bool
sameScript xs ys = diffWrong xs ys == fast xs ys
