-- | End-of-term grades: a line for each pupil and one for the class.
module ClassReport (classReport) where

import Data.Char (isDigit)
import Data.List (delete, minimumBy)
import Data.Ord (comparing)

-- | A test: its full points and its weight.
type Test = (Integer, Integer)

-- | What one mark of a pupil says.
data Mark = Points Rational | Excused | Bad

-- | A mark that counts: its share of the full points, from 0 to 1,
-- and the weight of its test.
data Counted = Counted { share :: Rational, weight :: Integer }
  deriving Eq

-- | What a pupil gets. The result is in percent and unrounded.
data Outcome = CheckMark Int | NoMarks | Result Rational

classReport :: [(Integer, Integer)] -> [(String, [String])] -> [String]
classReport tests pupils =
  [name ++ ": " ++ showOutcome outcome | (name, outcome) <- outcomes]
  ++ ["Class: " ++ showClass [result | (_, Result result) <- outcomes]]
  where
    outcomes = [(name, judge tests marks) | (name, marks) <- pupils]

showOutcome :: Outcome -> String
showOutcome (CheckMark place) = "check mark " ++ show place
showOutcome NoMarks = "no marks"
showOutcome (Result result) = showPercent result ++ " " ++ grade (rounded result)

showClass :: [Rational] -> String
showClass [] = "none"
showClass results = showPercent (sum results / fromIntegral (length results))

showPercent :: Rational -> String
showPercent percent = show (rounded percent) ++ "%"

-- | The nearest whole number, halves up.
rounded :: Rational -> Integer
rounded x = floor (x + 1/2)

grade :: Integer -> String
grade percent
  | percent >= 90 = "A"
  | percent >= 80 = "B"
  | percent >= 65 = "C"
  | percent >= 50 = "D"
  | otherwise     = "F"

-- | The outcome of a pupil with these marks.
judge :: [Test] -> [String] -> Outcome
judge tests marks
  | place : _ <- badPlaces = CheckMark place
  | null counted           = NoMarks
  | otherwise              = Result (weightedPercent (strikeWorst counted))
  where
    -- The zip ends with the shorter list: marks beyond the last test are
    -- ignored, and those missing at the end are not counted, as if excused.
    -- The places are given before any test is left out.
    columns = [ (place, test, readMark mark)
              | (place, test, mark) <- zip3 [1 ..] tests marks
              , isUsed test ]
    badPlaces = [place | (place, _, Bad) <- columns]
    counted = [count test points | (_, test, Points points) <- columns]

isUsed :: Test -> Bool
isUsed (full, testWeight) = full >= 1 && testWeight >= 1

readMark :: String -> Mark
readMark "a" = Points 0
readMark "e" = Excused
readMark text = case span isDigit text of
  ("", _)        -> Bad
  (digits, "")   -> Points (number digits)
  (digits, ".5") -> Points (number digits + 1/2)
  _              -> Bad
  where
    number digits = fromInteger (read digits)

-- | Points above the full points count as full.
count :: Test -> Rational -> Counted
count (full, testWeight) points =
  Counted { share = min 1 (points / fromInteger full), weight = testWeight }

-- | Of four or more counted marks, strike out the one with the least share;
-- if equal, the one of smaller weight, then the earlier.
strikeWorst :: [Counted] -> [Counted]
strikeWorst counted
  -- deletes the first one that is equal to it
  | length counted >= 4 = delete worst counted
  | otherwise           = counted
  where
    worst = minimumBy (comparing share <> comparing weight) counted

-- | The weighted average of the shares, in percent. It needs at least one mark.
weightedPercent :: [Counted] -> Rational
weightedPercent counted =
  100 * sum [share c * fromInteger (weight c) | c <- counted]
      / fromInteger (sum (map weight counted))
