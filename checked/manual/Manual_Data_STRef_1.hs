{-# LANGUAGE ExtendedDefaultRules #-}
-- The worked examples of GHC.Internal.Data.STRef of GHC's library, taken out of its documentation by a script, each as a binding; (c) The University of Glasgow and others, under the license in LICENSES/ghc-internal.txt.
module Manual_Data_STRef_1 where

import qualified Prelude as P__
import Prelude
import GHC.Internal.Control.Monad.ST
import GHC.Internal.Data.STRef


t_37 :: [P__.Int]  -- String
t_37 = P__.map P__.fromEnum (P__.show (
    (
       runST (do
           ref <- newSTRef ""
           modifySTRef ref (const "world")
           modifySTRef ref (++ "!")
           modifySTRef ref ("Hello, " ++)
           readSTRef ref )
      )
  ))

