-- | An evaluator of a small functional language. Environments, closures and
-- lists share their values, and a value that is not used is not computed.
module GrownLam where

import Numeric.Natural (Natural)

-- | A variable is the number of binders between its use and its binder. `Fix`
-- binds two variables: 0 is the argument, 1 the function. So does the last
-- part of `Match`: 0 is the rest of the list, 1 its head.
data Term
  = Var Int | Num Int | Lam Term | Fix Term | App Term Term
  | Add Term Term | Sub Term Term | Less Term Term | Equal Term Term
  | If Term Term Term | Nil | Cons Term Term | Match Term Term Term

data Value = N Int | Closure [Value] Term | Rec [Value] Term | Empty | Pair Value Value

-- | The first number limits the depth of nested calls, since some terms do not
-- terminate.
eval :: Natural -> [Value] -> Term -> Value
eval deep env t = case t of
  Var i -> env !! i
  Num n -> N n
  Lam b -> Closure env b
  Fix b -> Rec env b
  App f a -> apply deep (eval deep env f) (eval deep env a)
  Add a b -> arith (+) (eval deep env a) (eval deep env b)
  Sub a b -> arith (-) (eval deep env a) (eval deep env b)
  Less a b -> arith (\x y -> fromEnum (x < y)) (eval deep env a) (eval deep env b)
  Equal a b -> arith (\x y -> fromEnum (x == y)) (eval deep env a) (eval deep env b)
  If c a b -> case eval deep env c of { N 0 -> eval deep env b; _ -> eval deep env a }
  Nil -> Empty
  Cons a b -> Pair (eval deep env a) (eval deep env b)
  Match s e c -> case eval deep env s of
    Pair h r -> eval deep (r : h : env) c
    _ -> eval deep env e

apply :: Natural -> Value -> Value -> Value
apply 0 _ _ = error "too deep"
apply deep (Closure env b) x = eval (deep - 1) (x : env) b
apply deep f@(Rec env b) x = eval (deep - 1) (x : f : env) b
apply _ _ _ = error "apply"

arith :: (Int -> Int -> Int) -> Value -> Value -> Value
arith f (N a) (N b) = N (f a b)
arith _ _ _ = error "arith"

-- | The number that a closed term evaluates to, and -1 for a function or a
-- list.
answer :: Term -> Int
answer t = case eval 10 [] t of { N n -> n; _ -> -1 }

-- | 0 + 1 + .. + n, with n modulo 10, computed by a recursive term.
summed :: Int -> Int
summed n = answer (App (Fix (If (Var 0) (Add (Var 0) (App (Var 1) (Sub (Var 0) (Num 1)))) (Num 0))) (Num (n `mod` 10)))

-- | The sum of the first eight numbers, each with n added: a term with a loop
-- over a list and a function that is passed to the loop.
total :: Int -> [Int] -> Int
total n xs = answer (App (App (Lam (Fix body)) (Lam (Add (Var 0) (Num n)))) (foldr (Cons . Num) Nil (take 8 xs)))
  where
    body = Match (Var 0) (Num 0) (Add (App (Var 4) (Var 1)) (App (Var 3) (Var 0)))
