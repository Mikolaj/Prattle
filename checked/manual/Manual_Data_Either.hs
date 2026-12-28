{-# LANGUAGE ExtendedDefaultRules #-}
-- The worked examples of GHC.Internal.Data.Either of GHC's library, taken out of its documentation by a script, each as a binding; (c) The University of Glasgow and others, under the license in LICENSES/ghc-internal.txt.
module Manual_Data_Either where

import qualified Prelude as P__
import Prelude
import Control.Monad ( when )
import GHC.Internal.Data.Either


io_264 :: IO ()  -- IO ()
io_264 = (
  let
        report e = when (isLeft e) $ putStrLn "ERROR"
  in
    (
      report (Right 1)
      )
  )

io_265 :: IO ()  -- IO ()
io_265 = (
  let
        report e = when (isLeft e) $ putStrLn "ERROR"
  in
    (
      report (Left "parse error")
      )
  )

io_295 :: IO ()  -- IO ()
io_295 = (
  let
        report e = when (isRight e) $ putStrLn "SUCCESS"
  in
    (
      report (Left "parse error")
      )
  )

io_296 :: IO ()  -- IO ()
io_296 = (
  let
        report e = when (isRight e) $ putStrLn "SUCCESS"
  in
    (
      report (Right 1)
      )
  )

