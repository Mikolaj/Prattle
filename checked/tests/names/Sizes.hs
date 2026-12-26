-- | A function of this module and one of another have the same name. No theorem
-- may be about one and mean the other.
module Sizes where

import Data.Shapes ()
import Numeric.Natural (Natural)

size :: Natural -> Natural
size x = x + 1
