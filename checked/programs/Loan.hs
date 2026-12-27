{-# LANGUAGE GHC2024 #-}
-- | How much to hold back for a student loan out of one pay.
--
-- Each pay is calculated separately, regardless of what was paid or held back
-- before. A person with a postgraduate loan and also one of the plans needs two
-- questions, one for each loan, and both answers are held back.
--
-- The thresholds and rates are those for pay days from 6 April 2026 to 5 April
-- 2027.
module Loan (Loan (..), Paid (..), deduction) where

-- | The kind of loan that the person is paying back.
data Loan = Plan1 | Plan2 | Plan4 | Plan5 | Postgraduate
  deriving (Eq, Ord, Enum, Bounded, Show, Read)

-- | How often the person is paid.
data Paid = Weekly | TwoWeekly | FourWeekly | Monthly
  deriving (Eq, Ord, Enum, Bounded, Show, Read)

-- | How many whole pounds to hold back, given the kind of loan, how often the
-- person is paid and the pay this time, in pence.
--
-- The rate of the loan is applied to the part of the pay that is over the
-- threshold for one pay, and the result is rounded down to whole pounds. A pay
-- that is not over the threshold, including 0 and a negative pay, gives 0.
-- >>> deduction Plan1 Weekly 65000
-- 11
deduction :: Loan -> Paid -> Integer -> Integer
deduction loan paid pay
  | pay <= threshold = 0
  | otherwise = wholePounds (rate loan * (pay - threshold))
  where
    threshold = thresholdForOnePay loan paid

-- In whole pence; the remaining fraction of a penny is dropped. Dividing the
-- yearly threshold each time, instead of multiplying the weekly one, keeps that
-- loss below one penny.
thresholdForOnePay :: Loan -> Paid -> Integer
thresholdForOnePay loan paid = yearlyPence `div` paysInYear paid
  where
    yearlyPence = 100 * yearlyThreshold loan

-- In pounds.
yearlyThreshold :: Loan -> Integer
yearlyThreshold Plan1 = 26900
yearlyThreshold Plan2 = 29385
yearlyThreshold Plan4 = 33795
yearlyThreshold Plan5 = 25000
yearlyThreshold Postgraduate = 21000

-- In per cent.
rate :: Loan -> Integer
rate Postgraduate = 6
rate _ = 9

paysInYear :: Paid -> Integer
paysInYear Weekly = 52
paysInYear TwoWeekly = 26
paysInYear FourWeekly = 13
paysInYear Monthly = 12

-- Rounds an amount in hundredths of a penny down to whole pounds. A whole
-- percentage of an amount in pence is a whole number of these hundredths.
wholePounds :: Integer -> Integer
wholePounds hundredths = hundredths `div` 10000
