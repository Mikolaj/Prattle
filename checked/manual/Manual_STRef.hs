{-# LANGUAGE ExtendedDefaultRules #-}
-- The worked examples of GHC.Internal.STRef of GHC's library, taken out of its documentation by a script, each as a binding; (c) The University of Glasgow and others, under the license in LICENSES/ghc-internal.txt.
module Manual_STRef where

import qualified Prelude as P__
import Prelude
import GHC.Internal.Control.Monad.ST
import GHC.Internal.STRef


t_35 :: [P__.Int]  -- String
t_35 = P__.map P__.fromEnum (P__.show (
    (
       runST (do
           ref <- newSTRef "hello"
           x <- readSTRef ref
           writeSTRef ref (x ++ "world")
           readSTRef ref )
      )
  ))

