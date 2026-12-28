{-# LANGUAGE ExtendedDefaultRules #-}
-- The worked examples of System.Timeout of GHC's library, taken out of its documentation by a script, each as a binding; (c) The University of Glasgow and others, under the license in LICENSES/ghc-internal.txt.
module Manual_System_Timeout where

import qualified Prelude as P__
import Prelude
import Control.Concurrent (threadDelay)
import System.Timeout


io_67 :: IO ()  -- IO (Maybe String)
io_67 = (P__.>>= P__.print) (
    (
      timeout 1000000 (threadDelay 1000 *> pure "finished on time")
      )
  )

io_70 :: IO ()  -- IO (Maybe String)
io_70 = (P__.>>= P__.print) (
    (
      timeout 10000 (threadDelay 100000 *> pure "finished on time")
      )
  )

