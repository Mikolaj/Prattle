{-# LANGUAGE ExtendedDefaultRules #-}
-- The worked examples of GHC.Internal.Data.Unique of GHC's library, taken out of its documentation by a script, each as a binding; (c) The University of Glasgow and others, under the license in LICENSES/ghc-internal.txt.
module Manual_Data_Unique where

import qualified Prelude as P__
import Prelude
import GHC.Internal.Data.Unique


io_35 :: IO ()  -- IO ()
io_35 = (
    (
       do x <- newUnique
          print (x == x)
          y <- newUnique
          print (x == y)
      )
  )

