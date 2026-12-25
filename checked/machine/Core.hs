{-# LANGUAGE StrictData #-}
-- | GHC's Core with types and coercions erased, as data, like @Core.antt@. The
-- names are those of the AnTT file, the constructors with a capital. The
-- strict fields change no value, since what is in them is finite and
-- total. They make GHC's code a third faster, and make the machine take more
-- steps for this program.
module Core
  ( Op (..), Expr (..), Defs (..), Alts (..), field
  ) where

import Numeric.Natural (Natural)

data Op
  = Add | Monus | Times | Quot | Rem | Fdiv | Fmod | Band | Bor | Bxor | Power
  | Eq | Lt

-- | @name@ has the names of the program's top-level bindings.
data Expr name
  = Var Natural
  | Top name
  | Lit Natural
  | Lit_int Integer
  | Lit_whole Integer
  | Con Natural
  | Lam (Expr name)
  | App (Expr name) (Expr name)
  | Bind (Expr name) (Expr name)
  | Letrec (Defs name) (Expr name)
  | Case (Expr name) (Alts name)
  | Op Op (Expr name) (Expr name)
  | Raise

data Defs name = No_def | Def (Expr name) (Defs name)

data Alts name
  = No_alt
  | Alt Natural (Expr name) (Alts name)
  | Alt_lit Natural (Expr name) (Alts name)
  | Other (Expr name) (Alts name)

field :: Natural -> Expr name
field i = Lam (Case (Var 0) (Alt 0 (Var i) No_alt))
