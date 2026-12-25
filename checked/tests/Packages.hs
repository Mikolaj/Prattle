-- | Two modules of this program have the names of modules of packages that are
-- not printed. A name that refers to a module of these packages is refused,
-- since otherwise it would be taken from the program.
module Packages where

import Control.Monad.Trans.Identity (IdentityT (..))
import Data.Functor.Classes ()
import Data.Functor.Constant (Constant (..))
import Data.Map (Map)
import Data.Map qualified as Map
import Data.Map.Internal qualified as Own

t_base, t_containers, t_own :: [Int]
t_base = [fromEnum ((IdentityT (Constant 1) :: IdentityT (Constant Int) Int) == IdentityT (Constant 2))]
t_containers = [Map.size (Map.empty :: Map Int Int)]
t_own = [Own.size (Own.empty 3)]
