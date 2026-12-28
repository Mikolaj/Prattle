{-# LANGUAGE ExtendedDefaultRules #-}
-- The worked examples of GHC.Internal.Debug.Trace of GHC's library, taken out of its documentation by a script, each as a binding; (c) The University of Glasgow and others, under the license in LICENSES/ghc-internal.txt.
module Manual_Debug_Trace where

import qualified Prelude as P__
import Prelude
import GHC.Internal.Debug.Trace


t_100 :: [P__.Int]  -- String
t_100 = P__.map P__.fromEnum (P__.show (
  let
        x = 123; f = show
  in
    (
      trace ("calling f with x = " ++ show x) (f x)
      )
  ))

t_117 :: [P__.Int]  -- String
t_117 = P__.map P__.fromEnum (P__.show (
    (
      traceId "hello"
      )
  ))

t_146 :: [P__.Int]  -- (Integer, [Char])
t_146 = P__.map P__.fromEnum (P__.show (
    (
      traceShowId (1+2+3, "hello" ++ "world")
      )
  ))

t_158 :: [P__.Int]  -- (String, String)
t_158 = P__.map P__.fromEnum (P__.show (
    (
      traceWith fst ("hello","world")
      )
  ))

t_171 :: [P__.Int]  -- [Integer]
t_171 = P__.map P__.fromEnum (P__.show (
    (
      traceShowWith length [1,2,3]
      )
  ))

t_192 :: [P__.Int]  -- Maybe Integer
t_192 = P__.map P__.fromEnum (P__.show (
    (
      do
          x <- Just 3
          traceM ("x: " ++ show x)
          y <- pure 12
          traceM ("y: " ++ show y)
          pure (x*2 + y)
      )
  ))

t_212 :: [P__.Int]  -- Maybe Integer
t_212 = P__.map P__.fromEnum (P__.show (
    (
      do
          x <- Just 3
          traceShowM x
          y <- pure 12
          traceShowM y
          pure (x*2 + y)
      )
  ))

