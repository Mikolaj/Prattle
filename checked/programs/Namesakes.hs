-- | Types with the same names as GHC's: the program defines a list and a
-- `Maybe` and uses those of GHC too. The constructors are in the other order,
-- so that no proof is accepted if one type is taken for the other.
module Namesakes (List (..), Maybe (..), mine, known, ours, theirs, joined, firstThere) where

import Prelude hiding (Maybe (..))
import Prelude qualified as GHC

data List a = Cons a (List a) | Nil

data Maybe a = Just a | Nothing

mine :: GHC.Maybe a -> Maybe a
mine GHC.Nothing = Nothing
mine (GHC.Just x) = Just x

known :: Maybe a -> GHC.Maybe a
known (Just x) = GHC.Just x
known Nothing = GHC.Nothing

ours :: [GHC.Maybe a] -> List (Maybe a)
ours [] = Nil
ours (x : xs) = Cons (mine x) (ours xs)

theirs :: List (Maybe a) -> [GHC.Maybe a]
theirs Nil = []
theirs (Cons x xs) = known x : theirs xs

joined :: List a -> List a -> List a
joined Nil ys = ys
joined (Cons x xs) ys = Cons x (joined xs ys)

-- | The first value that is present.
firstThere :: List (Maybe a) -> Maybe a
firstThere Nil = Nothing
firstThere (Cons Nothing xs) = firstThere xs
firstThere (Cons (Just x) _) = Just x
