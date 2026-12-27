-- | The program that I start for each person on a pay day. I give it the hourly
-- rate in cents on the first line and the lines of that person's clock after
-- it, and it writes the payslip, or one line of complaint if the rate is
-- wrong. The exit status is 0 if there is nothing to correct, and otherwise
-- 1.
-- free: prototype: nothing in its output or its exit status, since OUTSIDE.md settles both for every input; how it computes them is open
module PayslipProgramProps where

import Data.Word (Word8)
import Payslip (payslip)
import PayslipProgram (prototype)
import Say

-- ---- bytes and texts

-- This input gets exactly this output and this exit status. Each character of a
-- text stands for the byte with its number.
asks :: String -> String -> Word8 -> Say
asks input output status = is (prototype (bytes input) == (bytes output, status))

bytes :: String -> [Word8]
bytes = map (\c -> fromIntegral (fromEnum c))

signs :: [Word8] -> String
signs = map (\b -> toEnum (fromIntegral b))

-- A byte that does not end a line.
inside :: Word8 -> Word8
inside b = if b == 10 then 32 else b

-- The digits of a number that is not negative.
digits :: Integer -> String
digits n = if n < 10 then [digit n] else digits (n `div` 10) ++ [digit (n `mod` 10)]

digit :: Integer -> Char
digit n = toEnum (48 + fromInteger n)

-- The two digits of a number from 0 to 99.
two :: Integer -> String
two n = [digit (n `div` 10), digit (n `mod` 10)]

-- The only complaint, as a line.
rateWrong :: String
rateWrong = "error: the first line must be the hourly rate in cents, only digits, as in 1500\n"

-- The slip of one hour on a weekday that pays so many cents.
oneHour :: Integer -> String
oneHour pay = "Hours 1:00\nOvertime 0:00\nSunday 0:00\nPay " ++ digits (pay `div` 100) ++ "." ++ two (pay `mod` 100) ++ "\n"

-- The slip of a person who did not work.
noWork :: String
noWork = "Hours 0:00\nOvertime 0:00\nSunday 0:00\nPay 0.00\n"

-- What the slip says about these bad lines.
badLines :: [String] -> String
badLines = concatMap (\l -> "Bad line: " ++ l ++ "\n")

-- ---- the examples

-- The examples of OUTSIDE.md: those where something is wrong with what I typed
-- have the status 1, and the others 0.
-- not proved: not attempted yet
p_examples :: Bool -> Say
p_examples wrong = each (if wrong then wrongInputs else goodInputs) (\(input, output) -> asks input output (if wrong then 1 else 0))

goodInputs :: [(String, String)]
goodInputs =
  [ ("1500\nMon 08:00-16:30\nSun 10:00-12:00\n", "Hours 10:30\nOvertime 0:00\nSunday 2:00\nPay 172.50\n")
  , ("1001\r\nSat 10:00-10:30\r\nSat 11:00-11:30", "Hours 1:00\nOvertime 0:00\nSunday 0:00\nPay 10.01\n")
  , ("1500\n", "Hours 0:00\nOvertime 0:00\nSunday 0:00\nPay 0.00\n")
  , ("0150000\nMon 09:00-10:00\n", "Hours 1:00\nOvertime 0:00\nSunday 0:00\nPay 1500.00\n")
  , ("-1500\nMon 09:00-10:00\n", "Hours 1:00\nOvertime 0:00\nSunday 0:00\nPay 0.00\n") ]

wrongInputs :: [(String, String)]
wrongInputs =
  [ ("1235\nMon 22:00-06:30\nTue 09:00-09:00\nWed 8:00-12:00\nThu 07:05-17:12\n", "Hours 42:37\nOvertime 2:37\nSunday 0:00\nPay 542.47\nBad line: Wed 8:00-12:00\n")
  , ("1001\nSat 10:00-10:30\n\n", "Hours 0:30\nOvertime 0:00\nSunday 0:00\nPay 5.01\nBad line: \n")
  , ("1200\nMon 09:00-10:00\r\r\nTue 09:00-10:00\r\nM\252ller\0\n", "Hours 1:00\nOvertime 0:00\nSunday 0:00\nPay 12.00\nBad line: Mon 09:00-10:00\r\nBad line: M\252ller\0\n")
  , ("15.00\nMon 09:00-10:00\n", rateWrong)
  , ("Mon 09:00-10:00\nTue 9:00-10:00\n", rateWrong)
  , ("", rateWrong) ]

-- ---- the slip

-- With a right rate the output is the slip that `payslip` gives for the rate
-- and all lines after the first, whatever bytes they have and whether they end
-- as on Windows or not, but never with commas in the pay. The status is 1 if
-- the slip names a bad line, and otherwise 0.
-- not proved: not attempted yet
p_slip :: Integer -> [(Bool, Either [Word8] (Integer, (Integer, Integer)))] -> Say
p_slip r ls = each [r, 1000 * r] (\rate -> asks (written rate ++ "\n" ++ concatMap typed ls) (slip rate) (if null (drop 4 (lines (slip rate))) then 0 else 1))
  where
    slip :: Integer -> String
    slip rate = noCommas 4 (payslip rate (map (clockLine . snd) ls))

-- The rate as I write it.
written :: Integer -> String
written n = if n < 0 then '-' : digits (negate n) else digits n

-- A line of the clock: any bytes, or a day and two times made from numbers.
clockLine :: Either [Word8] (Integer, (Integer, Integer)) -> String
clockLine (Left t) = signs (map inside t)
clockLine (Right (d, (a, b))) = take 3 (drop (3 * fromInteger (d `mod` 7)) "SunMonTueWedThuFriSat") ++ " " ++ time (97 * a) ++ "-" ++ time (97 * b)

-- A minute as a time of day, starting again at midnight.
time :: Integer -> String
time n = two (n `mod` 1440 `div` 60) ++ ":" ++ two (n `mod` 60)

-- The line with its end, as on Windows or not. If the last byte of the line is
-- a carriage return, the one of Windows has to follow so that it is kept.
typed :: (Bool, Either [Word8] (Integer, (Integer, Integer))) -> String
typed (windows, l) = clockLine l ++ (if windows || take 1 (reverse (clockLine l)) == "\r" then "\r\n" else "\n")

-- The text without the commas in its first lines, as many as the number
-- says. My wish let `payslip` choose whether a pay from 1000.00 up has them;
-- the program has no choice.
noCommas :: Integer -> String -> String
noCommas _ [] = []
noCommas n (c : cs)
  | n == 0 = c : cs
  | c == ',' = noCommas n cs
  | c == '\n' = c : noCommas (n - 1) cs
  | otherwise = c : noCommas n cs

-- ---- lines

-- The line feed of the last line may be missing if the line has any byte, even
-- if it is only a carriage return, whatever the input is.
-- not proved: not attempted yet
p_lastLineFeed :: [Word8] -> Word8 -> Say
p_lastLineFeed more b =
  each ["", "1200", "1200\n", "1200\nMon 09:00-10:00"] (\start ->
    each [inside b, 13] (\end ->
      is (prototype (bytes start ++ more ++ [end]) == prototype (bytes start ++ more ++ [end, 10]))))

-- Each empty line after the rate is a bad line, also at the end of the input,
-- and so is a last line with only a carriage return. If there are none, the
-- output is only the slip of a person who did not work, and the status is 0.
-- not proved: not attempted yet
p_emptyLines :: [Bool] -> Say
p_emptyLines windows =
  asks empties (noWork ++ badLines (map (const "") windows)) (if null windows then 0 else 1)
    /\ asks (empties ++ "\r") (noWork ++ badLines ("" : map (const "") windows)) 1
  where
    empties :: String
    empties = "1200\n" ++ concatMap (\w -> if w then "\r\n" else "\n") windows

-- A bad line is repeated byte by byte, whatever bytes it has, and only the
-- carriage return right before the line feed is dropped. A good line with a
-- blank, a byte 0, a second carriage return or the invisible mark of some
-- editors before or after it is a bad one, and a carriage return in the middle
-- does not end a line.
-- not proved: not attempted yet
p_bytesRepeated :: [[Word8]] -> Say
p_bytesRepeated ts = asks ("1200\nTue 09:00-10:00\n" ++ concatMap (++ "\r\n") bad) (oneHour 1200 ++ badLines bad) 1
  where
    bad :: [String]
    bad = map (\t -> 'x' : signs (map inside t)) ts ++ [good ++ " ", ' ' : good, good ++ "\t", good ++ "\0", good ++ "\r", "\239\187\191" ++ good, good ++ "\r" ++ good]
    good :: String
    good = "Mon 09:00-10:00"

-- Digits of another script, here Arabic and wide ones as most files have them,
-- two or three bytes for each, do not count as digits: in a time they make a
-- bad line, and in the rate a wrong rate.
-- not proved: not attempted yet
p_otherDigits :: Integer -> Say
p_otherDigits n =
  each ["\217" ++ [toEnum (160 + value)], "\239\188" ++ [toEnum (144 + value)]] (\other ->
    asks ("1200\nMon 0" ++ other ++ ":00-10:00\n") (noWork ++ badLines ["Mon 0" ++ other ++ ":00-10:00"]) 1
      /\ asks (other ++ "\nMon 09:00-10:00\n") rateWrong 1
      /\ asks ("1" ++ other ++ "\nMon 09:00-10:00\n") rateWrong 1)
  where
    value :: Int
    value = fromInteger (n `mod` 10)

-- ---- the rate

-- One hour pays exactly the rate, in cents, with as many digits as I like and
-- without commas. Leading zeros do not matter, and with a minus before them the
-- pay is 0.00.
-- not proved: not attempted yet
p_rate :: Integer -> Integer -> Say
p_rate big r =
  each [abs r, 100000 * abs r, 10000000000000000000 * abs big + abs r] (\rate ->
    each ["", "0", "000000000000000000000000"] (\zeros ->
      asks (zeros ++ digits rate ++ "\nMon 09:00-10:00\n") (oneHour rate) 0
        /\ asks ("-" ++ zeros ++ digits rate ++ "\nMon 09:00-10:00\n") (oneHour 0) 0))

-- If the first line is no rate, the complaint is all that I get, and the status
-- is 1, whatever comes after that line, and also if nothing does.
-- not proved: not attempted yet
p_wrongRate :: Integer -> [Word8] -> Word8 -> [Word8] -> Say
p_wrongRate a middle b rest =
  each (noRate (digits (abs a)) ++ [digits (abs a) ++ signs (map inside middle ++ [strange b]) ++ "7"]) (\typo ->
    each ["", "\n", "\r\n", "\nMon 09:00-10:00\n", "\n" ++ signs rest] (\behind ->
      asks (typo ++ behind) rateWrong 1))

-- First lines that are no rate, made from some digits: nothing, a blank before
-- or after, a point, a comma, a wrong sign or only a sign, a word, a second
-- carriage return, the invisible mark of some editors, and a line of the clock.
noRate :: String -> [String]
noRate n = ["", " ", ' ' : n, n ++ " ", '\t' : n, n ++ "\t", n ++ ".00", n ++ ".", "." ++ n, n ++ ",00", "1," ++ n, "1 " ++ n, '+' : n, "--" ++ n, "- " ++ n, "-", n ++ "-", n ++ " cents", "0x" ++ n, n ++ "e2", '(' : n ++ ")", n ++ "\0", n ++ "\r\r", "\239\187\191" ++ n, "Mon 09:00-10:00"]

-- A byte that is neither a digit nor the end of a line.
strange :: Word8 -> Word8
strange b = if b == 10 || (48 <= b && b <= 57) then 32 else b
