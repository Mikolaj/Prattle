-- | The student loan program. Each line of the input is a question, and for
-- each the output has a line with the whole pounds to hold back or with a
-- complaint.
--
-- The input and the output are specified in @OUTSIDE.md@ in
-- @checked/proofs/loanprogram/@, and the words used here are those of that
-- page. 'deduction' calculates what to hold back.
module LoanProgram (prototype) where

import Data.Word (Word8)
import Loan (Loan (..), Paid (..), deduction)

-- | From the bytes of the input to the bytes of the output and the exit status.
prototype :: [Word8] -> ([Word8], Word8)
prototype input = (map toByte (unlines (map answer found)), exitStatus found)
  where
    found = map readLine (lines (map toCharacter input))

-- The meaning of a line of the input.
data Line
  = NoWord
  | Question Loan Paid Integer  -- the pay is in pence
  | Wrong String  -- the complaint

-- The line of the output, without its line feed.
answer :: Line -> String
answer NoWord = ""
answer (Question loan paid pay) = show (deduction loan paid pay)
answer (Wrong complaint) = complaint

-- 1 if at least one line is wrong.
exitStatus :: [Line] -> Word8
exitStatus [] = 0
exitStatus (Wrong _ : _) = 1
exitStatus (_ : others) = exitStatus others

readLine :: String -> Line
readLine line = case wordsOf line of
  [] -> NoWord
  [first, second, third] -> readThreeWords first second third
  _ -> Wrong "error: write loan, how often and pay, as in plan1 weekly 650.00"

-- The words are checked in the order of the page, and the complaint is about
-- the first one that is wrong.
readThreeWords :: String -> String -> String -> Line
readThreeWords first second third = case readLoan first of
  Nothing ->
    Wrong "error: the loan must be plan1, plan2, plan4, plan5 or postgraduate"
  Just loan -> case readHowOften second of
    Nothing ->
      Wrong "error: how often must be weekly, twoweekly, fourweekly or monthly"
    Just paid -> case readPay third of
      Nothing ->
        Wrong "error: the pay must be pounds, or pounds and pence, \
              \as in 650 or 650.00"
      Just pay -> Question loan paid pay

readLoan :: String -> Maybe Loan
readLoan word = lookup (map small word) loans

loans :: [(String, Loan)]
loans =
  [ ("plan1", Plan1)
  , ("plan2", Plan2)
  , ("plan4", Plan4)
  , ("plan5", Plan5)
  , ("postgraduate", Postgraduate)
  ]

readHowOften :: String -> Maybe Paid
readHowOften word = lookup (map small word) waysToBePaid

waysToBePaid :: [(String, Paid)]
waysToBePaid =
  [ ("weekly", Weekly)
  , ("twoweekly", TwoWeekly)
  , ("fourweekly", FourWeekly)
  , ("monthly", Monthly)
  ]

-- Turns a capital letter into a small one. Any other character stays as it is.
small :: Char -> Char
small c = case lookup c (zip capitals smalls) of
  Nothing -> c
  Just s -> s
  where
    capitals = "ABCDEFGHIJKLMNOPQRSTUVWXYZ"
    smalls = "abcdefghijklmnopqrstuvwxyz"

-- Reads the pay, with or without a minus, in pence.
readPay :: String -> Maybe Integer
readPay ('-' : word) = case readAmount word of
  Nothing -> Nothing
  Just pence -> Just (negate pence)
readPay word = readAmount word

-- Reads pounds, or pounds and pence, and returns pence.
readAmount :: String -> Maybe Integer
readAmount word = case span isDigit word of
  ("", _) -> Nothing
  (pounds, "") -> Just (100 * number pounds)
  (pounds, ['.', tens, ones])
    | isDigit tens && isDigit ones ->
        Just (100 * number pounds + number [tens, ones])
  _ -> Nothing

isDigit :: Char -> Bool
isDigit c = '0' <= c && c <= '9'

-- The number written with these digits.
number :: String -> Integer
number digits = numberFrom 0 digits

-- The same, if the digits before these ones stand for the number @before@.
numberFrom :: Integer -> String -> Integer
numberFrom !before [] = before
numberFrom !before (d : ds) = numberFrom (10 * before + digitValue d) ds

digitValue :: Char -> Integer
digitValue d = toInteger (fromEnum d - fromEnum '0')

-- The words of a line, without the blanks. The 'words' of the Prelude cannot be
-- used, since it treats more characters as blanks than the page does.
wordsOf :: String -> [String]
wordsOf line = filter (/= "") (pieces line)

-- The line split at each blank. A piece is empty where a blank is next to
-- another one or at an end of the line.
pieces :: String -> [String]
pieces [] = [""]
pieces (c : cs)
  | isBlank c = "" : pieces cs
  | otherwise = putBefore c (pieces cs)

-- Puts the character before the first piece.
putBefore :: Char -> [String] -> [String]
putBefore c [] = [[c]]
putBefore c (piece : others) = (c : piece) : others

isBlank :: Char -> Bool
isBlank c = c == ' ' || c == '\t' || c == '\r'

-- The character with the number of this byte, from 0 to 255. It always exists.
toCharacter :: Word8 -> Char
toCharacter b = toEnum (fromIntegral b)

-- The byte with the number of this character. The output has only characters
-- below 128, so nothing is lost.
toByte :: Char -> Word8
toByte c = fromIntegral (fromEnum c)
