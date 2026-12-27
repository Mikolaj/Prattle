-- | A function for testing one feature of the tool: what `each` says about the
-- members of a list, in a property that is to be proved.
module Members (raised) where

import Numeric.Natural (Natural)

raised :: Natural -> Natural -> Natural
raised k x = x + k
