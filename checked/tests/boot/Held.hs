-- | Holder.hs imports this module through its .hs-boot file, where T has no
-- constructors. A theorem about `size` has to be about the T with two.
module Held where

import Holder (same)
import Numeric.Natural (Natural)

data T a = Empty | Full a a

size :: T a -> Natural
size t = case same t of { Empty -> 0; Full _ _ -> 2 }
