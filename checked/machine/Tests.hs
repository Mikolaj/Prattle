-- | The inputs of the comparison with @Machine.antt@: programs, and states that
-- the machine starts from, some of which no program reaches.
module Tests (programs, starts) where

import Core
import Machine
import Numeric.Natural (Natural)

-- | A program for each combination of an operation and two values, and for each
-- kind of value in the places where it is applied, used in a case and looked
-- up; then as many random programs as requested, which may call those before
-- them.
programs :: Int -> [(String, Expr String)]
programs count = fixed ++ random
 where
  fixed = zip [ 'f' : show i | i <- [0 :: Int ..] ] $
    [ Op o a b | o <- operations, kind <- numbers, a <- kind, b <- kind
               , feasible o b ]
    ++ [ Op o a b | o <- operations, (i, a) <- one, (j, b) <- one, i /= j ]
    ++ [ Op Add a b | [a0, b0] <- [ [x, y] | x <- numbers, y <- numbers ]
                    , a <- take 1 a0, b <- b0 ]
    ++ [ App a (Lit 3) | (_, a) <- one ]
    ++ [ Case a as | a <- Lit_int (-2) : map snd one, as <- choices ]
    ++ [ Case (App (App (Con 1) (Lit 7)) (Lit 8)) (Alt 1 (Var i) No_alt)
       | i <- [0 .. 3] ]
    ++ [ Letrec three (App (Lam (Var i)) (Lit 9)) | i <- [0 .. 4] ]
    ++ [ Raise, App (field 0) (App (Con 0) Raise) ]
  random = [ ('r' : show i, expression i) | i <- [1 .. count] ]
  expression i = fst (expr (names i) [] (kindOf i) 5 (seed i))
  names i = [ ('r' : show j, kindOf j) | j <- [max 1 (i - 9) .. i - 1] ]
  kindOf i = [Nat, Int, Whole, Truth, Data, Fun Nat Nat] !! (i `mod` 6)
  seed i = toInteger i * 7919 + 54

-- | A power with an exponent above 64 bits is a number too large to be written.
feasible :: Op -> Expr String -> Bool
feasible Power (Lit n) = n < 100
feasible _ _ = True

-- | The operations in the random start states, where any number may be combined
-- with any other.
others :: [Op]
others = [ o | o <- operations, feasible o (Lit 100) ]

operations :: [Op]
operations =
  [Add, Monus, Times, Quot, Rem, Fdiv, Fmod, Band, Bor, Bxor, Power, Eq, Lt]

numbers :: [[Expr String]]
numbers =
  [ map Lit [0, 1, 7, 2 ^ (64 :: Int) + 5]
  , map Lit_int [0, 3, -3, 2 ^ (63 :: Int) - 1, -(2 ^ (63 :: Int))]
  , map Lit_whole [0, 7, -7, -2, 2 ^ (64 :: Int) + 7, -(2 ^ (64 :: Int)) - 9] ]

-- | One of each kind of value.
one :: [(Int, Expr String)]
one = zip [0 ..] [Lit 2, Lit_int 2, Lit_whole 2, Con 2, Lam (Var 0)]

choices :: [Alts String]
choices =
  [ No_alt, Other (Var 0) No_alt, Alt 2 (Lit 1) No_alt, Alt_lit 2 (Lit 1) No_alt
  , Alt 1 (Lit 0) (Alt 2 (Lit 1) No_alt), Alt 1 (Lit 0) (Other (Lit 1) No_alt)
  , Alt_lit 1 (Lit 0) (Alt_lit 2 (Lit 1) No_alt), Alt_lit 1 (Lit 0) No_alt ]

three :: Defs String
three = Def (Lit 1) (Def (Var 0) (Def (Lam (Var 2)) No_def))

data Kind = Nat | Int | Whole | Truth | Data | Fun Kind Kind deriving Eq

-- | The state of the random choices, a linear congruential generator.
type Seed = Integer

draw :: Int -> Seed -> (Int, Seed)
draw n s = let s' = (s * 6364136223846793005 + 1442695040888963407)
                    `mod` 2 ^ (64 :: Int)
           in (fromInteger (s' `div` 2 ^ (33 :: Int)) `mod` n, s')

-- | An expression, usually of the given kind: one in twenty is of a random
-- kind.
expr :: [(String, Kind)] -> [Kind] -> Kind -> Int -> Seed -> (Expr String, Seed)
expr names env kind0 depth s0 =
  let (off, s1) = draw 20 s0
      (other, s2) = draw 6 s1
      kind = if off == 0
             then [Nat, Int, Whole, Truth, Data, Fun Int Nat] !! other
             else kind0
      variables = [ Var i | (i, k) <- zip [0 ..] env, k == kind ]
      tops = [ Top n | (n, k) <- names, k == kind ]
      (pick, s3) = draw 14 s2
      sub e k = expr names e k (depth - 1)
      from xs s = let (i, s') = draw (length xs) s in (xs !! i, s')
      anyKind = from [Nat, Int, Whole, Truth, Data, Fun Nat Nat, Fun Int Truth]
      two c (ea, ka) (eb, kb) s = let (a, s') = sub ea ka s
                                      (b, s'') = sub eb kb s'
                                  in (c a b, s'')
      binding c inner s = let (k, s') = anyKind s
                          in two c (inner k, k) (k : env, kind) s'
  in if depth == 0 then case pick of
       0 -> (Raise, s3)
       1 -> (Var (fromIntegral (length env)), s3)
       _ | pick < 8, not (null variables) -> from variables s3
       _ -> literal names env kind s3
     else case pick of
       0 | not (null variables) -> from variables s3
       1 | not (null tops) -> from tops s3
       2 | not (null variables) -> from variables s3
       3 -> binding Bind (const env) s3
       4 -> binding (flip (App . Lam)) (const env) s3
       5 -> let (k, s4) = anyKind s3
                inner = k : Fun Nat kind : env
                (a, s5) = sub inner k s4
                (b, s6) = sub (Nat : inner) kind s5
                (e, s7) = sub inner kind s6
            in (Letrec (Def a (Def (Lam b) No_def)) e, s7)
       6 -> let (a, s4) = sub env Truth s3
                (x, s5) = sub (Truth : env) kind s4
                (y, s6) = sub (Truth : env) kind s5
            in (Case a (Alt 0 x (Alt 1 y No_alt)), s6)
       7 -> let (a, s4) = sub env Data s3
                (x, s5) = sub (Data : env) kind s4
                (y, s6) = sub (Int : Nat : Data : env) kind s5
            in (Case a (Alt 0 x (Alt 1 y No_alt)), s6)
       8 -> let (k, s4) = from [Nat, Int] s3
                (a, s5) = sub env k s4
                (x, s6) = sub (k : env) kind s5
                (y, s7) = sub (k : env) kind s6
            in (Case a (Alt_lit 3 x (Other y No_alt)), s7)
       9 -> let (k, s4) = anyKind s3
            in two App (env, Fun k kind) (env, k) s4
       _ -> grown sub env kind s3

literal :: [(String, Kind)] -> [Kind] -> Kind -> Seed -> (Expr String, Seed)
literal names env kind s = case kind of
  Nat -> among [Lit 0, Lit 1, Lit 3, Lit (2 ^ (64 :: Int) - 1)]
  Int -> among [Lit_int 0, Lit_int 3, Lit_int (-4), Lit_int (2 ^ (63 :: Int) - 1)]
  Whole -> among [Lit_whole 0, Lit_whole 3, Lit_whole (-7)]
  Truth -> among [Con 0, Con 1]
  Data -> among [Con 0, App (App (Con 1) (Lit 3)) (Lit_int 3)]
  Fun k r -> let (e, s') = expr names (k : env) r 0 s in (Lam e, s')
 where
  among xs = let (i, s') = draw (length xs) s in (xs !! i, s')

grown :: ([Kind] -> Kind -> Seed -> (Expr String, Seed)) -> [Kind] -> Kind
      -> Seed -> (Expr String, Seed)
grown sub env kind s0 = case kind of
  Nat | how < 2 -> let (a, s2) = sub env (if how == 0 then Int else Whole) s1
                   in (Op Add (Lit 0) a, s2)
  Nat -> op [Add, Monus, Times, Quot, Rem, Band, Bor, Bxor] Nat
  Int | how < 2 -> let (a, s2) = sub env (if how == 0 then Nat else Whole) s1
                   in (Op Add (Lit_int 0) a, s2)
  Int -> op [Add, Monus, Times] Int
  Whole | how < 2 -> let (a, s2) = sub env (if how == 0 then Nat else Int) s1
                     in (Op Add (Lit_whole 0) a, s2)
  Whole -> op [Add, Monus, Times, Quot, Rem, Fdiv, Fmod] Whole
  Truth -> let (k, s2) = draw 3 s1 in opFrom s2 [Eq, Lt] ([Nat, Int, Whole] !! k)
  Data -> let (a, s2) = sub env Nat s1
              (b, s3) = sub env Int s2
          in (App (App (Con 1) a) b, s3)
  Fun k r -> let (e, s2) = sub (k : env) r s1 in (Lam e, s2)
 where
  (how, s1) = draw 6 s0
  op = opFrom s1
  opFrom s os k = let (i, s2) = draw (length os) s
                      (a, s3) = sub env k s2
                      (b, s4) = sub env k s3
                  in (Op (os !! i) a b, s4)

-- | The states to start from, with a number of steps for each: every program,
-- a constructor with a @letrec@ among its fields, which no program produces,
-- and four times as many random states.
starts :: Int -> Natural -> [(State String, Natural)]
starts count long =
  [ (Delayed Empty (Top n) `At` Halt, if take 1 n == "r" then long else 9)
  | (n, _) <- programs count ]
  ++ [ (Ready (Built 1 (Knot (Empty :> Broken) three)) `At`
          Select (Empty :> Ready (Number 5)) (Alt 1 (Var i) No_alt) Halt, 3)
     | i <- [0 .. 3] ]
  ++ [ (fst (state (toInteger i * 104729)), 12) | i <- [1 .. 4 * count] ]

state :: Seed -> (State String, Seed)
state s = let (t, s1) = thunk 3 s
              (k, s2) = stack 3 s1
          in (t `At` k, s2)

anyExpr :: Int -> Seed -> (Expr String, Seed)
anyExpr depth s =
  let (k, s1) = draw 6 s
  in expr [("f1", Nat)] [Nat, Int, Data, Fun Nat Nat, Whole]
          ([Nat, Int, Whole, Truth, Data, Fun Nat Nat] !! k) depth s1

thunk :: Int -> Seed -> (Thunk String, Seed)
thunk depth s = case draw 7 s of
  (0, s1) -> (Broken, s1)
  (i, s1) | i < 4 -> let (v, s2) = value depth s1 in (Ready v, s2)
  (_, s1) -> let (env, s2) = environment depth s1
                 (e, s3) = anyExpr 2 s2
             in (Delayed env e, s3)

value :: Int -> Seed -> (Value String, Seed)
value depth s =
  let (k, s1) = draw 5 s
      (n, s2) = draw 4 s1
      (env, s3) = environment (depth - 1) s2
      (e, s4) = anyExpr 1 s3
      small = toInteger n - 1
  in case k of
       0 -> (Closure env e, s4)
       1 -> (Built (fromIntegral (n `div` 2)) env, s3)
       2 -> (Number (fromIntegral n), s2)
       3 -> (Integer small, s2)
       _ -> (Exact small, s2)

environment :: Int -> Seed -> (Env String, Seed)
environment depth s = case draw 5 s of
  (0, s1) -> (Empty, s1)
  (_, s1) | depth <= 0 -> (Empty, s1)
  (1, s1) -> let (env, s2) = environment (depth - 1) s1
                 (a, s3) = anyExpr 1 s2
                 (b, s4) = anyExpr 1 s3
             in (Knot env (Def a (Def b No_def)), s4)
  (_, s1) -> let (env, s2) = environment (depth - 1) s1
                 (t, s3) = thunk (depth - 1) s2
             in (env :> t, s3)

stack :: Int -> Seed -> (Stack String, Seed)
stack depth s
  | depth == 0 = (Halt, s)
  | otherwise =
      let (k, s1) = draw 9 s
          (rest, s2) = stack (depth - 1) s1
          (env, s3) = environment (depth - 1) s2
          (e, s4) = anyExpr 1 s3
          (e2, s5) = anyExpr 1 s4
          (t, s6) = thunk (depth - 1) s5
          (o, s7) = draw (length others) s6
          (v, s8) = value (depth - 1) s7
      in case k of
           0 -> (Halt, s1)
           1 -> (Argument t rest, s6)
           2 -> (Argument t rest, s6)
           3 -> (Select env (Alt_lit 1 e (Alt_lit 2 e2 No_alt)) rest, s5)
           4 -> (Select env (Alt 1 e (Other e2 No_alt)) rest, s5)
           5 -> (Select env (Alt 0 e (Alt 1 e2 No_alt)) rest, s5)
           6 -> (Operand (others !! o) env e rest, s7)
           _ -> (Operate (others !! o) v rest, s8)
