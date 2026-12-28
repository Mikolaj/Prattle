-- From liquidhaskell, tests/pos/RBTree_height.hs; Copyright (c) 2013-2014,
-- Ranjit Jhala, BSD-3-Clause, see LICENSES/liquidhaskell.txt and THIRD-PARTY.md
{-@ LIQUID "--no-termination"   @-}
{-@ LIQUID "--no-totality"      @-}

module RBTree_height where

data RBTree a = Leaf 
              | Node Color a !(RBTree a) !(RBTree a)
              deriving (Show)

data Color = B -- ^ Black
           | R -- ^ Red
           deriving (Eq,Show)

{-@ append :: y:a -> l:RBT a -> r:RBTN a {(bh l)} -> RBTN a {(bh l)} @-}
append :: a -> RBTree a -> RBTree a -> RBTree a

append _ Leaf r                               
  = r

append _ l Leaf                               
  = l

append piv (Node R lx ll lr) (Node R rx rl rr)  
  = case append piv lr rl of 
     Node R x lr' rl' -> Node R x (Node R lx ll lr') (Node R rx rl' rr)
     lrl              -> Node R lx ll (Node R rx lrl rr)

append piv (Node B lx ll lr) (Node B rx rl rr)  
  = case append piv lr rl of 
      Node R x lr' rl' -> Node R x (Node B lx ll lr') (Node B rx rl' rr)
      lrl              -> lbalS lx ll (Node B rx lrl rr)

append piv l@(Node B _ _ _) (Node R rx rl rr)   
  = Node R rx (append piv l rl) rr

append piv l@(Node R lx ll lr) r@(Node B _ _ _) 
  = Node R lx ll (append piv lr r)

{-@ lbalS  :: k:a -> l:RBT a -> r:RBTN a {1 + (bh l)} -> RBTN a {1 + (bh l)} @-}
lbalS k (Node R x a b) r              = Node R k (Node B x a b) r
lbalS k l (Node B y a b)              = let t = rbal k l (Node R y a b) in t 
lbalS k l (Node R z (Node B y a b) c) = Node R y (Node B k l a) (rbal z b (makeRed c))
lbalS k l r                           = unsafeError "nein"

{-@ rbal  :: k:a -> l:RBT a -> RBTN a {(bh l)} -> RBTN a {1 + (bh l)} @-}
rbal x a (Node R y b (Node R z c d))  = Node R y (Node B x a b) (Node B z c d)
rbal x a (Node R z (Node R y b c) d)  = Node R y (Node B x a b) (Node B z c d)
rbal x l r                            = Node B x l r

{-@ makeRed :: l:RBT a -> RBTN a {(bh l) - 1} @-}
makeRed (Node B x l r) = Node R x l r
makeRed _              = unsafeError "nein"

{-@ type RBT a    = {v: RBTree a | (isBH v) }   @-}

{-@ type RBTN a N = {v: RBT a  | (bh v) = N }   @-}

{-@ measure isBH        :: RBTree a -> Bool
      isBH Leaf         = true
      isBH (Node c x l r) = ((isBH l) && (isBH r) && (bh l) = (bh r))
  @-}

{-@ measure bh        :: RBTree a -> Int
      bh Leaf         = 0
      bh (Node c x l r) = (bh l) + (if (c == R) then 0 else 1) 
  @-}

-- What the module imports from Language.Haskell.Liquid.Prelude: from
-- liquidhaskell, liquid-prelude/src/Language/Haskell/Liquid/Prelude.hs;
-- Copyright (c) 2013-2014, Ranjit Jhala, BSD-3-Clause, see
-- LICENSES/liquid-prelude.txt
{-@ ignore unsafeError @-}
{-# NOINLINE unsafeError #-}
unsafeError :: String -> a
unsafeError = error
