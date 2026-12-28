{-# LANGUAGE ExtendedDefaultRules #-}
-- The worked examples of GHC.Internal.List of GHC's library, taken out of its documentation by a script, each as a binding; (c) The University of Glasgow and others, under the license in LICENSES/ghc-internal.txt.
module Manual_List where

import qualified Prelude as P__
import GHC.Internal.Base
import Prelude (Num (..), Ord (..), Int, Double, odd, not, undefined)
import Control.DeepSeq (force)
import GHC.Internal.List


t_80 :: [P__.Int]  -- GHC.Internal.Bignum.Integer.Integer
t_80 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      head [1, 2, 3]
      )
  ))

t_83 :: [P__.Int]  -- GHC.Internal.Bignum.Integer.Integer
t_83 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      head [1..]
      )
  ))

t_86 :: [P__.Int]  -- a
t_86 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      head []
      )
  ))

t_117 :: [P__.Int]  -- Maybe (a, [a])
t_117 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      uncons []
      )
  ))

t_120 :: [P__.Int]  -- Maybe (GHC.Internal.Bignum.Integer.Integer, [GHC.Internal.Bignum.Integer.Integer])
t_120 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      uncons [1]
      )
  ))

t_123 :: [P__.Int]  -- Maybe (GHC.Internal.Bignum.Integer.Integer, [GHC.Internal.Bignum.Integer.Integer])
t_123 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      uncons [1, 2, 3]
      )
  ))

t_142 :: [P__.Int]  -- Maybe ([a], a)
t_142 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      unsnoc []
      )
  ))

t_145 :: [P__.Int]  -- Maybe ([GHC.Internal.Bignum.Integer.Integer], GHC.Internal.Bignum.Integer.Integer)
t_145 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      unsnoc [1]
      )
  ))

t_148 :: [P__.Int]  -- Maybe ([GHC.Internal.Bignum.Integer.Integer], GHC.Internal.Bignum.Integer.Integer)
t_148 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      unsnoc [1, 2, 3]
      )
  ))

t_181 :: [P__.Int]  -- [GHC.Internal.Bignum.Integer.Integer]
t_181 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      tail [1, 2, 3]
      )
  ))

t_184 :: [P__.Int]  -- [GHC.Internal.Bignum.Integer.Integer]
t_184 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      tail [1]
      )
  ))

t_187 :: [P__.Int]  -- [a]
t_187 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      tail []
      )
  ))

t_202 :: [P__.Int]  -- GHC.Internal.Bignum.Integer.Integer
t_202 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      last [1, 2, 3]
      )
  ))

endless_205 :: [P__.Int]  -- GHC.Internal.Bignum.Integer.Integer
endless_205 = [P__.length (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      last [1..]
      )
  ))]

t_208 :: [P__.Int]  -- a
t_208 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      last []
      )
  ))

t_228 :: [P__.Int]  -- [GHC.Internal.Bignum.Integer.Integer]
t_228 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      init [1, 2, 3]
      )
  ))

t_231 :: [P__.Int]  -- [GHC.Internal.Bignum.Integer.Integer]
t_231 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      init [1]
      )
  ))

t_234 :: [P__.Int]  -- [a]
t_234 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      init []
      )
  ))

t_245 :: [P__.Int]  -- Bool
t_245 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      null []
      )
  ))

t_247 :: [P__.Int]  -- Bool
t_247 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      null [1]
      )
  ))

t_249 :: [P__.Int]  -- Bool
t_249 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      null [1..]
      )
  ))

t_259 :: [P__.Int]  -- Int
t_259 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      length []
      )
  ))

t_261 :: [P__.Int]  -- Int
t_261 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      length ['a', 'b', 'c']
      )
  ))

endless_263 :: [P__.Int]  -- Int
endless_263 = [P__.length (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      length [1..]
      )
  ))]

t_295 :: [P__.Int]  -- [GHC.Internal.Bignum.Integer.Integer]
t_295 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      filter odd [1, 2, 3]
      )
  ))

t_298 :: [P__.Int]  -- [[Char]]
t_298 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      filter (\l -> length l > 3) ["Hello", ", ", "World", "!"]
      )
  ))

t_301 :: [P__.Int]  -- [GHC.Internal.Bignum.Integer.Integer]
t_301 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      filter (/= 3) [1, 2, 3, 4, 3, 2, 1]
      )
  ))

t_339 :: [P__.Int]  -- GHC.Internal.Bignum.Integer.Integer
t_339 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      foldl (+) 0 [1..4]
      )
  ))

t_341 :: [P__.Int]  -- GHC.Internal.Bignum.Integer.Integer
t_341 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      foldl (+) 42 []
      )
  ))

t_343 :: [P__.Int]  -- GHC.Internal.Bignum.Integer.Integer
t_343 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      foldl (-) 100 [1..4]
      )
  ))

t_345 :: [P__.Int]  -- [Char]
t_345 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      foldl (\reversedString nextChar -> nextChar : reversedString) "foo" ['a', 'b', 'c', 'd']
      )
  ))

endless_347 :: [P__.Int]  -- GHC.Internal.Bignum.Integer.Integer
endless_347 = [P__.length (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      foldl (+) 0 [1..]
      )
  ))]

t_444 :: [P__.Int]  -- GHC.Internal.Bignum.Integer.Integer
t_444 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      foldl1 (+) [1..4]
      )
  ))

t_446 :: [P__.Int]  -- GHC.Internal.Bignum.Integer.Integer
t_446 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      foldl1 (+) []
      )
  ))

t_448 :: [P__.Int]  -- GHC.Internal.Bignum.Integer.Integer
t_448 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      foldl1 (-) [1..4]
      )
  ))

t_450 :: [P__.Int]  -- Bool
t_450 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      foldl1 (&&) [True, False, True, True]
      )
  ))

t_452 :: [P__.Int]  -- Bool
t_452 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      foldl1 (||) [False, False, True, True]
      )
  ))

endless_454 :: [P__.Int]  -- GHC.Internal.Bignum.Integer.Integer
endless_454 = [P__.length (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      foldl1 (+) [1..]
      )
  ))]

t_470 :: [P__.Int]  -- GHC.Internal.Bignum.Integer.Integer
t_470 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      sum []
      )
  ))

t_472 :: [P__.Int]  -- GHC.Internal.Bignum.Integer.Integer
t_472 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      sum [42]
      )
  ))

