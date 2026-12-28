-- | An evaluator of expressions over `Int64`, a constant folder for them, and a
-- wrong one, which swaps the operands of a subtraction.
module Folder where

import Data.Int (Int64)

data Un = Neg | Not

data Bin = Add | Sub | Mul

data Expr = Const Int64 | Arg | Un Un Expr | Bin Bin Expr Expr

unary :: Un -> Int64 -> Int64
unary Neg a = negate a
unary Not a = if a == 0 then 1 else 0

binary :: Bin -> Int64 -> Int64 -> Int64
binary Add a b = a + b
binary Sub a b = a - b
binary Mul a b = a * b

eval :: Expr -> Int64 -> Int64
eval (Const c) _ = c
eval Arg x = x
eval (Un u e) x = unary u (eval e x)
eval (Bin b e f) x = binary b (eval e x) (eval f x)

fold :: Expr -> Expr
fold (Un u e) = case fold e of { Const c -> Const (unary u c); e' -> Un u e' }
fold (Bin b e f) = case (fold e, fold f) of { (Const c, Const d) -> Const (binary b c d); (e', f') -> Bin b e' f' }
fold e = e

foldWrong :: Expr -> Expr
foldWrong (Un u e) = case foldWrong e of { Const c -> Const (unary u c); e' -> Un u e' }
foldWrong (Bin b e f) = case (foldWrong e, foldWrong f) of { (Const c, Const d) -> Const (binary b d c); (e', f') -> Bin b e' f' }
foldWrong e = e
