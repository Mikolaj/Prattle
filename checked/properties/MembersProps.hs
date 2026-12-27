-- | What `each` means in a proof: a claim about every member of a list, once at
-- one type and with a claim that has two parts, and once at any type.
module MembersProps where

import Members (raised)
import Numeric.Natural (Natural)
import Say

p_members :: Natural -> [Natural] -> Say
p_members k xs = each xs (\x -> is (x <= raised k x) /\ is (raised k x == k + x))

nothingIn :: [a] -> Bool
nothingIn [] = True
nothingIn _ = False

p_anyMembers :: [a] -> Say
p_anyMembers xs = each xs (\_ -> is (not (nothingIn xs)))
