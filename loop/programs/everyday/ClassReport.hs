-- | End-of-term grades of a class: a line for each pupil, then one for the
-- class. What the comments put in quotation marks is quoted from the wish.
module ClassReport
  ( classReport
    -- * The parts of the program
  , Result (..), Entry (..), Mark (..), Weighted (..), Fraction (..)
  , reportLines, pupilLine, classLine, grade
  , resultOf, entriesFrom, readMark, numberFrom, shareInPercent
  , strikeWorst, allButWorst, worseThan
  , averageOf, weightedSum, compareFractions, rounded
  , percentText, decimal, decimalDigit
  ) where

import Data.Char (isDigit, ord)

-- | The full points and the weight of each test, and the pupils with their
-- marks, give the lines of the report.
classReport :: [(Integer, Integer)] -> [(String, [String])] -> [String]
classReport tests pupils = reportLines results (classLine classAverage)
  where
    results = [(name, resultOf tests marks) | (name, marks) <- pupils]
    -- "the plain average of the unrounded results": all weights are 1.
    classAverage =
      averageOf [Weighted 1 percent | (_, Percent percent) <- results]

-- * The lines

-- | The lines of the pupils, in "the pupils' order", and then the last line.
reportLines :: [(String, Result)] -> String -> [String]
reportLines ((name, result) : results) lastLine =
  pupilLine name result : reportLines results lastLine
reportLines [] lastLine = [lastLine]

pupilLine :: String -> Result -> String
pupilLine name result = name ++ ": " ++ case result of
  CheckMark place -> "check mark " ++ decimal place
  NoMarks -> "no marks"
  Percent percent -> percentText percent ++ " " ++ grade (rounded percent)

classLine :: Maybe Fraction -> String
classLine Nothing = "Class: none"
classLine (Just percent) = "Class: " ++ percentText percent

-- | The grade for a percentage, "judged after rounding".
grade :: Integer -> String
grade percent
  | percent >= 90 = "A"
  | percent >= 80 = "B"
  | percent >= 65 = "C"
  | percent >= 50 = "D"
  | otherwise = "F"

-- * The result of a pupil

data Result
  = CheckMark Integer  -- ^ the place of the first bad mark
  | NoMarks            -- ^ no mark is counted
  | Percent Fraction   -- ^ the weighted average, not rounded

resultOf :: [(Integer, Integer)] -> [String] -> Result
resultOf tests marks
  | firstBad : _ <- [place | Entry place _ _ Bad <- entries] =
      CheckMark firstBad
  | otherwise = case averageOf (strikeWorst counted) of
      Nothing -> NoMarks
      Just percent -> Percent percent
  where
    entries = entriesFrom 1 tests marks
    counted = [ Weighted weight (shareInPercent full halves)
              | Entry _ full weight (HalfPoints halves) <- entries ]

-- | A mark that matters: its place in the pupil's list, the full points and
-- the weight of its test, both at least 1, and the mark.
data Entry = Entry Integer Integer Integer Mark

-- | The entries for the tests and marks from the given place on. A test where
-- the full points or the weight "is below 1 is left out, with its column of
-- marks"; the places still count that column. The end of the marks excuses
-- from the other tests, and the end of the tests drops the other marks.
entriesFrom :: Integer -> [(Integer, Integer)] -> [String] -> [Entry]
entriesFrom place ((full, weight) : tests) (mark : marks)
  | full < 1 || weight < 1 = others
  | otherwise = Entry place full weight (readMark mark) : others
  where
    others = entriesFrom (place + 1) tests marks
entriesFrom _ _ _ = []

data Mark
  = HalfPoints Integer  -- ^ the points times 2, a whole number
  | Excused
  | Bad

-- | A mark is "one or more digits", perhaps followed by .5, or an a for
-- "absent and counts as 0 points", or an e for "excused and not counted".
readMark :: String -> Mark
readMark "a" = HalfPoints 0
readMark "e" = Excused
readMark mark = case break (not . isDigit) mark of
  ("", _) -> Bad
  (digits, "") -> HalfPoints (2 * numberFrom 0 digits)
  (digits, ".5") -> HalfPoints (2 * numberFrom 0 digits + 1)
  _ -> Bad

-- | The number that results from writing the digits after the number so far.
numberFrom :: Integer -> String -> Integer
numberFrom soFar (c : cs) =
  numberFrom (10 * soFar + fromIntegral (ord c - ord '0')) cs
numberFrom soFar [] = soFar

-- | The share of the full points that the half points make up, in percent,
-- where "points above the full points count as full".
shareInPercent :: Integer -> Integer -> Fraction
shareInPercent full halves = Over (100 * min halves (2 * full)) (2 * full)

-- * Striking out the worst mark

-- | "With four or more counted marks the worst is struck out."
strikeWorst :: [Weighted] -> [Weighted]
strikeWorst counted
  | length counted >= 4, first : others <- counted = allButWorst first others
  | otherwise = counted

-- | All marks but the worst, given the worst of those seen so far and the
-- marks after them. Of equally bad ones the earlier stays the worst.
allButWorst :: Weighted -> [Weighted] -> [Weighted]
allButWorst worst (mark : marks)
  | mark `worseThan` worst = worst : allButWorst mark marks
  | otherwise = mark : allButWorst worst marks
allButWorst _ [] = []

-- | Worse "by share of the full points; if equal, the one of smaller weight".
worseThan :: Weighted -> Weighted -> Bool
worseThan (Weighted weight1 share1) (Weighted weight2 share2) =
  case compareFractions share1 share2 of
    LT -> True
    EQ -> weight1 < weight2
    GT -> False

-- * Averages

-- | A weight, at least 1, and the value that has it.
data Weighted = Weighted Integer Fraction

-- | A numerator over a denominator, which is at least 1.
data Fraction = Over Integer Integer

-- | The weighted average, if there is any value.
averageOf :: [Weighted] -> Maybe Fraction
averageOf [] = Nothing
averageOf values = Just (Over n (d * weights))
  where
    Over n d = weightedSum values
    weights = foldr (+) 0 [weight | Weighted weight _ <- values]

-- | The sum of the values, each times its weight.
weightedSum :: [Weighted] -> Fraction
weightedSum [] = Over 0 1
weightedSum (Weighted weight (Over a b) : values) =
  Over (weight * a * d + c * b) (b * d)
  where
    Over c d = weightedSum values

compareFractions :: Fraction -> Fraction -> Ordering
compareFractions (Over a b) (Over c d) = compare (a * d) (c * b)

-- | "rounded to a whole number, halves up", which is a / b + 1 / 2 rounded
-- down.
rounded :: Fraction -> Integer
rounded (Over a b) = div (2 * a + b) (2 * b)

-- * Writing numbers

percentText :: Fraction -> String
percentText percent = decimal (rounded percent) ++ "%"

-- | The decimal digits of a number that is not negative.
decimal :: Integer -> String
decimal n
  | n < 10 = [decimalDigit n]
  | otherwise = decimal (div n 10) ++ [decimalDigit (mod n 10)]

-- | The digit for a number from 0 to 9.
decimalDigit :: Integer -> Char
decimalDigit n = case n of
  0 -> '0'
  1 -> '1'
  2 -> '2'
  3 -> '3'
  4 -> '4'
  5 -> '5'
  6 -> '6'
  7 -> '7'
  8 -> '8'
  _ -> '9'
