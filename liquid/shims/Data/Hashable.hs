-- replaces the package hashable, for the module that imports it; no row of the
-- list is about it
module Data.Hashable (Hashable (..)) where
class Hashable a where { hashWithSalt :: Int -> a -> Int; hash :: a -> Int; hash = hashWithSalt 0 }
instance Hashable Int where hashWithSalt = (+)
instance Hashable Bool where hashWithSalt s b = if b then s + 1 else s
