{-# LANGUAGE StrictData #-}
-- | The machine that gives Core its meaning, one step at a time, call by
-- name. It follows @Machine.antt@ clause by clause and in the same order.
--
-- A name here is the same as in the AnTT file, a constructor with a capital,
-- with three exceptions: the empty environment is 'Empty', an environment with
-- one more thunk uses ':>', and a state is @thunk `At` stack@. 'start' and
-- 'run', after 'steps', are not in the AnTT file.
module Machine
  ( Value (..), Thunk (..), Env (..), Stack (..), State (..), Found (..)
  , find, look, append, apply, choose, truth
  , calculate, calculate_int, calculate_whole, compute
  , give, enter, step, steps
  , Result (..), start, run
  ) where

import Core
import Int64
import Numeric.Natural (Natural)

data Value name
  = Closure (Env name) (Expr name)
  | Built Natural (Env name)
  | Number Natural
  | Integer Integer
  | Exact Integer

data Thunk name = Delayed (Env name) (Expr name) | Ready (Value name) | Broken

infixl 5 :>
data Env name
  = Empty
  | Env name :> Thunk name
  | Knot (Env name) (Defs name)

data Stack name
  = Halt
  | Argument (Thunk name) (Stack name)
  | Select (Env name) (Alts name) (Stack name)
  | Operand Op (Env name) (Expr name) (Stack name)
  | Operate Op (Value name) (Stack name)

infix 1 `At`
data State name = At (Thunk name) (Stack name)

data Found name = Here (Expr name) | Beyond Natural

find :: Defs name -> Natural -> Found name
find No_def i = Beyond i
find (Def e _) 0 = Here e
find (Def _ defs) i = find defs (i - 1)

look :: Env name -> Natural -> Thunk name
look Empty _ = Broken
look (_ :> t) 0 = t
look (env :> _) i = look env (i - 1)
look (Knot env defs) i = case find defs i of
  Here e -> Delayed (Knot env defs) e
  Beyond j -> look env j

append :: Env name -> Env name -> Env name
append env Empty = env
append env (fields :> t) = append env fields :> t
append env (Knot fields _) = append env fields

apply :: Value name -> Thunk name -> Thunk name
apply (Closure env body) t = Delayed (env :> t) body
apply (Built k fields) t = Ready (Built k (fields :> t))
apply (Number _) _ = Broken
apply (Integer _) _ = Broken
apply (Exact _) _ = Broken

choose :: Env name -> Value name -> Alts name -> Thunk name
choose _ _ No_alt = Broken
choose env _ (Other e _) = Delayed env e
choose env (Built k fields) (Alt j e alts) =
  if k == j
  then Delayed (append env fields) e
  else choose env (Built k fields) alts
choose _ (Closure _ _) (Alt _ _ _) = Broken
choose _ (Number _) (Alt _ _ _) = Broken
choose _ (Integer _) (Alt _ _ _) = Broken
choose _ (Exact _) (Alt _ _ _) = Broken
choose env (Number n) (Alt_lit m e alts) =
  if n == m then Delayed env e else choose env (Number n) alts
choose env (Integer z) (Alt_lit m e alts) =
  if z == toInteger m then Delayed env e else choose env (Integer z) alts
choose _ (Closure _ _) (Alt_lit _ _ _) = Broken
choose _ (Built _ _) (Alt_lit _ _ _) = Broken
choose _ (Exact _) (Alt_lit _ _ _) = Broken

truth :: Bool -> Value name
truth False = Built 0 Empty
truth True = Built 1 Empty

calculate :: Op -> Natural -> Natural -> Thunk name
calculate Add m n = Ready (Number (m + n))
calculate Monus m n = if m < n then Broken else Ready (Number (m - n))
calculate Times m n = Ready (Number (m * n))
calculate Quot m n = if n == 0 then Broken else Ready (Number (m `quot` n))
calculate Rem m n = if n == 0 then Broken else Ready (Number (m `rem` n))
calculate Fdiv _ _ = Broken
calculate Fmod _ _ = Broken
calculate Band m n = Ready (Number (bit_and m n))
calculate Bor m n = Ready (Number (bit_or m n))
calculate Bxor m n = Ready (Number (bit_xor m n))
calculate Power m n = Ready (Number (to_the m n))
calculate Eq m n = Ready (truth (m == n))
calculate Lt m n = Ready (truth (m < n))

calculate_int :: Op -> Integer -> Integer -> Thunk name
calculate_int Add x y = Ready (Integer (wrap_int (x + y)))
calculate_int Monus x y = Ready (Integer (wrap_int (x - y)))
calculate_int Times x y = Ready (Integer (wrap_int (x * y)))
calculate_int Quot _ _ = Broken
calculate_int Rem _ _ = Broken
calculate_int Fdiv _ _ = Broken
calculate_int Fmod _ _ = Broken
calculate_int Eq x y = Ready (truth (x == y))
calculate_int Lt x y = Ready (truth (x < y))
calculate_int _ _ _ = Broken

calculate_whole :: Op -> Integer -> Integer -> Thunk name
calculate_whole Add x y = Ready (Exact (x + y))
calculate_whole Monus x y = Ready (Exact (x - y))
calculate_whole Times x y = Ready (Exact (x * y))
calculate_whole Quot x y = if y == 0 then Broken else Ready (Exact (x `quot` y))
calculate_whole Rem x y = if y == 0 then Broken else Ready (Exact (x `rem` y))
calculate_whole Fdiv x y =
  if y == 0 then Broken else Ready (Exact (floor_quot x y))
calculate_whole Fmod x y =
  if y == 0 then Broken else Ready (Exact (floor_rem x y))
calculate_whole Eq x y = Ready (truth (x == y))
calculate_whole Lt x y = Ready (truth (x < y))
calculate_whole _ _ _ = Broken

compute :: Op -> Value name -> Value name -> Thunk name
compute o (Number m) (Number n) = calculate o m n
compute _ (Number _) (Built _ _) = Broken
compute _ (Number _) (Closure _ _) = Broken
compute Add (Number _) (Integer z) = Ready (Number (word_of z))
compute _ (Number _) (Integer _) = Broken
compute o (Integer x) (Integer y) = calculate_int o x y
compute Add (Integer _) (Number n) = Ready (Integer (wrap_int (toInteger n)))
compute _ (Integer _) (Number _) = Broken
compute _ (Integer _) (Built _ _) = Broken
compute _ (Integer _) (Closure _ _) = Broken
compute Add (Number _) (Exact z) =
  if z < 0 then Broken else Ready (Number (magnitude z))
compute Add (Integer _) (Exact z) = Ready (Integer (wrap_int z))
compute Add (Exact _) (Number n) = Ready (Exact (toInteger n))
compute Add (Exact _) (Integer z) = Ready (Exact z)
compute o (Exact x) (Exact y) = calculate_whole o x y
compute _ (Number _) (Exact _) = Broken
compute _ (Integer _) (Exact _) = Broken
compute _ (Exact _) (Number _) = Broken
compute _ (Exact _) (Integer _) = Broken
compute _ (Exact _) (Built _ _) = Broken
compute _ (Exact _) (Closure _ _) = Broken
compute _ (Built _ _) _ = Broken
compute _ (Closure _ _) _ = Broken

give :: Value name -> Stack name -> State name
give v Halt = Ready v `At` Halt
give v (Argument t rest) = apply v t `At` rest
give v (Select env alts rest) = choose (env :> Ready v) v alts `At` rest
give v (Operand o env e rest) = Delayed env e `At` Operate o v rest
give v (Operate o u rest) = compute o u v `At` rest

enter :: (name -> Expr name) -> Env name -> Expr name -> Stack name
      -> State name
enter _ env (Var i) rest = look env i `At` rest
enter program _ (Top name) rest = Delayed Empty (program name) `At` rest
enter _ _ (Lit n) rest = Ready (Number n) `At` rest
enter _ _ (Lit_int z) rest = Ready (Integer z) `At` rest
enter _ _ (Lit_whole z) rest = Ready (Exact z) `At` rest
enter _ _ (Con k) rest = Ready (Built k Empty) `At` rest
enter _ env (Lam e) rest = Ready (Closure env e) `At` rest
enter _ env (App f a) rest = Delayed env f `At` Argument (Delayed env a) rest
enter _ env (Bind a e) rest = Delayed (env :> Delayed env a) e `At` rest
enter _ env (Letrec defs e) rest = Delayed (Knot env defs) e `At` rest
enter _ env (Case e alts) rest = Delayed env e `At` Select env alts rest
enter _ env (Op o a b) rest = Delayed env a `At` Operand o env b rest
enter _ _ Raise rest = Broken `At` rest

step :: (name -> Expr name) -> State name -> State name
step program (Delayed env e `At` rest) = enter program env e rest
step _ (Ready v `At` rest) = give v rest
step _ (Broken `At` rest) = Broken `At` rest

steps :: (name -> Expr name) -> Natural -> State name -> State name
steps _ 0 s = s
steps program n s = steps program (n - 1) (step program s)

-- | How a run ends, with the number of steps left within its limit.
data Result name
  = Done Natural (Value name)
  | Failed Natural
  | Unfinished (State name)

start :: Expr name -> State name
start e = Delayed Empty e `At` Halt

-- | Like 'steps', but stops early at a state that would no longer change.
run :: (name -> Expr name) -> Natural -> State name -> Result name
run _ n (Ready v `At` Halt) = Done n v
run _ n (Broken `At` _) = Failed n
run _ 0 s = Unfinished s
run program n s = run program (n - 1) (step program s)
