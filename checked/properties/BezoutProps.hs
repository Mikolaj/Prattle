-- | What `gcdE` is for: I have two whole numbers of any size, negative or zero
-- as they come, and I want their greatest common divisor together with a reason
-- to believe it: a factor for each number, so that the two multiples add up to
-- the divisor. The sum has to be right as it stands, with the sign that the
-- divisor was given. The divisor of zero and zero is zero, since every number
-- divides both and no other number is a sum of multiples of them.
-- free: gcdE: the sign of the divisor, which may also change when the two numbers change places
-- free: gcdE: which of the many fitting pairs of factors comes, and how large the factors are
-- free: gcdE: the factor of a number that is zero
module BezoutProps where

import Gcd (gcdE)
import Say

divides :: Integer -> Integer -> Bool
divides d n = if d == 0 then n == 0 else n `rem` d == 0

-- The first number times its factor plus the second number times its factor is
-- the divisor that you give me, including its sign.
-- not proved: the plain function is not connected to the program yet
p_isSum :: Integer -> Integer -> Say
p_isSum x y = case gcdE x y of (g, u, v) -> is (x * u + y * v == g)

-- What you give me as the divisor divides both numbers. Zero divides only zero.
-- not proved: the plain function is not connected to the program yet
p_dividesBoth :: Integer -> Integer -> Say
p_dividesBoth x y = case gcdE x y of
  (g, _, _) -> is (divides g x) /\ is (divides g y)

-- No common divisor is missed: whatever number I multiply both of mine by, it
-- divides the divisor that you give me for the products.
-- not proved: the plain function is not connected to the program yet
p_greatest :: Integer -> Integer -> Integer -> Say
p_greatest d a b = case gcdE (d * a) (d * b) of (g, _, _) -> is (divides d g)
