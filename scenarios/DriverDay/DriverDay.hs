-- | Checks the day of a lorry driver against the limits on driving.
module DriverDay (Kind (..), checkDay) where

import Data.Char (digitToInt, isDigit)
import Data.List (sortOn)
import Data.List.NonEmpty (NonEmpty (..), groupWith)
import Data.Maybe (mapMaybe, maybeToList)

data Kind = Driving | Work | Rest
  deriving (Show, Eq)

-- | Unbounded, so that no total can overflow.
type Minutes = Integer

-- | Minutes since the midnight before the start; they do not restart at the
-- next midnight.
type Moment = Integer

-- | An entry with its place in the day.
data Entry = Entry
  { kind :: Kind
  , from :: Moment
  , minutes :: Minutes
  }

checkDay :: String -> [(Kind, Int)] -> [String]
checkDay startText rawEntries = case readClock startText of
  Nothing -> ["bad start"]
  Just start ->
    let day = placeFrom start (tidy rawEntries)
    in map showOverstepping (oversteppings day) ++ [showTotals start day]


-- * The entries

-- | Drops entries of zero or fewer minutes, then joins neighbouring entries of
-- one kind.
tidy :: [(Kind, Int)] -> [(Kind, Minutes)]
tidy rawEntries =
  [ (theKind, sum (fmap snd run))
  | run@((theKind, _) :| _) <- groupWith fst positive ]
  where
    positive = [(k, toInteger m) | (k, m) <- rawEntries, m > 0]

-- | Each entry begins when the one before it ends, the first at the start.
placeFrom :: Moment -> [(Kind, Minutes)] -> [Entry]
placeFrom _ [] = []
placeFrom now ((k, m) : later) = Entry k now m : placeFrom (now + m) later


-- * The limits

-- | All oversteppings, in order of time. The sort is stable, so at the same
-- moment the break, listed first here, stays first.
oversteppings :: [Entry] -> [(Moment, String)]
oversteppings day = sortOn fst (breaksOverdue ++ dayLimit)
  where
    breaksOverdue =
      [ (moment, "break overdue")
      | moment <- mapMaybe (goesBeyond 270) (stretches day) ]
    dayLimit =
      [ (moment, "day limit")
      | moment <- maybeToList (goesBeyond 540 day) ]

-- | The moment at which the driving in these entries goes beyond the limit,
-- if it does. If an entry ends exactly at the limit, that moment is the
-- beginning of the next driving.
goesBeyond :: Minutes -> [Entry] -> Maybe Moment
goesBeyond _ [] = Nothing
goesBeyond limit (entry : later)
  | kind entry /= Driving = goesBeyond limit later
  | minutes entry > limit = Just (from entry + limit)
  | otherwise = goesBeyond (limit - minutes entry) later

-- | The day cut after each full break.
stretches :: [Entry] -> [[Entry]]
stretches [] = []
stretches day = stretch : stretches later
  where
    (stretch, later) = splitAfterFullBreak False day

-- | Splits just after the rest that completes the first full break; without
-- a full break, everything is before the split. The flag tells whether
-- the first part of a break in two parts has already been taken.
splitAfterFullBreak :: Bool -> [Entry] -> ([Entry], [Entry])
splitAfterFullBreak _ [] = ([], [])
splitAfterFullBreak firstPartTaken (entry : later)
  | isFullBreak = ([entry], later)
  | otherwise = (entry : before, after)
  where
    isFullBreak = restOf 45 || firstPartTaken && restOf 30
    (before, after) = splitAfterFullBreak (firstPartTaken || restOf 15) later
    restOf atLeast = kind entry == Rest && minutes entry >= atLeast


-- * Reading and showing

-- | Two digits each, 00:00 to 23:59.
readClock :: String -> Maybe Moment
readClock [h1, h2, ':', m1, m2]
  | all isDigit [h1, h2, m1, m2] && hour <= 23 && minute <= 59 =
      Just (60 * hour + minute)
  where
    hour = number h1 h2
    minute = number m1 m2
    number tens ones = toInteger (10 * digitToInt tens + digitToInt ones)
readClock _ = Nothing

showOverstepping :: (Moment, String) -> String
showOverstepping (moment, what) = showClock moment ++ " " ++ what

showTotals :: Moment -> [Entry] -> String
showTotals start day =
  "driving " ++ showDuration (total Driving)
  ++ ", other work " ++ showDuration (total Work)
  ++ ", rest " ++ showDuration (total Rest)
  ++ ", end " ++ showClock (start + sum (map minutes day))
  where
    total k = sum [minutes entry | entry <- day, kind entry == k]

-- | The time of day, which starts again at 00:00 after each midnight.
showClock :: Moment -> String
showClock moment = twoDigits hour ++ ":" ++ twoDigits minute
  where
    (hour, minute) = (moment `mod` (24 * 60)) `divMod` 60

-- | Hours and minutes, the hours unpadded and without an upper limit.
showDuration :: Minutes -> String
showDuration duration = show hours ++ ":" ++ twoDigits remainder
  where
    (hours, remainder) = duration `divMod` 60

twoDigits :: Integer -> String
twoDigits n
  | n < 10 = "0" ++ show n
  | otherwise = show n
