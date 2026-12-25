-- | A recursion over what remains of a list of bytes after a function argument
-- has consumed a part.
module Rests (times) where
import Data.Word (Word8)
import Numeric.Natural (Natural)
times :: Natural -> ([Word8] -> Maybe (Bool, [Word8])) -> [Word8] -> Maybe [Word8]
times 0 _ xs = Just xs
times n f xs = case f xs of { Nothing -> Nothing; Just (_, ys) -> times (n - 1) f ys }
