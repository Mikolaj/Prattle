-- | The text of a payslip, from an hourly rate in cents and the lines
-- of one person from the clock.
module Payslip (payslip) where

import Control.Monad (guard)
import Data.Maybe (isNothing, mapMaybe)
import Data.Ratio ((%))

payslip :: Integer -> [String] -> String
payslip rate clockLines = unlines $
  [ "Hours " ++ showMinutes worked
  , "Overtime " ++ showMinutes overtime
  , "Sunday " ++ showMinutes sunday
  , "Pay " ++ showCents pay
  ]
  ++ map ("Bad line: " ++) badLines
 where
  shifts   = mapMaybe readShift clockLines
  badLines = filter (isNothing . readShift) clockLines

  worked   = sum (map minutes shifts)
  regular  = min worked (40 * 60)
  overtime = worked - regular
  sunday   = sum [minutes shift | shift <- shifts, day shift == "Sun"]

  pay = roundHalfUp $
    fromInteger (max 0 rate)
    * (inHours regular + 3/2 * inHours overtime + 1/2 * inHours sunday)

-- Reading the clock

data Shift = Shift
  -- the day as written, which also counts for the part after midnight
  { day     :: String
  , minutes :: Integer
  }

-- | The shift of a line like @Mon 22:00-06:30@, or 'Nothing' if the line does
-- not have this form.
readShift :: String -> Maybe Shift
readShift line = do
  (name, ' ' : times) <- Just (splitAt 3 line)
  (start, '-' : end)  <- Just (splitAt 5 times)
  guard (name `elem` ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"])
  from <- readTime start
  to   <- readTime end
  Just (Shift name (if to > from then to - from else to + 24 * 60 - from))

-- | The minutes from midnight to a time of day. This is a second version, and
-- the tree @payslipprogram@ is about it: the program was written with @[0
-- ..]@ here, an infinite list, for which the kit has no theorem. It is not
-- proved that the two versions are the same. GHC compares them on many texts,
-- by @checked/versions/readTime.hs@.
readTime :: String -> Maybe Integer
readTime time = lookup time (zip timesOfDay [0 .. 1439])

-- | 00:00, 00:01 and so on to 23:59.
timesOfDay :: [String]
timesOfDay =
  [twoDigits h ++ ":" ++ twoDigits m | h <- [0 .. 23], m <- [0 .. 59]]

-- Exact calculation, in fractions

inHours :: Integer -> Rational
inHours mins = mins % 60

roundHalfUp :: Rational -> Integer
roundHalfUp x = floor (x + 1/2)

-- Writing the answer

showMinutes :: Integer -> String
showMinutes mins = show (mins `div` 60) ++ ":" ++ twoDigits (mins `mod` 60)

showCents :: Integer -> String
showCents cents = show (cents `div` 100) ++ "." ++ twoDigits (cents `mod` 100)

-- | A number from 0 to 99, padded.
twoDigits :: Integer -> String
twoDigits n = if n < 10 then "0" ++ show n else show n
