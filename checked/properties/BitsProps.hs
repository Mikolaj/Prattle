-- | What the operations of `Bits` are for: the two halves of a byte give the
-- byte again, five bits and the rest give the number again, `bytes` and
-- `part` are inverse to each other, applying `flipped` or `mixed` twice
-- changes nothing, `gap` is the distance, and `down` counts to 0.
module BitsProps where

import Bits
import Data.Word (Word64, Word8)
import Say hiding (split)

-- | Which half is which, stated without `glued`, which could be swapped
-- together with them.
-- not proved: not attempted yet
p_halvesPlace :: Word8 -> Say
p_halvesPlace x = is (16 * high x + low x == x)

p_halves :: Word8 -> Say
p_halves x = is (low x <= 15) /\ is (high x <= 15) /\ is (glued (high x) (low x) == x)

p_splitBack :: Word64 -> Say
p_splitBack x = case split x of (a, b) -> is (a <= 31) /\ is (b <= 576460752303423487) /\ is (b * 32 + a == x)

p_bytesBack :: Word8 -> Word8 -> Word8 -> Say
p_bytesBack a b c = is (part n 2 == fromIntegral a) /\ is (mixed (part n 1) 0 == fromIntegral b) /\ is (mixed n 0 == fromIntegral c)
  where n = bytes a b c

p_flippedBack :: Word64 -> Say
p_flippedBack x = is (flipped (flipped x) == x) /\ is (flipped x + x == 18446744073709551615)

p_mixedBack :: Word64 -> Word64 -> Say
p_mixedBack x y = is (mixed (mixed x y) y == mixed x 0) /\ is (mixed x x == 0)

p_gapBack :: Word64 -> Word64 -> Say
p_gapBack x y = is (gap x y == gap y x) /\ (is (x <= y) ==> is (x + gap x y == y) /\ is (gap x y <= y))

p_widened :: Word8 -> Say
p_widened x = is (part (widened x) 1 == fromIntegral x) /\ is (mixed (widened x) 0 == 0)

-- not proved: the clause of the function after `==>` is longer than AnTT prints, and the handwritten one is stated for only one of the two functions that `tested` makes of it
p_downOne :: Word64 -> Say
p_downOne n = is (n < maxBound) ==> tested (n < 1000) (case down (n + 1) of { x : xs -> is (x == fromIntegral (n + 1)) /\ is (xs == down n); [] -> is False })

-- | The parts of a number: part 0 is the number, and each following part is
-- part 1 of the one before it.
p_partNext :: Word64 -> Word8 -> Say
p_partNext x k = is (part x 0 == x) /\ (is (k <= 6) ==> is (part x (fromIntegral k + 1) == part (part x (fromIntegral k)) 1))

-- not proved: not attempted yet
p_downEmpty :: Say
p_downEmpty = is (null (down 0))

-- | For any number, not only one of three bytes: what is above the lowest byte.
-- not proved: not attempted yet
p_partOne :: Word64 -> Say
p_partOne x = is (part x 1 * 256 + mixed x 0 == x) /\ is (part x 1 < 72057594037927936) /\ is (mixed x 0 <= 255)

-- | The second half of `p_partNext` without its premise, which is not needed:
-- from the eighth byte on, both sides are 0.
-- not proved: not attempted yet
p_partNextAny :: Word64 -> Word8 -> Say
p_partNextAny x k = is (part x (fromIntegral k + 1) == part (part x (fromIntegral k)) 1)
