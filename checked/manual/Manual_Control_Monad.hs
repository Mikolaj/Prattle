{-# LANGUAGE ExtendedDefaultRules #-}
-- The worked examples of GHC.Internal.Control.Monad of GHC's library, taken out of its documentation by a script, each as a binding; (c) The University of Glasgow and others, under the license in LICENSES/ghc-internal.txt.
module Manual_Control_Monad where

import qualified Prelude as P__
import Prelude
import Control.Monad.State
import GHC.Internal.Control.Monad


t_326 :: [P__.Int]  -- ([Integer], Integer)
t_326 = P__.map P__.fromEnum (P__.show (
  let
        safeDiv x y = guard (y /= 0) >> Just (x `div` y :: Int)
  in
    (
      runState (replicateM 3 $ state $ \s -> (s, s + 1)) 1
      )
  ))

