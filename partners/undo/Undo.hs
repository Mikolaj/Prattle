module Undo where

import Data.List (reverse)

-- | The steps after one more step. The argument has the last step first, and
-- the result has it last.
undo :: Integer -> [Integer] -> [Integer]
undo x done = reverse (x : done)
