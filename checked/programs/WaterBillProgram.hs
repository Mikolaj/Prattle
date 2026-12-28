-- | `waterBill` as a program from bytes to bytes.
module WaterBillProgram (prototype) where

import Data.Char (chr, ord)
import Data.Word (Word8)
import WaterBill (waterBill)

-- | From all bytes of the input to the bytes of the output and the exit status.
--
-- Each byte is read as the character with the same number, 0 to 255, even if it
-- is no ASCII character. `waterBill` treats such a character like any letter,
-- and all characters of its answer are ASCII or from the input. So a name in
-- UTF-8, or in any other encoding, is printed with the bytes that it had in the
-- input.
prototype :: [Word8] -> ([Word8], Word8)
prototype input = (map (fromIntegral . ord) answer, if good then 0 else 1)
  where (answer, good) = waterBill (map (chr . fromIntegral) input)
