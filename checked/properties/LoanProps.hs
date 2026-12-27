-- | How many whole pounds to hold back for a student loan out of one pay. I
-- tell the program the kind of loan, how often the person is paid and the pay
-- in pence, and it answers with 9 per cent (6 for a postgraduate loan) of
-- what is over the threshold for one pay, rounded down to whole pounds.
-- free: deduction: the thresholds and rates for pay days before 6 April 2026 or after 5 April 2027, since the program is not told the day
-- free: deduction: whether it calculates in pence, in hundredths of a penny or in fractions, as long as nothing is lost or gained on the way
-- free: deduction: court orders, other ways of being paid and money to be given back at the end of the year, since the program is not asked about them
-- free up to 160: deduction: not free, only rare: `p_firstPound` refuses each change, but at arguments that a test of small values seldom draws, and about 35 of the 300 are tried in the usual two minutes; with enough time for all of them, SLOW=12, 157 are not refused, so a faster machine needs a higher limit than the 25 that were seen
module LoanProps where

import Loan (Loan (..), Paid (..), deduction)
import Say

-- The yearly threshold, in pence.
yearly :: Loan -> Integer
yearly Plan1 = 2690000
yearly Plan2 = 2938500
yearly Plan4 = 3379500
yearly Plan5 = 2500000
yearly Postgraduate = 2100000

-- How many pays there are in a year.
pays :: Paid -> Integer
pays Weekly = 52
pays TwoWeekly = 26
pays FourWeekly = 13
pays Monthly = 12

-- The rate, in per cent.
rate :: Loan -> Integer
rate Postgraduate = 6
rate _ = 9

-- The threshold for one pay, in pence, calculated on paper. The first one: 52
-- times 51,730 pence is 2,689,960 pence, and the 40 pence left over of 26,900
-- pounds are too few for another penny in each of the 52 weeks.
threshold :: Loan -> Paid -> Integer
threshold Plan1 Weekly = 51730
threshold Plan1 TwoWeekly = 103461
threshold Plan1 FourWeekly = 206923
threshold Plan1 Monthly = 224166
threshold Plan2 Weekly = 56509
threshold Plan2 TwoWeekly = 113019
threshold Plan2 FourWeekly = 226038
threshold Plan2 Monthly = 244875
threshold Plan4 Weekly = 64990
threshold Plan4 TwoWeekly = 129980
threshold Plan4 FourWeekly = 259961
threshold Plan4 Monthly = 281625
threshold Plan5 Weekly = 48076
threshold Plan5 TwoWeekly = 96153
threshold Plan5 FourWeekly = 192307
threshold Plan5 Monthly = 208333
threshold Postgraduate Weekly = 40384
threshold Postgraduate TwoWeekly = 80769
threshold Postgraduate FourWeekly = 161538
threshold Postgraduate Monthly = 175000

-- What the program holds back when the pay is so many pence over the threshold,
-- or under it if the number is negative.
above :: Loan -> Paid -> Integer -> Integer
above loan paid pence = deduction loan paid (threshold loan paid + pence)

-- A pay in pence and the pounds to hold back from it, calculated on paper. The
-- first one: 650.00 less 517.30 is 132.70, and 9 per cent of that is 11.943, so
-- 11. Most pays every two or four weeks are 100 pounds more than two or four
-- times the weekly threshold: 1134.60 is 100 pounds more than twice 517.30, but
-- only 99.99 more than 1034.61, and 9 per cent of 99.99 is 8.9991, so 8.
payslip :: Loan -> Paid -> (Integer, Integer)
payslip Plan1 Weekly = (65000, 11)
payslip Plan1 TwoWeekly = (113460, 8)
payslip Plan1 FourWeekly = (216920, 8)
payslip Plan1 Monthly = (275000, 45)
payslip Plan2 Weekly = (65000, 7)
payslip Plan2 TwoWeekly = (123018, 8)
payslip Plan2 FourWeekly = (236036, 8)
payslip Plan2 Monthly = (280000, 31)
payslip Plan4 Weekly = (70000, 4)
payslip Plan4 TwoWeekly = (145000, 13)
payslip Plan4 FourWeekly = (269960, 8)
payslip Plan4 Monthly = (300000, 16)
payslip Plan5 Weekly = (60000, 10)
payslip Plan5 TwoWeekly = (106152, 8)
payslip Plan5 FourWeekly = (202304, 8)
payslip Plan5 Monthly = (250000, 37)
payslip Postgraduate Weekly = (50000, 5)
payslip Postgraduate TwoWeekly = (90768, 5)
payslip Postgraduate FourWeekly = (171536, 5)
payslip Postgraduate Monthly = (201000, 15)

-- I calculated these twenty payslips on paper, one for each kind of loan and
-- way of being paid, and the program has to agree with them. A program that
-- doubles the weekly threshold, rounds to the nearest pound, mixes up two plans
-- or takes pence for pounds gets some of them wrong.
p_payslips :: Loan -> Paid -> Say
p_payslips loan paid = is (deduction loan paid (fst (payslip loan paid)) == snd (payslip loan paid))

-- From a pay that is exactly the threshold, or any number of ten-pound notes
-- less, nothing is held back. The same holds for a pay of nothing and for a
-- negative one: the answer is 0 and never a negative number.
p_nothingUpToThreshold :: Loan -> Paid -> Integer -> Say
p_nothingUpToThreshold loan paid a = is (above loan paid (negate (1000 * abs a)) == 0) /\ is (deduction loan paid (negate (100 * abs a)) == 0)

-- For each full hundred pounds over the threshold, 9 pounds are held back, or
-- 6 for a postgraduate loan. If a single penny is missing from the last of the
-- hundreds, it is one pound less.
p_hundredsOver :: Loan -> Paid -> Integer -> Say
p_hundredsOver loan paid a = is (above loan paid (hundreds a) == rate loan * (1 + abs a)) /\ is (above loan paid (hundreds a - 1) == rate loan * (1 + abs a) - 1)

-- One hundred pounds or more, in pence.
hundreds :: Integer -> Integer
hundreds a = 10000 * (1 + abs a)

-- Nothing is held back as long as the pay less 11.11 pounds (16.66 for a
-- postgraduate loan), multiplied by the number of pays in the year, is not more
-- than the yearly threshold. One penny more, and the first pound is held back.
p_firstPound :: Loan -> Paid -> Integer -> Say
p_firstPound loan paid a = is ((above loan paid (justShort loan + a) == 0) == (pays paid * (threshold loan paid + a) <= yearly loan))

-- The most pence over the threshold that do not yet give a pound: 9 per cent of
-- 11.11 pounds is 99.99 pence, and 6 per cent of 16.66 pounds is 99.96 pence.
justShort :: Loan -> Integer
justShort Postgraduate = 1666
justShort _ = 1111

-- The answer is never more than 9 per cent (6 for a postgraduate loan) of
-- what is over the threshold, and less than one pound is lost by rounding it
-- down. So 11.11 pounds over the threshold of a plan give 0 and 22.22 pounds
-- give 1, though only one or two hundredths of a penny are missing from the
-- next pound.
p_cutDownOnly :: Loan -> Paid -> Integer -> Integer -> Say
p_cutDownOnly loan paid a b = is (wholePounds (above loan paid (elevens a b)) (rate loan * elevens a b))

-- A multiple of 11.11 pounds and some pence more, in pence.
elevens :: Integer -> Integer -> Integer
elevens a b = 1111 * abs a + abs b

-- Whether this is the number of whole pounds in so many hundredths of a penny;
-- a pound has 10,000 of them.
wholePounds :: Integer -> Integer -> Bool
wholePounds pounds hundredths = 10000 * pounds <= hundredths && hundredths < 10000 * (pounds + 1)

-- If the pay is some pounds higher, the answer is never smaller, and it is
-- greater by less than 9 per cent of these pounds (6 for a postgraduate loan)
-- and one pound. So nothing jumps where the pay passes the threshold: only what
-- is over it counts, not the whole pay.
p_noJump :: Loan -> Paid -> Integer -> Integer -> Say
p_noJump loan paid a b = is (gentle (above loan paid (a + 100 * abs b) - above loan paid a) (rate loan * abs b))

-- Whether an answer, in pounds, grew by nothing or by less than so many pence
-- and a pound.
gentle :: Integer -> Integer -> Bool
gentle grown pence = 0 <= grown && 100 * grown < pence + 100

-- If what is over the threshold is split into two parts and I ask about each
-- separately, the two answers add up to the answer for both parts together, or
-- to one pound less. They never add up to more, as they would if the program
-- rounded up or to the nearest pound.
p_twoParts :: Loan -> Paid -> Integer -> Integer -> Say
p_twoParts loan paid a b = is (noneOrOne (above loan paid (700 * (abs a + abs b)) - above loan paid (700 * abs a) - above loan paid (700 * abs b)))

noneOrOne :: Integer -> Bool
noneOrOne n = n == 0 || n == 1

-- Which of the four plans it is and how often the person is paid matter only
-- through the threshold: with the same amount over it, the answer is the
-- same. With a postgraduate loan, 30 pounds over its threshold cost what 20
-- pounds over the threshold of a plan cost.
p_sameAmountOver :: Loan -> Loan -> Paid -> Paid -> Integer -> Say
p_sameAmountOver loan other paid often a = is (above loan paid (tens loan * abs a) == above other often (tens other * abs a))

-- Amounts that cost the same, in pence: 9 per cent of 20 pounds and 6 per cent
-- of 30 pounds are both 1.80 pounds.
tens :: Loan -> Integer
tens Postgraduate = 3000
tens _ = 2000
