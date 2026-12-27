-- | What `eval` is for. A literal is its number, a variable has the value
-- that it is given, and `Add` adds. A variable stands for a value, so an
-- expression put in its place has the same effect as the value of the
-- expression. The calls 0 and 1 are subtraction and multiplication, and any
-- other call is 0.
-- no answer: eval: no small input gives a short value within the time limit, since one of its arguments is a function
module EvalProps where

import Eval
import Numeric.Natural (Natural)
import Say

-- | This expression with other expressions in place of its variables.
replaced :: (Natural -> Expr) -> Expr -> Expr
replaced _ (Lit n) = Lit n
replaced new (Var x) = new x
replaced new (Add a b) = Add (replaced new a) (replaced new b)
replaced new (Call f ts) = Call f (allReplaced new ts)

allReplaced :: (Natural -> Expr) -> [Expr] -> [Expr]
allReplaced _ [] = []
allReplaced new (t : ts) = replaced new t : allReplaced new ts

-- not proved: the kit has no plain function for two mutually recursive functions, such as `replaced` and `allReplaced`
p_replaced :: (Natural -> Integer) -> (Natural -> Expr) -> Expr -> Say
p_replaced env new e = is (eval env (replaced new e) == eval (\x -> eval env (new x)) e)

-- not proved: it needs a handwritten plain function, since AnTT rejects the one that the tool makes from its clause, and none has been written
p_minus :: (Natural -> Integer) -> Expr -> Expr -> Say
p_minus env a b = is (eval env (Add (Call 0 [a, b]) b) == eval env a)

-- not proved: it needs a handwritten plain function, since AnTT rejects the one that the tool makes from its clause, and none has been written
p_times :: (Natural -> Integer) -> Expr -> Expr -> Expr -> Say
p_times env a b c =
  is (eval env (Call 1 [Add a b, c]) == eval env (Add (Call 1 [a, c]) (Call 1 [b, c]))) /\ is (eval env (Call 1 [Lit 1, a]) == eval env a)

two :: [Expr] -> Bool
two [_, _] = True
two _ = False

-- not proved: the kit imports a function `call` where it prints `==>`, and in AnTT the constructor `Call` has the same name
p_otherCalls :: (Natural -> Integer) -> Natural -> [Expr] -> Say
p_otherCalls env f ts = is (f > 1 || not (two ts)) ==> is (eval env (Call f ts) == 0)

-- | Without these two, an `eval` that is always 0 would have all the properties
-- above.
-- not proved: not attempted yet
p_leaves :: (Natural -> Integer) -> Integer -> Natural -> Say
p_leaves env n x = is (eval env (Lit n) == n) /\ is (eval env (Var x) == env x)

-- not proved: not attempted yet
p_adds :: (Natural -> Integer) -> Expr -> Expr -> Say
p_adds env a b = is (eval env (Add a b) == eval env a + eval env b)
