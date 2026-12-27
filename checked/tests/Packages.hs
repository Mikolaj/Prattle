-- | Two modules of this program have the names of modules of packages: `base`,
-- which is not printed, and `containers`, which is. If a package uses such a
-- name, this is refused, since otherwise the definition would be taken from
-- the program. If the package is not printed, the name means the module of
-- the program; if it is, the name is ambiguous. `t_base` meets such a name in
-- the printed code of `transformers`, and `t_ofBase` in this module, where
-- the `eq1` of the program would say that two things are equal.
{-# LANGUAGE PackageImports #-}
module Packages where

import Control.Monad.Trans.Identity (IdentityT (..))
import Data.Functor.Classes qualified as Own
import "base" Data.Functor.Classes qualified as Theirs
import Data.Functor.Constant (Constant (..))
import Data.Map (Map)
import Data.Map qualified as Map
import Data.Map.Internal qualified as Taken

-- what the linker has to refuse, and with which messages: test.py reads these
-- lines
-- refused t_base t_ofBase: the module Data.Functor.Classes@base is not printed
-- refused t_containers: Data.Map.Internal:empty: the program has a module of this name
-- refused t_taken: Data.Map.Internal:seven: the program has a module of this name

-- | Two values of it are never equal. The instance is in this module, so that
-- nothing else is met on the way to `eq1`.
data Never a = Never
instance Eq (Never a) where _ == _ = False
instance Theirs.Eq1 Never where liftEq _ _ _ = False

t_base, t_ofBase, t_containers, t_own, t_taken :: [Int]
t_base = [fromEnum ((IdentityT (Constant 1) :: IdentityT (Constant Int) Int) == IdentityT (Constant 2))]
t_ofBase = [fromEnum (Theirs.eq1 (Never :: Never Int) Never)]
t_containers = [Map.size (Map.empty :: Map Int Int)]
t_own = [Own.next 6]
t_taken = [Taken.seven 3]
