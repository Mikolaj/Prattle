{-# LANGUAGE DuplicateRecordFields #-}
-- | Two records with a field of the same name.
module Records where
data A = MkA { pad :: Int, x :: Int }
data B = MkB { x :: Int, pad2 :: Int }
first, ax :: A -> Int
first (MkA _ v) = v
ax MkA{x = v} = v
second, bx :: B -> Int
second (MkB v _) = v
bx MkB{x = v} = v
