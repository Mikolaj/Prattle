{-# LANGUAGE ExtendedDefaultRules, DeriveFoldable #-}
-- The worked examples of GHC.Internal.Data.Foldable of GHC's library, taken out of its documentation by a script, each as a binding; (c) The University of Glasgow and others, under the license in LICENSES/ghc-internal.txt.
module Manual_Data_Foldable_3 where

import qualified Prelude as P__
import Prelude
import GHC.Internal.Data.Monoid (Product (..), Sum (..))
import GHC.Internal.Data.Foldable

data Tree a = Empty | Leaf a | Node (Tree a) a (Tree a) deriving (Show, Foldable)

endless_1223 :: [P__.Int]  -- Bool
endless_1223 = [P__.length (P__.show (
    (
      and (repeat True)
      )
  ))]

t_1236 :: [P__.Int]  -- Bool
t_1236 = P__.map P__.fromEnum (P__.show (
    (
      or []
      )
  ))

t_1239 :: [P__.Int]  -- Bool
t_1239 = P__.map P__.fromEnum (P__.show (
    (
      or [True]
      )
  ))

t_1242 :: [P__.Int]  -- Bool
t_1242 = P__.map P__.fromEnum (P__.show (
    (
      or [False]
      )
  ))

t_1245 :: [P__.Int]  -- Bool
t_1245 = P__.map P__.fromEnum (P__.show (
    (
      or [True, True, False]
      )
  ))

t_1248 :: [P__.Int]  -- Bool
t_1248 = P__.map P__.fromEnum (P__.show (
    (
      or (True : repeat False) -- Infinite list [True,False,False,False,...
      )
  ))

endless_1251 :: [P__.Int]  -- Bool
endless_1251 = [P__.length (P__.show (
    (
      or (repeat False)
      )
  ))]

t_1262 :: [P__.Int]  -- Bool
t_1262 = P__.map P__.fromEnum (P__.show (
    (
      any (> 3) []
      )
  ))

t_1265 :: [P__.Int]  -- Bool
t_1265 = P__.map P__.fromEnum (P__.show (
    (
      any (> 3) [1,2]
      )
  ))

t_1268 :: [P__.Int]  -- Bool
t_1268 = P__.map P__.fromEnum (P__.show (
    (
      any (> 3) [1,2,3,4,5]
      )
  ))

t_1271 :: [P__.Int]  -- Bool
t_1271 = P__.map P__.fromEnum (P__.show (
    (
      any (> 3) [1..]
      )
  ))

endless_1274 :: [P__.Int]  -- Bool
endless_1274 = [P__.length (P__.show (
    (
      any (> 3) [0, -1..]
      )
  ))]

t_1285 :: [P__.Int]  -- Bool
t_1285 = P__.map P__.fromEnum (P__.show (
    (
      all (> 3) []
      )
  ))

t_1288 :: [P__.Int]  -- Bool
t_1288 = P__.map P__.fromEnum (P__.show (
    (
      all (> 3) [1,2]
      )
  ))

t_1291 :: [P__.Int]  -- Bool
t_1291 = P__.map P__.fromEnum (P__.show (
    (
      all (> 3) [1,2,3,4,5]
      )
  ))

t_1294 :: [P__.Int]  -- Bool
t_1294 = P__.map P__.fromEnum (P__.show (
    (
      all (> 3) [1..]
      )
  ))

endless_1297 :: [P__.Int]  -- Bool
endless_1297 = [P__.length (P__.show (
    (
      all (> 3) [4..]
      )
  ))]

t_1363 :: [P__.Int]  -- Bool
t_1363 = P__.map P__.fromEnum (P__.show (
    (
      3 `notElem` []
      )
  ))

t_1366 :: [P__.Int]  -- Bool
t_1366 = P__.map P__.fromEnum (P__.show (
    (
      3 `notElem` [1,2]
      )
  ))

t_1369 :: [P__.Int]  -- Bool
t_1369 = P__.map P__.fromEnum (P__.show (
    (
      3 `notElem` [1,2,3,4,5]
      )
  ))

t_1375 :: [P__.Int]  -- Bool
t_1375 = P__.map P__.fromEnum (P__.show (
    (
      3 `notElem` [1..]
      )
  ))

endless_1378 :: [P__.Int]  -- Bool
endless_1378 = [P__.length (P__.show (
    (
      3 `notElem` ([4..] ++ [3])
      )
  ))]

t_1391 :: [P__.Int]  -- Maybe Integer
t_1391 = P__.map P__.fromEnum (P__.show (
    (
      find (> 42) [0, 5..]
      )
  ))

t_1394 :: [P__.Int]  -- Maybe Integer
t_1394 = P__.map P__.fromEnum (P__.show (
    (
      find (> 12) [1..7]
      )
  ))

