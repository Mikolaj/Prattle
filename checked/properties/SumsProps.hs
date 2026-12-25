-- | What the prototype is for: it reads back each list that was written as a
-- check byte and differences, and accepts nothing else.
module SumsProps where

import Data.Word (Word8)
import Say
import Sums (prototype)

-- | The differences of a list, given the element before it.
differences :: Word8 -> [Word8] -> [Word8]
differences _ [] = []
differences before (x : xs) = x - before : differences x xs

added :: [Word8] -> Word8
added [] = 0
added (x : xs) = x + added xs

written :: [Word8] -> [Word8]
written xs = added xs : differences 0 xs

p_readsBack :: [Word8] -> Say
p_readsBack xs = is (prototype (written xs) == (xs, 0))

p_onlyWritten :: [Word8] -> Say
p_onlyWritten input = is (snd (prototype input) == 0) ==> is (written (fst (prototype input)) == input)

p_refuses :: [Word8] -> Say
p_refuses input = is (snd (prototype input) /= 0) ==> is (prototype input == ([], 2))
