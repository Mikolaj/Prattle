-- | The machine with sharing. It is like 'Machine', but each thunk is a
-- cell that is evaluated once and then has its value. The update of a
-- cell is a step, even if nothing refers to the cell. This machine is not
-- trusted: 'Machine' defines what is right. Unlike 'Machine' it distinguishes
-- an exception from a run that has no meaning.
module Shared (Top, share, sharedWhole) where

import Core
import Data.IORef
import Data.Map.Strict qualified as Map
import Machine qualified as M
import Names (Named (..), Program)
import Numeric.Natural (Natural)
import Whole (Outcome (..), Token (..))

-- | A name of the program is the cell of its definition.
newtype Top = Cell (IORef Thunk)

type Code = Expr Top

data Thunk = Delayed !Env !Code | Ready !Value

data Env = Empty | !Env :> !(IORef Thunk)

data Value
  = Closure !Env !Code
  | Built !Natural !Env
  | Number !Natural
  | Integer !Integer
  | Exact !Integer

data Stack
  = Halt
  | Argument !(IORef Thunk) !Stack
  | Select !Env !(Alts Top) !Stack
  | Operand !Op !Env !Code !Stack
  | Operate !Op !Value !Stack
  | Update !(IORef Thunk) !Stack
  | Idle !Int !Stack
    -- ^ the number of updates of cells that nothing refers to

data Result = Done !Int !Value | Failed !Int | Stuck !Int | Unfinished

-- | Makes the cells of a program, once, and turns expressions into expressions
-- over these cells.
share :: Program -> IO (Expr Named -> Expr Top)
share program = do
  cells <- traverse (const (newIORef (Ready (Number 0)))) program
  let code = fmap (\name -> Cell (cells Map.! spelled name))
  mapM_ (\(name, c) ->
           writeIORef c $! Delayed Empty $! code (meaning (program Map.! name)))
        (Map.toList cells)
  pure code

look :: Env -> Natural -> Maybe (IORef Thunk)
look Empty _ = Nothing
look (_ :> t) 0 = Just t
look (env :> _) i = look env (i - 1)

append :: Env -> Env -> Env
append env Empty = env
append env (fields :> t) = append env fields :> t

idle :: Stack -> Stack
idle (Idle n rest) = Idle (n + 1) rest
idle rest = Idle 1 rest

-- | The step of an expression whose cell, if it has one, is already on the
-- stack.
enter :: Int -> Env -> Code -> Stack -> IO Result
enter !n !env e rest = case e of
  Var i -> maybe (pure (Stuck n)) (cell n (idle rest)) (look env i)
  Top (Cell c) -> cell n (idle rest) c
  App f a -> do
    t <- newIORef (Delayed env a)
    eval n env f (Argument t (idle rest))
  Bind a b -> do
    t <- newIORef (Delayed env a)
    eval n (env :> t) b (idle rest)
  Letrec defs b -> do
    env' <- knot env defs
    eval n env' b (idle rest)
  Case a alts -> eval n env a (Select env alts (idle rest))
  Op o a b -> eval n env a (Operand o env b (idle rest))
  Raise -> pure (Failed n)
  _ -> give n (literal env e) rest

-- | The same, with the cell that has to be updated.
enterCell :: Int -> IORef Thunk -> Env -> Code -> Stack -> IO Result
enterCell !n c env e rest = case e of
  Var i -> maybe (pure (Stuck n)) (cell n update) (look env i)
  Top (Cell d) -> cell n update d
  App f a -> do
    t <- newIORef (Delayed env a)
    eval n env f (Argument t update)
  Bind a b -> do
    t <- newIORef (Delayed env a)
    eval n (env :> t) b update
  Letrec defs b -> do
    env' <- knot env defs
    eval n env' b update
  Case a alts -> eval n env a (Select env alts update)
  Op o a b -> eval n env a (Operand o env b update)
  Raise -> pure (Failed n)
  _ -> give n (literal env e) rest
 where
  update = Update c rest

-- | The value of an expression that is already a value.
literal :: Env -> Code -> Value
literal env e = case e of
  Lit m -> Number m
  Lit_int z -> Integer z
  Lit_whole z -> Exact z
  Con k -> Built k Empty
  Lam b -> Closure env b
  _ -> error "literal: no value"

-- | The cells of a @letrec@, the first one innermost.
knot :: Env -> Defs Top -> IO Env
knot env defs = do
  cells <- places defs
  let env' = foldr (flip (:>)) env (map fst cells)
  mapM_ (\(c, e) -> writeIORef c (Delayed env' e)) cells
  pure env'
 where
  places No_def = pure []
  places (Def e more) = do
    c <- newIORef (Ready (Number 0))
    ((c, e) :) <$> places more

-- | One step, if any are left.
eval :: Int -> Env -> Code -> Stack -> IO Result
eval 0 _ _ _ = pure Unfinished
eval n env e rest = enter (n - 1) env e rest

cell :: Int -> Stack -> IORef Thunk -> IO Result
cell 0 _ _ = pure Unfinished
cell n rest c = do
  t <- readIORef c
  case t of
    Delayed env e -> enterCell (n - 1) c env e rest
    Ready v -> back (n - 1) v rest

give :: Int -> Value -> Stack -> IO Result
give 0 _ _ = pure Unfinished
give n v rest = back (n - 1) v rest

-- | Returns a value to the stack; its step is already counted.
back :: Int -> Value -> Stack -> IO Result
back !n v s = case s of
  Halt -> pure (Done n v)
  Update c rest -> writeIORef c (Ready v) >> give n v rest
  Idle k rest | k <= n -> back (n - k) v rest
              | otherwise -> pure Unfinished
  Argument t rest -> case v of
    Closure env body -> eval n (env :> t) body rest
    Built k fields -> give n (Built k (fields :> t)) rest
    _ -> pure (Stuck n)
  Select env alts rest -> do
    c <- newIORef (Ready v)
    choose n (env :> c) v alts rest
  Operand o env e rest -> eval n env e (Operate o v rest)
  Operate o u rest -> case M.compute o (plain u) (plain v) of
    M.Ready (M.Number m) -> give n (Number m) rest
    M.Ready (M.Integer z) -> give n (Integer z) rest
    M.Ready (M.Exact z) -> give n (Exact z) rest
    M.Ready (M.Built k _) -> give n (Built k Empty) rest
    _ -> pure (if fits o u v then Failed n else Stuck n)

-- | A number for 'M.compute'. For any other value the result is no number.
plain :: Value -> M.Value Top
plain (Number m) = M.Number m
plain (Integer z) = M.Integer z
plain (Exact z) = M.Exact z
plain _ = M.Built 0 M.Empty

-- | Whether the operation has a meaning on values of these types. If so, a
-- failure is an exception, such as a division by 0.
fits :: Op -> Value -> Value -> Bool
fits o u v = case (o, u, v) of
  (Add, _, _) -> number u && number v
  (_, Integer _, Integer _) -> case o of
    Monus -> True
    Times -> True
    Eq -> True
    Lt -> True
    _ -> False
  (_, Number _, Number _) -> True
  (_, Exact _, Exact _) -> True
  _ -> False
 where
  number (Built _ _) = False
  number (Closure _ _) = False
  number _ = True

choose :: Int -> Env -> Value -> Alts Top -> Stack -> IO Result
choose n env v alts rest = case alts of
  No_alt -> pure (Failed n)
  Other e _ -> eval n env e rest
  Alt j e more -> case v of
    Built k fields | k == j -> eval n (append env fields) e rest
                   | otherwise -> choose n env v more rest
    _ -> pure (Stuck n)
  Alt_lit m e more -> case v of
    Number k | k == m -> eval n env e rest
             | otherwise -> choose n env v more rest
    Integer z | z == toInteger m -> eval n env e rest
              | otherwise -> choose n env v more rest
    _ -> pure (Stuck n)

-- | 'Whole.whole' for this machine.
sharedWhole :: Int -> Expr Top -> IO (Outcome, Int)
sharedWhole limit e0 = do
  c0 <- newIORef (Delayed Empty e0)
  go limit [] [c0]
 where
  go n done [] = pure (Value (reverse done), n)
  go n done (c : more) = do
    r <- cell n Halt c
    case r of
      Unfinished -> pure (Beyond, 0)
      Failed left -> pure (Exception, left)
      Stuck left -> pure (NoMeaning, left)
      Done left v -> case v of
        Closure _ _ -> go left (Function : done) more
        Number m -> go left (Plain (toInteger m) : done) more
        Integer z -> go left (Plain z : done) more
        Exact z -> go left (Plain z : done) more
        Built k env -> let parts = fields env []
                       in go left (Constructor k (length parts) : done)
                             (parts ++ more)
  fields Empty rest = rest
  fields (env :> t) rest = fields env (t : rest)
