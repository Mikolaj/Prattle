-- | Types of the program and of GHC's packages whose modules share a name. No
-- theorem may be about one and mean the other.
module Names where

import Data.Array.Base qualified as Own
import Data.Array.Unboxed (UArray)
import GHC.Internal.Types qualified as Own
import Numeric.Natural (Natural)

-- | GHC's `Bool` has `False` first.
turned :: Own.Bool -> Own.Bool
turned Own.True = Own.False
turned Own.False = Own.True

ours :: Own.UArray Natural Natural -> Own.UArray Natural Natural
ours Own.Tip = Own.Tip
ours (Own.Bin i e) = Own.Bin e i

theirs :: UArray Natural Natural -> UArray Natural Natural
theirs a = a
