-- | What `leftPad` returns, as Liquid Haskell proves: `leftPadObvious`, see
-- PadLeftSides.hs.
-- That is false for GHC's numbers where n - size xs wraps around below
-- minBound: hence the premise minBound + size xs <= n. The premise 0 <= size xs
-- is the type of `size` there.
-- free up to 43: size: a negative size is outside the premise; any other change is refused by `p_leftPadObvious`, but at arguments that are seldom drawn
module PadLeftProps where

import PadLeft
import PadLeftSides
import Prelude hiding (max, replicate, (++), (!!))
import Say

-- not proved: the theorem is leftPadObvious-both of proofs/padleft, for all types and without `n < 1000`, which only the test needs, since the result has n elements
p_leftPadObvious :: Eq a => Int -> a -> [a] -> Say
p_leftPadObvious n c xs = is (0 <= size xs && minBound + size xs <= n && n < 1000) ==> is (leftPadObvious_left n c xs == leftPadObvious_right n c xs)
