-- | A check of a lorry driver's day against the limits of driving without
-- a full break and of driving in one day.
module DriverDay
  ( Kind (..)
  , checkDay
  ) where

import Data.Char (isDigit, ord)

data Kind = Driving | Work | Rest
  deriving (Eq, Show)

-- | A length of time, or a moment as the minutes since the midnight before
-- the start. An 'Integer', so that no sum of entries overflows.
type Minutes = Integer

type Entry = (Kind, Minutes)

-- | The moment at which driving goes beyond a limit, and the message about it.
type Overstepping = (Minutes, String)

checkDay :: String -> [(Kind, Int)] -> [String]
checkDay startText entries =
  case startTime startText of
    Nothing -> ["bad start"]
    Just start ->
      let day = tidy entries
          oversteppings =
            byTime (breaksOverdue start 0 False day) (dayLimit start 0 day)
      in report oversteppings (totals start day)

-- | The moment that a text like "06:00" stands for, if it is a proper time.
startTime :: String -> Maybe Minutes
startTime [h1, h2, ':', m1, m2]
  | isDigit h1 && isDigit h2 && isDigit m1 && isDigit m2
    && hour <= 23 && minute <= 59 =
      Just (60 * hour + minute)
  where
    hour = number h1 h2
    minute = number m1 m2
startTime _ = Nothing

-- | The number written with two digits.
number :: Char -> Char -> Integer
number tens units = 10 * digitValue tens + digitValue units

digitValue :: Char -> Integer
digitValue c = fromIntegral (ord c - ord '0')

-- | The entries of more than zero minutes, neighbours of one kind joined.
tidy :: [(Kind, Int)] -> [Entry]
tidy entries =
  joinNeighbours
    [(kind, fromIntegral minutes) | (kind, minutes) <- entries, minutes > 0]

joinNeighbours :: [Entry] -> [Entry]
joinNeighbours ((kind1, minutes1) : (kind2, minutes2) : later)
  | kind1 == kind2 = joinNeighbours ((kind1, minutes1 + minutes2) : later)
joinNeighbours (entry : later) = entry : joinNeighbours later
joinNeighbours [] = []

-- | Where driving goes beyond 270 minutes without a full break. The arguments
-- are the present moment, the driving since the last full break, whether
-- the first part of the next one has been taken, and the entries to come.
-- Once beyond 270, the driving stays there until the next full break,
-- so nothing is repeated.
breaksOverdue :: Minutes -> Minutes -> Bool -> [Entry] -> [Overstepping]
breaksOverdue _ _ _ [] = []
breaksOverdue now driven firstPart ((Driving, minutes) : later)
  | driven <= 270 && driven + minutes > 270 =
      (now + (270 - driven), "break overdue") : laterOnes
  | otherwise = laterOnes
  where
    laterOnes =
      breaksOverdue (now + minutes) (driven + minutes) firstPart later
breaksOverdue now driven firstPart ((Work, minutes) : later) =
  breaksOverdue (now + minutes) driven firstPart later
breaksOverdue now driven firstPart ((Rest, minutes) : later)
  | minutes >= 45 || (firstPart && minutes >= 30) =
      breaksOverdue (now + minutes) 0 False later
  | minutes >= 15 = breaksOverdue (now + minutes) driven True later
  | otherwise = breaksOverdue (now + minutes) driven firstPart later

-- | Where driving goes beyond 540 minutes altogether, which it does at most
-- once. The arguments are the present moment, the driving up to it,
-- and the entries to come.
dayLimit :: Minutes -> Minutes -> [Entry] -> [Overstepping]
dayLimit _ _ [] = []
dayLimit now driven ((Driving, minutes) : later)
  | driven + minutes > 540 = [(now + (540 - driven), "day limit")]
  | otherwise = dayLimit (now + minutes) (driven + minutes) later
dayLimit now driven ((_, minutes) : later) =
  dayLimit (now + minutes) driven later

-- | Merges two lists that are each sorted by time. At the same moment the first
-- list comes first.
byTime :: [Overstepping] -> [Overstepping] -> [Overstepping]
byTime [] ys = ys
byTime xs [] = xs
byTime (x@(time1, _) : xs) (y@(time2, _) : ys)
  | time1 <= time2 = x : byTime xs (y : ys)
  | otherwise = y : byTime (x : xs) ys

-- | A line for each overstepping, and then the given last line.
report :: [Overstepping] -> String -> [String]
report [] lastLine = [lastLine]
report ((moment, text) : later) lastLine =
  (clock moment ++ " " ++ text) : report later lastLine

-- | The line with the totals of a day that starts at the given moment.
totals :: Minutes -> [Entry] -> String
totals start day =
  "driving " ++ duration driving
    ++ ", other work " ++ duration work
    ++ ", rest " ++ duration rest
    ++ ", end " ++ clock (start + driving + work + rest)
  where
    driving = total Driving day
    work = total Work day
    rest = total Rest day

total :: Kind -> [Entry] -> Minutes
total kind day = foldr (+) 0 [minutes | (k, minutes) <- day, k == kind]

-- | A moment as the clock shows it, starting again at midnight.
clock :: Minutes -> String
clock moment =
  twoDigits (mod (div moment 60) 24) ++ ":" ++ twoDigits (mod moment 60)

-- | A length of time in hours, which have no upper limit, and minutes.
duration :: Minutes -> String
duration minutes =
  digits (div minutes 60) ++ ":" ++ twoDigits (mod minutes 60)

-- | A number from 0 to 99, padded.
twoDigits :: Integer -> String
twoDigits n = [digit (div n 10), digit (mod n 10)]

-- | A number that is not negative, unpadded.
digits :: Integer -> String
digits n
  | n < 10 = [digit n]
  | otherwise = digits (div n 10) ++ [digit (mod n 10)]

-- | A number from 0 to 9.
digit :: Integer -> Char
digit n = case n of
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
