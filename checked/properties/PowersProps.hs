-- | What holds for the functions of `Powers`, for all arguments.
module PowersProps where

import Numeric.Natural (Natural)
import Powers
import Say

divides :: Integer -> Integer -> Bool
divides d n = if d == 0 then n == 0 else n `rem` d == 0

-- not proved: not attempted yet
p_shared_divides_both :: Integer -> Integer -> Say
p_shared_divides_both a b =
  is (divides (shared a b) a) /\ is (divides (shared a b) b) /\ is (shared a b >= 0)

-- | No common divisor is larger: each one divides it.
-- not proved: not attempted yet
p_shared_greatest :: Integer -> Integer -> Integer -> Say
p_shared_greatest d a b = is (divides d a && divides d b) ==> is (divides d (shared a b))

-- | Written with the program in view.
-- not proved: not attempted yet
p_sharedWith6 :: [Integer] -> Say
p_sharedWith6 ns = is (sharedWith6 ns == map (shared 6) ns)

-- not proved: not attempted yet
p_power_none :: Integer -> Say
p_power_none b = is (power b 0 == 1) /\ is (power b 1 == b)

-- not proved: not attempted yet
p_power_sum :: Integer -> Natural -> Natural -> Say
p_power_sum b m n = tested (m < 1000 && n < 1000) $ is (power b (m + n) == power b m * power b n)
