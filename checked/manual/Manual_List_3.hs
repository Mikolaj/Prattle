{-# LANGUAGE ExtendedDefaultRules #-}
-- The worked examples of GHC.Internal.List of GHC's library, taken out of its documentation by a script, each as a binding; (c) The University of Glasgow and others, under the license in LICENSES/ghc-internal.txt.
module Manual_List_3 where

import qualified Prelude as P__
import GHC.Internal.Base
import Prelude (Num (..), Ord (..), Int, Double, odd, not, undefined)
import Control.DeepSeq (force)
import GHC.Internal.List


t_1145 :: [P__.Int]  -- [a]
t_1145 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      drop 3 []
      )
  ))

t_1148 :: [P__.Int]  -- [GHC.Internal.Bignum.Integer.Integer]
t_1148 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      drop (-1) [1,2]
      )
  ))

t_1151 :: [P__.Int]  -- [GHC.Internal.Bignum.Integer.Integer]
t_1151 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      drop 0 [1,2]
      )
  ))

t_1188 :: [P__.Int]  -- ([Char], [Char])
t_1188 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      splitAt 6 "Hello World!"
      )
  ))

t_1191 :: [P__.Int]  -- ([GHC.Internal.Bignum.Integer.Integer], [GHC.Internal.Bignum.Integer.Integer])
t_1191 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      splitAt 3 [1,2,3,4,5]
      )
  ))

t_1194 :: [P__.Int]  -- ([GHC.Internal.Bignum.Integer.Integer], [GHC.Internal.Bignum.Integer.Integer])
t_1194 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      splitAt 1 [1,2,3]
      )
  ))

t_1197 :: [P__.Int]  -- ([GHC.Internal.Bignum.Integer.Integer], [GHC.Internal.Bignum.Integer.Integer])
t_1197 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      splitAt 3 [1,2,3]
      )
  ))

t_1200 :: [P__.Int]  -- ([GHC.Internal.Bignum.Integer.Integer], [GHC.Internal.Bignum.Integer.Integer])
t_1200 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      splitAt 4 [1,2,3]
      )
  ))

t_1203 :: [P__.Int]  -- ([GHC.Internal.Bignum.Integer.Integer], [GHC.Internal.Bignum.Integer.Integer])
t_1203 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      splitAt 0 [1,2,3]
      )
  ))

t_1206 :: [P__.Int]  -- ([GHC.Internal.Bignum.Integer.Integer], [GHC.Internal.Bignum.Integer.Integer])
t_1206 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      splitAt (-1) [1,2,3]
      )
  ))

t_1229 :: [P__.Int]  -- ([a], [a])
t_1229 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      span undefined []
      )
  ))

t_1245 :: [P__.Int]  -- ([GHC.Internal.Bignum.Integer.Integer], [GHC.Internal.Bignum.Integer.Integer])
t_1245 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      span (< 3) [1,2,3,4,1,2,3,4]
      )
  ))

t_1248 :: [P__.Int]  -- ([GHC.Internal.Bignum.Integer.Integer], [GHC.Internal.Bignum.Integer.Integer])
t_1248 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      span (< 9) [1,2,3]
      )
  ))

t_1251 :: [P__.Int]  -- ([GHC.Internal.Bignum.Integer.Integer], [GHC.Internal.Bignum.Integer.Integer])
t_1251 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      span (< 0) [1,2,3]
      )
  ))

t_1269 :: [P__.Int]  -- ([a], [a])
t_1269 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      break undefined []
      )
  ))

t_1288 :: [P__.Int]  -- ([GHC.Internal.Bignum.Integer.Integer], [GHC.Internal.Bignum.Integer.Integer])
t_1288 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      break (> 3) [1,2,3,4,1,2,3,4]
      )
  ))

t_1291 :: [P__.Int]  -- ([GHC.Internal.Bignum.Integer.Integer], [GHC.Internal.Bignum.Integer.Integer])
t_1291 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      break (< 9) [1,2,3]
      )
  ))

t_1294 :: [P__.Int]  -- ([GHC.Internal.Bignum.Integer.Integer], [GHC.Internal.Bignum.Integer.Integer])
t_1294 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      break (> 9) [1,2,3]
      )
  ))

t_1310 :: [P__.Int]  -- GHC.Internal.Bignum.Integer.Integer
t_1310 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      head (reverse [undefined, 1])
      )
  ))

t_1313 :: [P__.Int]  -- [GHC.Internal.Bignum.Integer.Integer]
t_1313 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      reverse (1 : 2 : undefined)
      )
  ))

t_1318 :: [P__.Int]  -- [a]
t_1318 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      reverse []
      )
  ))

t_1321 :: [P__.Int]  -- [GHC.Internal.Bignum.Integer.Integer]
t_1321 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      reverse [42]
      )
  ))

t_1324 :: [P__.Int]  -- [GHC.Internal.Bignum.Integer.Integer]
t_1324 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      reverse [2,5,7]
      )
  ))

endless_1327 :: [P__.Int]  -- [GHC.Internal.Bignum.Integer.Integer]
endless_1327 = [P__.length (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      reverse [1..]
      )
  ))]

t_1341 :: [P__.Int]  -- Bool
t_1341 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      and []
      )
  ))

t_1344 :: [P__.Int]  -- Bool
t_1344 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      and [True]
      )
  ))

t_1347 :: [P__.Int]  -- Bool
t_1347 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      and [False]
      )
  ))

t_1350 :: [P__.Int]  -- Bool
t_1350 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      and [True, True, False]
      )
  ))

t_1353 :: [P__.Int]  -- Bool
t_1353 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      and (False : repeat True) -- Infinite list [False,True,True,True,True,True,True...
      )
  ))

endless_1356 :: [P__.Int]  -- Bool
endless_1356 = [P__.length (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      and (repeat True)
      )
  ))]

t_1374 :: [P__.Int]  -- Bool
t_1374 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      or []
      )
  ))

t_1377 :: [P__.Int]  -- Bool
t_1377 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      or [True]
      )
  ))

t_1380 :: [P__.Int]  -- Bool
t_1380 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      or [False]
      )
  ))

t_1383 :: [P__.Int]  -- Bool
t_1383 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      or [True, True, False]
      )
  ))

t_1386 :: [P__.Int]  -- Bool
t_1386 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      or (True : repeat False) -- Infinite list [True,False,False,False,False,False,False...
      )
  ))

endless_1389 :: [P__.Int]  -- Bool
endless_1389 = [P__.length (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      or (repeat False)
      )
  ))]

t_1409 :: [P__.Int]  -- Bool
t_1409 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      any (> 3) []
      )
  ))

t_1412 :: [P__.Int]  -- Bool
t_1412 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      any (> 3) [1,2]
      )
  ))

t_1415 :: [P__.Int]  -- Bool
t_1415 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      any (> 3) [1,2,3,4,5]
      )
  ))

t_1418 :: [P__.Int]  -- Bool
t_1418 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      any (> 3) [1..]
      )
  ))

