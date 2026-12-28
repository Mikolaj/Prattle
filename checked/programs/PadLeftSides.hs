-- | The two sides of a law of `PadLeft.hs` that Liquid Haskell proves there,
-- each as a function, so that a theorem can be about the Core of both:
-- `leftPadObvious :: n:Int -> c:a -> xs:[a] -> { leftPad n c xs = if (size xs <
-- n) then (replicate (n - size xs) c ++ xs) else xs }`
module PadLeftSides where

import PadLeft
import Prelude hiding (max, replicate, (++), (!!))

leftPadObvious_left, leftPadObvious_right :: Int -> a -> [a] -> [a]
leftPadObvious_left n c xs = leftPad n c xs
leftPadObvious_right n c xs = if size xs < n then replicate (n - size xs) c ++ xs else xs
