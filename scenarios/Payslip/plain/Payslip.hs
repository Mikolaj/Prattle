{-# LANGUAGE GHC2024 #-}
-- | The payslip as the customer probably wants it.
module Payslip (payslip) where

import Data.Char (isDigit)
import Data.Maybe (isNothing, mapMaybe)

-- | A shift that can be used: the day on which it is written, and its minutes.
data Shift = Shift {day :: String, long :: Integer}

payslip :: Integer -> [String] -> String
payslip rate ls =
  concatMap (++ "\n")
    ([ "Hours " ++ clock total
     , "Overtime " ++ clock over
     , "Sunday " ++ clock onSunday
     , "Pay " ++ money pay ]
     ++ ["Bad line: " ++ l | l <- ls, isNothing (shift l)])
  where
    shifts = mapMaybe shift ls
    total = sum (map long shifts)
    over = max 0 (total - 40 * 60)
    onSunday = sum [long s | s <- shifts, day s == "Sun"]
    -- in parts of a cent, 120 to the cent; rounded once, with half a cent
    -- rounded up
    pay = (max 0 rate * (2 * total + over + onSunday) + 60) `div` 120

shift :: String -> Maybe Shift
shift [x, y, z, ' ', a, b, ':', c, d, '-', e, f, ':', g, h]
  | [x, y, z] `elem` ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"]
  , Just from <- time [a, b] [c, d]
  , Just to <- time [e, f] [g, h] =
      Just (Shift [x, y, z] (1440 - (from - to) `mod` 1440))
shift _ = Nothing

time :: String -> String -> Maybe Integer
time hh mm
  | all isDigit (hh ++ mm), h < 24, m < 60 = Just (60 * h + m)
  | otherwise = Nothing
  where
    h = read hh
    m = read mm

clock :: Integer -> String
clock n = show (n `div` 60) ++ ":" ++ two (n `mod` 60)

money :: Integer -> String
money n = show (n `div` 100) ++ "." ++ two (n `mod` 100)

two :: Integer -> String
two n = show (n `div` 10) ++ show (n `mod` 10)
