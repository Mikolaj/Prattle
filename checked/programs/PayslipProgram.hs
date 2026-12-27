-- | The payslip program. The input is the hourly rate and the lines of one
-- person's clock, and the output is the slip, or one line of complaint about
-- the rate.
--
-- The input and the output are specified in @OUTSIDE.md@ in
-- @checked/proofs/payslipprogram/@. 'payslip' calculates what the slip says.
module PayslipProgram (prototype) where

import Data.Word (Word8)
import Payslip (payslip)

-- | From the bytes of the input to the bytes of the output and the exit status.
prototype :: [Word8] -> ([Word8], Word8)
prototype input = (map toByte output, status)
  where
    (output, status) =
      answer (map withoutReturn (lines (map toCharacter input)))

-- From the lines of the input to the output and the exit status.
answer :: [String] -> (String, Word8)
answer [] = wrongRate
answer (first : clockLines) = case readRate first of
  Nothing -> wrongRate
  Just rate -> withStatus (payslip rate clockLines)

wrongRate :: (String, Word8)
wrongRate =
  ( "error: the first line must be the hourly rate in cents, only digits, \
    \as in 1500\n"
  , 1 )

-- The first four lines of a slip are always there. Each line after them names a
-- bad line of the clock.
withStatus :: String -> (String, Word8)
withStatus slip = case drop 4 (lines slip) of
  [] -> (slip, 0)
  _ -> (slip, 1)

-- The line without the one carriage return that Windows puts at its end.
withoutReturn :: String -> String
withoutReturn [] = []
withoutReturn ['\r'] = []
withoutReturn (c : cs) = c : withoutReturn cs

-- The rate in cents: digits, with or without a minus before them.
readRate :: String -> Maybe Integer
readRate ('-' : digits) = case readDigits digits of
  Nothing -> Nothing
  Just cents -> Just (negate cents)
readRate digits = readDigits digits

-- The number written with these characters, if they are digits and there is at
-- least one.
readDigits :: String -> Maybe Integer
readDigits "" = Nothing
readDigits digits
  | all isDigit digits = Just (numberFrom 0 digits)
  | otherwise = Nothing

isDigit :: Char -> Bool
isDigit c = '0' <= c && c <= '9'

-- The number written with these digits, if those before them stand for
-- @before@.
numberFrom :: Integer -> String -> Integer
numberFrom !before [] = before
numberFrom !before (d : ds) = numberFrom (10 * before + digitValue d) ds

digitValue :: Char -> Integer
digitValue d = toInteger (fromEnum d - fromEnum '0')

-- The character with the number of this byte, from 0 to 255. It always exists.
toCharacter :: Word8 -> Char
toCharacter b = toEnum (fromIntegral b)

-- The byte with the number of this character. The output has only characters of
-- the program's texts and of the input, so nothing is lost.
toByte :: Char -> Word8
toByte c = fromIntegral (fromEnum c)
