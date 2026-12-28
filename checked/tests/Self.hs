-- | The machine on itself: GHC compiles the machine, which runs the Core of the
-- machine, which runs these small programs. Each @t_@ except `t_all` is the
-- number of steps that the inner run took and the number that it returned, or
-- for an `Integer` of the machine 1 if it is negative and 0 otherwise; a run
-- that ends without a number gives a list of one element or none.
module Self where

import Core
import Machine
import Numeric.Natural (Natural)
import Tests (programs)

-- | The names in the program that is run.
data Name = Twice | Length | Three

program :: Name -> Expr Name
program Twice = Lam (Op Add (Var 0) (Var 0))
program Length =
  Lam (Case (Var 0)
    (Alt 0 (Lit 0)
    (Alt 1 (Op Add (Lit 1) (App (Top Length) (Var 0))) No_alt)))
program Three = cons (cons (cons (Con 0)))
 where cons = App (App (Con 1) Raise)

taken :: Natural -> Expr Name -> [Int]
taken limit e = map fromIntegral $ case run program limit (start e) of
  Done left (Number n) -> [limit - left, n]
  Done left (Integer z) -> [limit - left, if z < 0 then 1 else 0]
  Done left (Exact _) -> [limit - left, 2]
  Done left _ -> [limit - left]
  Failed left -> [limit - left]
  Unfinished _ -> []

-- | The fixed programs of @Tests@, each run for 9 steps: how each ends, which
-- kind of value it has, and its number.
t_all :: [Int]
t_all = map fromIntegral $ concat [ ended (run (const Raise) 9 (start e)) | (_, e) <- programs 0 ]
 where
  ended (Unfinished _) = [0]
  ended (Failed left) = [1, left]
  ended (Done left v) = left : case v of
    Closure _ _ -> [2]
    Built k _ -> [3, k]
    Number n -> [4, n]
    Integer z -> [5, if z < 0 then 0 else 1, fromInteger (abs z)]
    Exact z -> [6, if z < 0 then 0 else 1, fromInteger (abs z)]

t_none, t_one, t_twice, t_length, t_wrap, t_floor, t_letrec, t_raise, t_stuck, t_limit, t_bind, t_outer :: [Int]
t_none = taken 100 (Lit 7)
t_one = taken 100 (Op Add (Lit 1) (Lit 1))
t_twice = taken 100 (App (Top Twice) (App (Top Twice) (Lit 5)))
t_length = taken 200 (App (Top Length) (Top Three))
t_wrap = taken 100 (Op Add (Lit_int 9223372036854775807) (Lit_int 1))
t_floor = taken 100 (Op Add (Lit 0) (Op Fmod (Lit_whole (-7)) (Lit_whole 3)))
t_letrec = taken 100 (Letrec (Def (Var 1) (Def (Lit 4) No_def)) (Var 0))
t_raise = taken 100 (Op Add (Lit 1) Raise)
t_stuck = taken 100 (App (Lit 1) (Lit 2))
t_limit = taken 3 (Op Add (Lit 1) (Lit 1))
t_bind = taken 100 (Bind (Lit 3) (Op Add (Var 0) (Var 0)))
t_outer = taken 100 (App (Lam (Letrec (Def Raise No_def) (Var 1))) (Lit 4))
