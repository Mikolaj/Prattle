{-# LANGUAGE ExtendedDefaultRules #-}
-- The worked examples of GHC.Internal.Control.Monad of GHC's library, taken out of its documentation by a script, each as a binding; (c) The University of Glasgow and others, under the license in LICENSES/ghc-internal.txt.
module Manual_Control_Monad_1 where

import qualified Prelude as P__
import Prelude
import GHC.Internal.Control.Monad


t_113 :: [P__.Int]  -- Maybe Int
t_113 = P__.map P__.fromEnum (P__.show (
  let
        safeDiv x y = guard (y /= 0) >> Just (x `div` y :: Int)
  in
    (
      safeDiv 4 0
      )
  ))

t_116 :: [P__.Int]  -- Maybe Int
t_116 = P__.map P__.fromEnum (P__.show (
  let
        safeDiv x y = guard (y /= 0) >> Just (x `div` y :: Int)
  in
    (
      safeDiv 4 2
      )
  ))

io_319 :: IO ()  -- IO [String]
io_319 = (P__.>>= P__.print) (
  let
        safeDiv x y = guard (y /= 0) >> Just (x `div` y :: Int)
  in
    (
      replicateM 3 getLine
      )
  )

io_344 :: IO ()  -- IO ()
io_344 = (
  let
        safeDiv x y = guard (y /= 0) >> Just (x `div` y :: Int)
  in
    (
      replicateM_ 3 (putStr "a")
      )
  )

t_367 :: [P__.Int]  -- Maybe ()
t_367 = P__.map P__.fromEnum (P__.show (
  let
        safeDiv x y = guard (y /= 0) >> Just (x `div` y :: Int)
  in
    (
      unless (pi > exp 1) Nothing
      )
  ))

t_404 :: [P__.Int]  -- Maybe Integer
t_404 = P__.map P__.fromEnum (P__.show (
  let
        safeDiv x y = guard (y /= 0) >> Just (x `div` y :: Int)
  in
    (
      mfilter odd (Just 1)
      )
  ))

t_406 :: [P__.Int]  -- Maybe Integer
t_406 = P__.map P__.fromEnum (P__.show (
  let
        safeDiv x y = guard (y /= 0) >> Just (x `div` y :: Int)
  in
    (
      mfilter odd (Just 2)
      )
  ))

