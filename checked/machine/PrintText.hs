-- | Core and states of the machine as AnTT prints them, on one line, with
-- the names of @Core.antt@ and @Machine.antt@.
module PrintText (showExpr, showThunk, showEnv, showState) where

import Core
import Machine
import Numeric.Natural (Natural)

-- | The flag says whether the printed term is an argument, and so needs
-- parentheses.
type Print a = a -> Bool -> ShowS

form :: String -> [Bool -> ShowS] -> Bool -> ShowS
form word [] _ = showString word
form word parts inner =
  showParen inner $ showString word . foldr after id parts
 where after part rest = showChar ' ' . part True . rest

text :: String -> Bool -> ShowS
text word = form word []

number :: Print Natural
number n = text (show n)

integer :: Print Integer
integer z = if z >= 0
            then form "pos" [number (fromInteger z)]
            else form "negsuc" [number (fromInteger (-1 - z))]

operation :: Print Op
operation o = text $ case o of
  Add -> "add"
  Monus -> "monus"
  Times -> "times"
  Quot -> "quot"
  Rem -> "rem"
  Fdiv -> "fdiv"
  Fmod -> "fmod"
  Band -> "band"
  Bor -> "bor"
  Bxor -> "bxor"
  Power -> "power"
  Eq -> "eq"
  Lt -> "lt"

expr :: Print (Expr String)
expr e = case e of
  Var i -> form "var" [number i]
  Top name -> form "top" [text name]
  Lit n -> form "lit" [number n]
  Lit_int z -> form "lit_int" [integer z]
  Lit_whole z -> form "lit_whole" [integer z]
  Con k -> form "con" [number k]
  Lam a -> form "lam" [expr a]
  App f a -> form "app" [expr f, expr a]
  Bind a b -> form "bind" [expr a, expr b]
  Letrec ds a -> form "letrec" [defs ds, expr a]
  Case a as -> form "case" [expr a, alts as]
  Op o a b -> form "op" [operation o, expr a, expr b]
  Raise -> text "raise"

defs :: Print (Defs String)
defs No_def = text "no_def"
defs (Def e ds) = form "def" [expr e, defs ds]

alts :: Print (Alts String)
alts No_alt = text "no_alt"
alts (Alt k e as) = form "alt" [number k, expr e, alts as]
alts (Alt_lit n e as) = form "alt_lit" [number n, expr e, alts as]
alts (Other e as) = form "other" [expr e, alts as]

value :: Print (Value String)
value v = case v of
  Closure env e -> form "closure" [environment env, expr e]
  Built k env -> form "built" [number k, environment env]
  Number n -> form "number" [number n]
  Integer z -> form "integer" [integer z]
  Exact z -> form "exact" [integer z]

thunk :: Print (Thunk String)
thunk (Delayed env e) = form "delayed" [environment env, expr e]
thunk (Ready v) = form "ready" [value v]
thunk Broken = text "broken"

environment :: Print (Env String)
environment Empty = text "∅"
environment (env :> t) = \inner -> showParen inner $
  environment env False . showString " ▹ " . thunk t False
environment (Knot env ds) = form "knot" [environment env, defs ds]

stack :: Print (Stack String)
stack s = case s of
  Halt -> text "halt"
  Argument t rest -> form "argument" [thunk t, stack rest]
  Select env as rest -> form "select" [environment env, alts as, stack rest]
  Operand o env e rest ->
    form "operand" [operation o, environment env, expr e, stack rest]
  Operate o v rest -> form "operate" [operation o, value v, stack rest]

showExpr :: Expr String -> String
showExpr e = expr e True ""

showThunk :: Thunk String -> String
showThunk t = thunk t True ""

showEnv :: Env String -> String
showEnv env = environment env True ""

showState :: State String -> String
showState (t `At` s) =
  (showChar '(' . thunk t False . showString " at " . stack s False) ")"
