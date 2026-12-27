-- | How the two lists and the two `Maybe`s are related: nothing is lost by
-- converting there and back, joining is that of GHC's lists, and the first
-- value is found after any number of gaps.
-- no answer: firstThere: the elements may be of any type, and each property is about lists of numbers
-- no answer: joined: the elements may be of any type, and each property is about lists of numbers
-- no answer: known: the elements may be of any type, and each property is about lists of numbers
-- no answer: ours: the elements may be of any type, and each property is about lists of numbers
-- no answer: theirs: the elements may be of any type, and each property is about lists of numbers
module NamesakesProps where

import Namesakes
import Numeric.Natural (Natural)
import Prelude hiding (Maybe (..))
import Prelude qualified as GHC
import Say

p_comesBack :: [GHC.Maybe Natural] -> Say
p_comesBack xs = is (theirs (ours xs) == xs)

p_joinedAlike :: [GHC.Maybe Natural] -> [GHC.Maybe Natural] -> Say
p_joinedAlike xs ys = is (theirs (joined (ours xs) (ours ys)) == xs ++ ys)

-- | A list after as many gaps as the first list has elements.
behind :: [Bool] -> [GHC.Maybe Natural] -> [GHC.Maybe Natural]
behind [] xs = xs
behind (_ : gs) xs = GHC.Nothing : behind gs xs

p_firstBehindGaps :: [Bool] -> Natural -> [GHC.Maybe Natural] -> Say
p_firstBehindGaps gs x xs = is (known (firstThere (ours (behind gs (GHC.Just x : xs)))) == GHC.Just x)
