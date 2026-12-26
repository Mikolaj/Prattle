-- | A module of the program with the name of a module of GHC's library, but
-- with different types: the constructors of `Bool` are in the reverse order.
module GHC.Internal.Types where

import Prelude ()

data Bool = True | False
