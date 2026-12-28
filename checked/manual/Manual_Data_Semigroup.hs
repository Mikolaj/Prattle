{-# LANGUAGE ExtendedDefaultRules #-}
-- The worked examples of Data.Semigroup of GHC's library, taken out of its documentation by a script, each as a binding; (c) The University of Glasgow and others, under the license in LICENSES/ghc-internal.txt.
module Manual_Data_Semigroup where

import qualified Prelude as P__
import Prelude
import Data.List.NonEmpty (NonEmpty (..))
import GHC.Internal.Data.Semigroup.Internal
import Data.Semigroup


t_31 :: [P__.Int]  -- Min Int
t_31 = P__.map P__.fromEnum (P__.show (
    (
      Min 1 <> Min 2 <> Min 3 <> Min 4 :: Min Int
      )
  ))

t_40 :: [P__.Int]  -- NonEmpty Integer
t_40 = P__.map P__.fromEnum (P__.show (
    (
      (1 :| [])
      )
  ))

t_45 :: [P__.Int]  -- NonEmpty Integer
t_45 = P__.map P__.fromEnum (P__.show (
    (
      (1 :| [2, 3, 4])
      )
  ))

t_55 :: [P__.Int]  -- Min Int
t_55 = P__.map P__.fromEnum (P__.show (
    (
      sconcat (1 :| [2, 3, 4]) :: Min Int
      )
  ))

t_58 :: [P__.Int]  -- Max Int
t_58 = P__.map P__.fromEnum (P__.show (
    (
      sconcat (1 :| [2, 3, 4]) :: Max Int
      )
  ))

t_63 :: [P__.Int]  -- String
t_63 = P__.map P__.fromEnum (P__.show (
    (
      "foo" <> "bar"
      )
  ))

t_137 :: [P__.Int]  -- [Integer]
t_137 = P__.map P__.fromEnum (P__.show (
    (
      take 10 $ cycle1 [1, 2, 3]
      )
  ))

t_140 :: [P__.Int]  -- Either a Integer
t_140 = P__.map P__.fromEnum (P__.show (
    (
      cycle1 (Right 1)
      )
  ))

endless_143 :: [P__.Int]  -- Either Integer b
endless_143 = [P__.length (P__.show (
    (
      cycle1 (Left 1)
      )
  ))]

t_154 :: [P__.Int]  -- String
t_154 = P__.map P__.fromEnum (P__.show (
  let
        hello = diff "Hello, "
  in
    (
      appEndo hello "World!"
      )
  ))

t_157 :: [P__.Int]  -- String
t_157 = P__.map P__.fromEnum (P__.show (
  let
        hello = diff "Hello, "
  in
    (
      appEndo (hello <> mempty) "World!"
      )
  ))

t_160 :: [P__.Int]  -- String
t_160 = P__.map P__.fromEnum (P__.show (
  let
        hello = diff "Hello, "
  in
    (
      appEndo (mempty <> hello) "World!"
      )
  ))

t_166 :: [P__.Int]  -- String
t_166 = P__.map P__.fromEnum (P__.show (
  let
        hello = diff "Hello, "
  in
  let
        world = diff "World"
  in
  let
        excl = diff "!"
  in
    (
      appEndo (hello <> (world <> excl)) mempty
      )
  ))

t_169 :: [P__.Int]  -- String
t_169 = P__.map P__.fromEnum (P__.show (
  let
        hello = diff "Hello, "
  in
  let
        world = diff "World"
  in
  let
        excl = diff "!"
  in
    (
      appEndo ((hello <> world) <> excl) mempty
      )
  ))

t_179 :: [P__.Int]  -- Min Integer
t_179 = P__.map P__.fromEnum (P__.show (
    (
      Min 42 <> Min 3
      )
  ))

t_182 :: [P__.Int]  -- Min Integer
t_182 = P__.map P__.fromEnum (P__.show (
    (
      sconcat $ Min 1 :| [ Min n | n <- [2 .. 100]]
      )
  ))

t_264 :: [P__.Int]  -- Max Integer
t_264 = P__.map P__.fromEnum (P__.show (
    (
      Max 42 <> Max 3
      )
  ))

t_267 :: [P__.Int]  -- Max Integer
t_267 = P__.map P__.fromEnum (P__.show (
    (
      sconcat $ Max 1 :| [ Max n | n <- [2 .. 100]]
      )
  ))

t_352 :: [P__.Int]  -- Arg Integer Integer
t_352 = P__.map P__.fromEnum (P__.show (
    (
      minimum [ Arg (x * x) x | x <- [-10 .. 10] ]
      )
  ))

t_355 :: [P__.Int]  -- Arg Double Double
t_355 = P__.map P__.fromEnum (P__.show (
    (
      maximum [ Arg (-0.2*x^2 + 1.5*x + 1) x | x <- [-10 .. 10] ]
      )
  ))

t_358 :: [P__.Int]  -- Arg Double Double
t_358 = P__.map P__.fromEnum (P__.show (
    (
      minimum [ Arg (-0.2*x^2 + 1.5*x + 1) x | x <- [-10 .. 10] ]
      )
  ))

t_376 :: [P__.Int]  -- Min (Arg Integer ())
t_376 = P__.map P__.fromEnum (P__.show (
    (
      Min (Arg 0 ()) <> Min (Arg 1 ())
      )
  ))

t_379 :: [P__.Int]  -- Arg Int String
t_379 = P__.map P__.fromEnum (P__.show (
    (
      minimum [ Arg (length name) name | name <- ["violencia", "lea", "pixie"]]
      )
  ))

t_386 :: [P__.Int]  -- Max (Arg Integer ())
t_386 = P__.map P__.fromEnum (P__.show (
    (
      Max (Arg 0 ()) <> Max (Arg 1 ())
      )
  ))

t_389 :: [P__.Int]  -- Arg Int String
t_389 = P__.map P__.fromEnum (P__.show (
    (
      maximum [ Arg (length name) name | name <- ["violencia", "lea", "pixie"]]
      )
  ))

t_408 :: [P__.Int]  -- Bool
t_408 = P__.map P__.fromEnum (P__.show (
    (
      Arg 0 0 == Arg 0 1
      )
  ))

t_454 :: [P__.Int]  -- First Integer
t_454 = P__.map P__.fromEnum (P__.show (
    (
      First 0 <> First 10
      )
  ))

t_457 :: [P__.Int]  -- First Integer
t_457 = P__.map P__.fromEnum (P__.show (
    (
      sconcat $ First 1 :| [ First n | n <- [2 ..] ]
      )
  ))

t_525 :: [P__.Int]  -- Last Integer
t_525 = P__.map P__.fromEnum (P__.show (
    (
      Last 0 <> Last 10
      )
  ))

endless_528 :: [P__.Int]  -- Last Integer
endless_528 = [P__.length (P__.show (
    (
      sconcat $ Last 1 :| [ Last n | n <- [2..]]
      )
  ))]

t_655 :: [P__.Int]  -- String
t_655 = P__.map P__.fromEnum (P__.show (
    (
      mtimesDefault 0 "bark"
      )
  ))

t_658 :: [P__.Int]  -- String
t_658 = P__.map P__.fromEnum (P__.show (
    (
      mtimesDefault 3 "meow"
      )
  ))

