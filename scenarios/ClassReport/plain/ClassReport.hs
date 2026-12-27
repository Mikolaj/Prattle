-- | The report of a term, as the customer probably wants it.
module ClassReport (classReport) where

import Data.Char (isDigit)
import Data.List (delete)

-- | A mark as it is written in the list.
data Mark = Excused | Points Rational

-- What the marks of one pupil result in.
data Outcome = Wrong Int | NoMarks | Result Rational

-- | A mark that counts: its share of the full points, at most 1, and its
-- weight. The smallest one is the one to be struck out.
type Counted = (Rational, Integer)

-- | From the tests (full points, weight) and the pupils (name, marks) to the
-- lines of the report.
classReport :: [(Integer, Integer)] -> [(String, [String])] -> [String]
classReport tests pupils =
  [name ++ ": " ++ say o | (name, o) <- outcomes] ++ ["Class: " ++ overall]
  where
    outcomes = [(name, outcome tests marks) | (name, marks) <- pupils]
    results = [r | (_, Result r) <- outcomes]
    overall
      | null results = "none"
      | otherwise =
          show (percent (sum results / fromIntegral (length results))) ++ "%"

say :: Outcome -> String
say (Wrong place) = "check mark " ++ show place
say NoMarks = "no marks"
say (Result r) = show (percent r) ++ "% " ++ [grade (percent r)]

percent :: Rational -> Integer
percent r = floor (100 * r + 1 / 2)

grade :: Integer -> Char
grade k
  | k >= 90 = 'A'
  | k >= 80 = 'B'
  | k >= 65 = 'C'
  | k >= 50 = 'D'
  | otherwise = 'F'

outcome :: [(Integer, Integer)] -> [String] -> Outcome
outcome tests marks
  | place : _ <- wrong = Wrong place
  | null counted = NoMarks
  | otherwise = Result (average (struck counted))
  where
    columns =
      [ (place, test, readMark mark)
      | (place, test@(full, weight), mark) <-
          zip3 [1 ..] tests (marks ++ repeat "e")
      , full >= 1
      , weight >= 1
      ]
    wrong = [place | (place, _, Nothing) <- columns]
    counted =
      [ (min 1 (points / fromInteger full), weight)
      | (_, (full, weight), Just (Points points)) <- columns
      ]

readMark :: String -> Maybe Mark
readMark "a" = Just (Points 0)
readMark "e" = Just Excused
readMark text = case span isDigit text of
  (ds@(_ : _), "") -> Just (Points (fromInteger (read ds)))
  (ds@(_ : _), ".5") -> Just (Points (fromInteger (read ds) + 1 / 2))
  _ -> Nothing

struck :: [Counted] -> [Counted]
struck marks
  | length marks >= 4 = delete (minimum marks) marks
  | otherwise = marks

average :: [Counted] -> Rational
average marks =
  sum [share * fromInteger weight | (share, weight) <- marks]
    / fromInteger (sum (map snd marks))
