{-# LANGUAGE MagicHash #-}
-- | What GHC compiles specially, although the library has source code
-- for it; the constructors of a number, which is a single value here;
-- and an operation that reads the tag of a pointer. The source code of
-- `unsafeCoerce` leads back to itself and does not terminate, where GHC has a
-- value. All of these have to be refused, and must never run on silently.
module Coerce where

import GHC.Exts (Int (..), dataToTag#, unsafeCoerce#)
import GHC.Num.Integer (Integer (..))
import GHC.Num.Natural (Natural (..))
import GHC.Prim (dataToTagLarge#, dataToTagSmall#)
import Unsafe.Coerce (unsafeCoerce)

-- what the linker has to refuse, and with which messages: test.py reads these
-- lines
-- refused t_hash t_list t_unsafe: unsafeEqualityProof: built into GHC
-- refused t_tagEight t_tagInteger t_tagNatural: no form for the use without its type of dataToTagSmall#

newtype Age = Age Int
data Seven = A1 | A2 | A3 | A4 | A5 | A6 | A7
data Eight = B1 | B2 | B3 | B4 | B5 | B6 | B7 | B8

t_unsafe, t_list, t_hash, t_plain, t_tagInteger, t_tagNatural, t_tagSeven, t_tagEight, t_tagLarge :: [Int]
t_unsafe = [unsafeCoerce (Age 7)]
t_list = unsafeCoerce [Age 1, Age 2]
t_hash = [unsafeCoerce# (Age 7)]
t_plain = [case Age 7 of Age n -> n]
t_tagInteger = [I# (dataToTag# (5 :: Integer))]
t_tagNatural = [I# (dataToTag# (5 :: Natural))]
-- inside a function, since otherwise GHC knows the constructor and computes its
-- number at once
seven, large :: Int -> Int
seven n = small (case n of { 0 -> A1; _ -> A7 }) where small x = I# (dataToTagSmall# (x :: Seven))
large n = tag (case n of { 0 -> B1; 1 -> B7; _ -> B8 }) where tag x = I# (dataToTagLarge# (x :: Eight))
eight :: Eight -> Int
eight x = I# (dataToTagSmall# x)
t_tagSeven = map seven [0, 1]
t_tagEight = map eight [B1, B7, B8]
t_tagLarge = map large [0, 1, 2]
