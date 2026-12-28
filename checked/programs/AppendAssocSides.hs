-- | The two sides of a law of `AppendAssoc.hs` that Liquid Haskell proves
-- there, each as a function, so that a theorem can be about the Core of both:
-- `assocP :: xs:[a] -> ys:[a] -> zs:[a] -> { xs ++ (ys ++ zs) == (xs ++ ys) ++
-- zs }`
module AppendAssocSides where

import AppendAssoc qualified as L

assocP_left, assocP_right :: [a] -> [a] -> [a] -> [a]
assocP_left xs ys zs = xs L.++ (ys L.++ zs)
assocP_right xs ys zs = (xs L.++ ys) L.++ zs
