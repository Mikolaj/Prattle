-- | A small prototype that shows the final theorem once with nothing left open
-- except the Rattle program.
--
-- The input is a check byte and then a list of differences. The output is the
-- list whose differences they are. The check byte is the sum of the output,
-- modulo 256. If it is wrong or missing, the status is 2.
module Sums (prototype) where

import Control.Monad (guard)
import Data.Word (Word8)
import Numeric.Natural (Natural)

-- | The complete program: from its input to its output and exit status.
prototype :: [Word8] -> ([Word8], Word8)
prototype input = case decode input of
  Just out -> (out, 0)
  Nothing -> ([], 2)

decode :: [Word8] -> Maybe [Word8]
decode (check : differences) = do
  let out = sums 0 differences
  guard (total 0 out == fromIntegral check)
  pure out
decode [] = Nothing

-- | The running sums of a list, added to the sum before it.
sums :: Natural -> [Word8] -> [Word8]
sums _ [] = []
sums before (difference : rest) = fromIntegral now : sums now rest
 where
  now = (before + fromIntegral difference) `mod` 256

-- | The sum of a list, modulo 256, added to the sum before it.
total :: Natural -> [Word8] -> Natural
total before [] = before
total before (byte : rest) =
  total ((before + fromIntegral byte) `mod` 256) rest
