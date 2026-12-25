module Eval (Expr (..), eval) where

import Numeric.Natural

data Expr = Lit Integer | Var Natural | Add Expr Expr | Call Natural [Expr]

eval :: (Natural -> Integer) -> Expr -> Integer
eval _ (Lit n) = n
eval env (Var x) = env x
eval env (Add a b) = eval env a + eval env b
eval env (Call f ts) = apply f (map (eval env) ts)

apply :: Natural -> [Integer] -> Integer
apply 0 [a, b] = a - b
apply 1 [a, b] = a * b
apply _ _ = 0
