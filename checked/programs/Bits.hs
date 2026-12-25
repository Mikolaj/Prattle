-- | Operations on bits, and unsigned 64-bit numbers.
module Bits (low, high, glued, bytes, split, part, flipped, mixed, gap, widened, down) where

import Data.Bits (complement, shiftL, shiftR, xor, (.&.), (.|.))
import Data.Word (Word64, Word8)

low, high :: Word8 -> Word8
low x = x .&. 0x0f
high x = x `shiftR` 4

glued :: Word8 -> Word8 -> Word8
glued x y = x `shiftL` 4 .|. y

-- | Three bytes as one number, the first being the highest.
bytes :: Word8 -> Word8 -> Word8 -> Word64
bytes a b c = (fromIntegral a `shiftL` 8 .|. fromIntegral b) `shiftL` 8 .|. fromIntegral c

-- | The lowest 5 bits as a number, and the rest, as in a decoder for variable
-- lengths.
split :: Word64 -> (Word64, Word64)
split x = (x .&. 31, x `shiftR` 5)

-- | The number from the byte at an unknown position upwards.
part :: Word64 -> Int -> Word64
part x i = x `shiftR` (8 * i)

flipped :: Word64 -> Word64
flipped x = complement x

mixed :: Word64 -> Word64 -> Word64
mixed x y = (x `xor` y) .&. 0xff

gap :: Word64 -> Word64 -> Word64
gap x y = if x <= y then y - x else x - y

widened :: Word8 -> Word64
widened x = 256 * fromIntegral x

down :: Word64 -> [Word8]
down 0 = []
down n = fromIntegral n : down (n - 1)
