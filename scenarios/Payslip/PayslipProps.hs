-- | Payslip is for the wages of a small cleaning firm: from the hourly rate
-- in cents and the lines of one person's clock it writes the text of the
-- payslip. The slip has the hours, the overtime, the Sunday hours and the
-- pay, and below them every line that could not be used.
-- free: payslip: whether a digit of another script than 0 to 9 counts as a digit in a time
-- free: payslip: whether a pay of 1000 or more has commas between the thousands: 1234.50 and 1,234.50 are both good
-- free: payslip: whether a bad line that already ends with a newline gets a second newline after it
module PayslipProps where

import Payslip (payslip)
import Say

-- ---- numbers and slips as text

-- The digit of a number from 0 to 9.
digit :: Integer -> String
digit n = take 1 (drop (fromInteger n) "0123456789")

-- The two digits of a number from 0 to 99.
two :: Integer -> String
two n = digit (n `div` 10) ++ digit (n `mod` 10)

-- A number from 0 up, without padding.
digits :: Integer -> String
digits n
  | n < 10 = digit n
  | otherwise = digits (n `div` 10) ++ digit (n `mod` 10)

-- Minutes as hours and minutes, like 42:37.
clock :: Integer -> String
clock n = digits (n `div` 60) ++ ":" ++ two (n `mod` 60)

-- A number from 0 up, with no more digits than it needs and with commas between
-- the thousands: 1,234,567.
grouped :: Integer -> String
grouped n
  | n < 1000 = digits n
  | otherwise =
      grouped (n `div` 1000) ++ "," ++ drop 1 (digits (1000 + n `mod` 1000))

-- Cents as an amount, in the two accepted forms: 1234.50 and 1,234.50. Under
-- 1000.00 both are the same, like 542.47.
amounts :: Integer -> [String]
amounts n =
  [ digits (n `div` 100) ++ "." ++ two (n `mod` 100)
  , grouped (n `div` 100) ++ "." ++ two (n `mod` 100) ]

-- The four lines, from the minutes in total, over 40 hours and on Sundays, and
-- from the pay in its written form.
slip :: Integer -> Integer -> Integer -> String -> String
slip t o s pay =
  "Hours " ++ clock t ++ "\nOvertime " ++ clock o
    ++ "\nSunday " ++ clock s ++ "\nPay " ++ pay ++ "\n"

-- The same from the pay in cents, once for each accepted form of the pay.
slips :: Integer -> Integer -> Integer -> Integer -> [String]
slips t o s p = map (slip t o s) (amounts p)

-- ---- lines of the clock, made from numbers

-- Three letters from the names of seven days; 0 is the first day.
three :: Integer -> String -> String
three d names = take 3 (drop (fromInteger (3 * (d `mod` 7))) names)

-- The day with this number; 0 is Sunday, so that Sundays come often.
day :: Integer -> String
day d = three d "SunMonTueWedThuFriSat"

-- Hours and minutes as minutes.
at :: (Integer, Integer) -> Integer
at (h, m) = 60 * h + m

-- A minute as a time of day, starting again at midnight.
time :: Integer -> String
time n = two (n `mod` 1440 `div` 60) ++ ":" ++ two (n `mod` 60)

-- The length of a shift: 24 hours minus the time given, so from 1 to 1440
-- minutes.
long :: (Integer, Integer) -> Integer
long x = 1440 - at x `mod` 1440

-- The line of a shift, from its day, its start and its length.
line :: (Integer, ((Integer, Integer), (Integer, Integer))) -> String
line (d, (s, l)) = day d ++ " " ++ time (at s) ++ "-" ++ time (at s + long l)

-- The total length of all shifts.
minutes :: [(Integer, ((Integer, Integer), (Integer, Integer)))] -> Integer
minutes [] = 0
minutes ((_, (_, l)) : ss) = long l + minutes ss

-- The total length of the shifts written on a Sunday.
sundays :: [(Integer, ((Integer, Integer), (Integer, Integer)))] -> Integer
sundays [] = 0
sundays ((d, (_, l)) : ss)
  | d `mod` 7 == 0 = long l + sundays ss
  | otherwise = sundays ss

-- ---- the good lines

-- I give shifts by their start and their length, also over midnight and of 24
-- hours: Hours is the total length, Overtime what is above 40 hours, and Sunday
-- the full length of the shifts written on a Sunday and of no others.
p_figures :: Integer -> [(Integer, ((Integer, Integer), (Integer, Integer)))] -> Say
p_figures r ss =
  is (take 3 (lines (payslip r (map line ss)))
      == [ "Hours " ++ clock t
         , "Overtime " ++ clock (max 0 (t - 2400))
         , "Sunday " ++ clock (sundays ss) ])
  where
    t = minutes ss

-- All digits of a text read as one number: 4237 for Hours 42:37.
number :: Integer -> String -> Integer
number n [] = n
number n (c : cs)
  | c `elem` "0123456789" =
      number (10 * n + toInteger (length (takeWhile (/= c) "0123456789"))) cs
  | otherwise = number n cs

-- The number of minutes, from hours and minutes read as one number: 2557 for
-- 4237.
inMinutes :: Integer -> Integer
inMinutes n = 60 * (n `div` 100) + n `mod` 100

-- Whether the pay p is the nearest cent to what is due. That is counted in
-- parts of a cent, 120 to the cent: a minute earns 2 parts for each cent of the
-- rate, 1 more if it is overtime, and 1 more if it is on a Sunday.
fits :: Integer -> [Integer] -> Bool
fits r [t, o, s, p] = 120 * p - 60 <= due && due < 120 * p + 60
  where
    due = r * (2 * inMinutes t + inMinutes o + inMinutes s)
fits _ _ = False

-- With only good lines the slip has four lines, and its pay fits the three
-- figures above it: rounded once, at the end, with the overtime and the Sunday
-- extra added to each other and not multiplied, and zero for a negative rate.
p_payFits :: Integer -> [(Integer, ((Integer, Integer), (Integer, Integer)))] -> Say
p_payFits r ss =
  is (fits (max 0 r) (map (number 0) (lines (payslip r (map line ss)))))

-- The pay is always written with its cents: "Pay ", the amount in digits, with
-- a leading 0 only if it is under 1.00, a point and two digits, like 300.00,
-- whichever days have shifts. Also tried at rates that often give full amounts
-- and tenths. From 1000.00 up, commas between the thousands are fine too, all
-- of them or none, since I did not say.
p_payForm :: Integer -> [(Integer, ((Integer, Integer), (Integer, Integer)))] -> Say
p_payForm r ss =
  each [r, 600 * r, 6000 * r] (\rate ->
    is (elem (payLine rate)
          (map ("Pay " ++) (amounts (number 0 (payLine rate))))))
  where
    payLine rate = concat (take 1 (drop 3 (lines (payslip rate (map line ss)))))

-- One hour on a Monday pays exactly the rate, to the cent even for a rate of
-- very many digits, and 0.00 for a negative rate. The pay may have commas
-- between the thousands, since I did not say.
p_oneHour :: Integer -> Integer -> Say
p_oneHour big r =
  is (elem (payslip rate ["Mon 09:00-10:00"]) (slips 60 0 0 (max 0 rate)))
  where
    rate = 10000000000000000 * big + r

-- Two quarters of an hour at an odd rate end in half a cent, which is rounded
-- up: not to the even cent, and not lost by rounding each line. The pay may
-- have commas between the thousands, since I did not say.
p_halfCentUp :: Integer -> Say
p_halfCentUp k =
  is (elem (payslip (2 * k + 1) ["Mon 09:00-09:15", "Tue 09:00-09:15"])
      (slips 30 0 0 (max 0 (k + 1))))

-- Exactly 40 hours have no overtime. After them each Sunday hour pays double,
-- one and a half times the rate plus half of it extra, and a line that is given
-- again counts again. The pay may have commas between the thousands, since I
-- did not say.
p_overForty :: Integer -> Int -> Say
p_overForty r n =
  is (elem (payslip r (["Mon 08:00-08:00", "Tue 08:00-00:00"]
                       ++ replicate (n `mod` 10) "Sun 10:00-11:00"))
      (slips (2400 + 60 * k) (60 * k) (60 * k) ((40 + 2 * k) * max 0 r)))
  where
    k = toInteger (n `mod` 10)

-- ---- the bad lines

-- A line that is never good, since only lines of 15 characters are. With
-- Nothing it is any text, but a text of 15 characters gets an x in place of its
-- first one. Otherwise it is a good line with an additional text before it, in
-- it or after it, or, if that text is empty, one with a character replaced by
-- an x, or cut short, down to the empty text.
spoilt :: (Maybe Int, String) -> String
spoilt (Nothing, t) = if length t == 15 then 'x' : drop 1 t else t
spoilt (Just i, "")
  | i < 0 = take (i `mod` 15) sunday ++ "x" ++ drop (i `mod` 15 + 1) sunday
  | otherwise = take (i `mod` 15) sunday
spoilt (Just i, t) = take i sunday ++ t ++ drop i sunday

sunday :: String
sunday = "Sun 10:00-12:00"

-- A bad line or the line of a shift.
entry :: Either (Maybe Int, String) (Integer, ((Integer, Integer), (Integer, Integer))) -> String
entry (Left x) = spoilt x
entry (Right s) = line s

-- The good lines, in order.
goods :: [Either (Maybe Int, String) (Integer, ((Integer, Integer), (Integer, Integer)))] -> [String]
goods [] = []
goods (Left _ : es) = goods es
goods (Right s : es) = line s : goods es

-- What the slip says about a bad line. If the line ends with a newline, a
-- second one is added only with True; to all other lines one is always added.
repeated :: Bool -> String -> String
repeated second t
  | second || take 1 (reverse t) /= "\n" = "Bad line: " ++ t ++ "\n"
  | otherwise = "Bad line: " ++ t

-- What the slip says about the bad lines, in order.
below :: Bool -> [Either (Maybe Int, String) (Integer, ((Integer, Integer), (Integer, Integer)))] -> String
below _ [] = ""
below second (Left x : es) = repeated second (spoilt x) ++ below second es
below second (Right _ : es) = below second es

-- Bad lines among good ones change nothing in the four lines, whether they
-- are empty, short, of the right length or long: the slip is that of the good
-- lines, followed by each bad line as it was given, in order. After the bad
-- lines that end with a newline there may be a second one, after all of them or
-- none, since I did not say.
p_badBelow :: Integer -> [Either (Maybe Int, String) (Integer, ((Integer, Integer), (Integer, Integer)))] -> Say
p_badBelow r es =
  is (elem (payslip r (map entry es))
      (map (\second -> payslip r (goods es) ++ below second es) [True, False]))

-- This text, given as the only line, is a bad line. If it ends with a newline,
-- there may be a second one after it or not.
refused :: Integer -> String -> Say
refused r t =
  is (elem (payslip r [t])
      (map (\second -> slip 0 0 0 "0.00" ++ repeated second t) [True, False]))

-- Whether a text is a time from 00:00 to 23:59.
isTime :: String -> Bool
isTime t =
  elem (take 2 t) (map two [0 .. 23]) && take 1 (drop 2 t) == ":"
    && elem (drop 3 t) (map two [0 .. 59])

-- Whether a text has the form of a line.
form :: String -> Bool
form t =
  elem (take 3 t) (map day [0 .. 6]) && take 1 (drop 3 t) == " "
    && isTime (take 5 (drop 4 t)) && take 1 (drop 9 t) == "-"
    && isTime (drop 10 t)

-- A character to put at this place of a line. Where a digit belongs, all
-- characters from the Arabic digits on are replaced by an O, since digits of
-- other scripts are free.
signAt :: Int -> Char -> Char
signAt place c =
  if c < '\1632' || elem place [0, 1, 2, 3, 6, 9, 12] then c else 'O'

-- The line with this character at this place instead of the one that is there.
changed :: String -> Int -> Char -> String
changed l place c = take place l ++ signAt place c : drop (place + 1) l

-- A good line with any one character changed is a bad line unless it still has
-- the form: one of the seven days, a space, a time, a hyphen and a time. Only
-- characters from the Arabic digits on in place of a digit are left out. If the
-- change makes the line end with a newline, there may be a second one after it
-- or not, since I did not say.
p_oneSignChanged :: Integer -> (Integer, ((Integer, Integer), (Integer, Integer))) -> Int -> Char -> Say
p_oneSignChanged r s i c =
  each [i `mod` 15, (i + 5) `mod` 15, (i + 10) `mod` 15] (\place ->
    each (filter (not . form) (map (changed (line s) place) (c : " .:-Oox9")))
      (refused r))

-- A good line with anything before the day or after the second time, whether
-- one blank, a word, two more times or another good line, is a bad line. If it
-- then ends with a newline, there may be a second one after it or not, since I
-- did not say.
p_nothingMore :: Integer -> (Integer, ((Integer, Integer), (Integer, Integer))) -> Char -> String -> Say
p_nothingMore r s c cs =
  each [ more ++ l, more ++ " " ++ l, l ++ more, l ++ " " ++ more
       , more ++ l ++ more, l ++ drop 3 l, l ++ " " ++ l ] (refused r)
  where
    l = line s
    more = c : cs

-- An hour from 24 up, a minute from 60 up, an hour of one digit, the same after
-- a space, and a minute of one digit.
wrongTimes :: Integer -> Integer -> [String]
wrongTimes h m =
  [ two (24 + h `mod` 76) ++ ":" ++ two (m `mod` 60)
  , two (h `mod` 24) ++ ":" ++ two (60 + m `mod` 40)
  , digit (h `mod` 10) ++ ":" ++ two (m `mod` 60)
  , " " ++ digit (h `mod` 10) ++ ":" ++ two (m `mod` 60)
  , two (h `mod` 24) ++ ":" ++ digit (m `mod` 10)
  ]

-- A line is bad if either of its times is outside 00:00 to 23:59, for example
-- 24:00, or has an hour or a minute that is not two digits.
p_wrongTime :: Integer -> Integer -> Integer -> Integer -> Say
p_wrongTime r d h m =
  each (wrongTimes h m) (\w ->
    refused r (day d ++ " " ++ w ++ "-12:00")
      /\ refused r (day d ++ " 08:00-" ++ w))

-- The empty text, and lines whose times are good but in which something else is
-- not.
wrongShapes :: Integer -> String -> String -> [String]
wrongShapes d a b =
  [ ""
  , three d "sunmontuewedthufrisat" ++ " " ++ a ++ "-" ++ b
  , three d "SUNMONTUEWEDTHUFRISAT" ++ " " ++ a ++ "-" ++ b
  , day d ++ "day " ++ a ++ "-" ++ b
  , a ++ "-" ++ b
  , day d ++ a ++ "-" ++ b
  , day d ++ "  " ++ a ++ "-" ++ b
  , day d ++ "\t" ++ a ++ "-" ++ b
  , day d ++ " " ++ a
  , day d ++ " " ++ a ++ " " ++ b
  , day d ++ " " ++ a ++ " - " ++ b
  , day d ++ " " ++ take 2 a ++ "." ++ drop 3 a ++ "-" ++ b
  , " " ++ day d ++ " " ++ a ++ "-" ++ b
  , day d ++ " " ++ a ++ "-" ++ b ++ " "
  ]

-- A line is bad if its day is not spelled exactly as I wrote it, if a space is
-- missing or there is one too many, or if the colon, the hyphen or a time is
-- missing.
p_wrongShape :: Integer -> Integer -> (Integer, Integer) -> (Integer, Integer) -> Say
p_wrongShape r d s e =
  each (wrongShapes d (time (at s)) (time (at e))) (refused r)
