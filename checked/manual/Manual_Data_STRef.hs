{-# LANGUAGE ExtendedDefaultRules #-}
-- The worked examples of GHC.Internal.Data.STRef of GHC's library, taken out of its documentation by a script, each as a binding; (c) The University of Glasgow and others, under the license in LICENSES/ghc-internal.txt.
module Manual_Data_STRef where

import qualified Prelude as P__
import Prelude
import GHC.Internal.Control.Monad.ST
import GHC.Internal.Control.Monad (replicateM_)
import GHC.Internal.Data.STRef


io_54 :: IO ()  -- IO ()
io_54 = (
    (
       print (runST (do
           ref <- newSTRef 0
           replicateM_ 1000 $ modifySTRef ref (+1)
           readSTRef ref ))
      )
  )

