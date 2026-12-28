{-# LANGUAGE ExtendedDefaultRules #-}
-- The worked examples of GHC.Internal.Integer of GHC's library, taken out of its documentation by a script, each as a binding; (c) The University of Glasgow and others, under the license in LICENSES/ghc-internal.txt.
module Manual_Integer where

import qualified Prelude as P__
import Prelude
import GHC.Internal.Integer


t_107 :: [P__.Int]  -- Integer
t_107 = P__.map P__.fromEnum (P__.show (
    (
      plusInteger 3 2
      )
  ))

t_110 :: [P__.Int]  -- Integer
t_110 = P__.map P__.fromEnum (P__.show (
    (
      (+) 3 2
      )
  ))

t_119 :: [P__.Int]  -- Integer
t_119 = P__.map P__.fromEnum (P__.show (
    (
      minusInteger 3 2
      )
  ))

t_122 :: [P__.Int]  -- Integer
t_122 = P__.map P__.fromEnum (P__.show (
    (
      (-) 3 2
      )
  ))

t_131 :: [P__.Int]  -- Integer
t_131 = P__.map P__.fromEnum (P__.show (
    (
      timesInteger 3 2
      )
  ))

t_134 :: [P__.Int]  -- Integer
t_134 = P__.map P__.fromEnum (P__.show (
    (
      (*) 3 2
      )
  ))

t_143 :: [P__.Int]  -- Integer
t_143 = P__.map P__.fromEnum (P__.show (
    (
      negateInteger (-6)
      )
  ))

t_146 :: [P__.Int]  -- Integer
t_146 = P__.map P__.fromEnum (P__.show (
    (
      negate (-6)
      )
  ))

t_155 :: [P__.Int]  -- Integer
t_155 = P__.map P__.fromEnum (P__.show (
    (
      absInteger (-6)
      )
  ))

t_158 :: [P__.Int]  -- Integer
t_158 = P__.map P__.fromEnum (P__.show (
    (
      abs (-6)
      )
  ))

t_167 :: [P__.Int]  -- Integer
t_167 = P__.map P__.fromEnum (P__.show (
    (
      signumInteger 5
      )
  ))

t_170 :: [P__.Int]  -- Integer
t_170 = P__.map P__.fromEnum (P__.show (
    (
      signum 5
      )
  ))

t_184 :: [P__.Int]  -- (Integer, Integer)
t_184 = P__.map P__.fromEnum (P__.show (
    (
      divMod 10 2
      )
  ))

t_193 :: [P__.Int]  -- Integer
t_193 = P__.map P__.fromEnum (P__.show (
    (
      10 `divInteger` 2
      )
  ))

t_206 :: [P__.Int]  -- Integer
t_206 = P__.map P__.fromEnum (P__.show (
    (
      7 `modInteger` 3
      )
  ))

t_209 :: [P__.Int]  -- Integer
t_209 = P__.map P__.fromEnum (P__.show (
    (
      7 `mod` 3
      )
  ))

t_223 :: [P__.Int]  -- (Integer, Integer)
t_223 = P__.map P__.fromEnum (P__.show (
    (
      quotRem 10 2
      )
  ))

t_232 :: [P__.Int]  -- Integer
t_232 = P__.map P__.fromEnum (P__.show (
    (
      quotInteger 10 2
      )
  ))

t_235 :: [P__.Int]  -- Integer
t_235 = P__.map P__.fromEnum (P__.show (
    (
      quot 10 2
      )
  ))

t_246 :: [P__.Int]  -- Integer
t_246 = P__.map P__.fromEnum (P__.show (
    (
      remInteger 3 2
      )
  ))

t_249 :: [P__.Int]  -- Integer
t_249 = P__.map P__.fromEnum (P__.show (
    (
      rem 3 2
      )
  ))

t_258 :: [P__.Int]  -- Bool
t_258 = P__.map P__.fromEnum (P__.show (
    (
      6 `eqInteger` 6
      )
  ))

t_261 :: [P__.Int]  -- Bool
t_261 = P__.map P__.fromEnum (P__.show (
    (
      6 == 6
      )
  ))

t_270 :: [P__.Int]  -- Bool
t_270 = P__.map P__.fromEnum (P__.show (
    (
      6 `neqInteger` 7
      )
  ))

t_273 :: [P__.Int]  -- Bool
t_273 = P__.map P__.fromEnum (P__.show (
    (
      6 /= 7
      )
  ))

t_282 :: [P__.Int]  -- Bool
t_282 = P__.map P__.fromEnum (P__.show (
    (
      3 `leInteger` 5
      )
  ))

t_285 :: [P__.Int]  -- Bool
t_285 = P__.map P__.fromEnum (P__.show (
    (
      3 <= 5
      )
  ))

t_294 :: [P__.Int]  -- Bool
t_294 = P__.map P__.fromEnum (P__.show (
    (
      5 `gtInteger` 3
      )
  ))

t_297 :: [P__.Int]  -- Bool
t_297 = P__.map P__.fromEnum (P__.show (
    (
      5 > 3
      )
  ))

t_306 :: [P__.Int]  -- Bool
t_306 = P__.map P__.fromEnum (P__.show (
    (
      3 `ltInteger` 5
      )
  ))

t_309 :: [P__.Int]  -- Bool
t_309 = P__.map P__.fromEnum (P__.show (
    (
      3 < 5
      )
  ))

t_318 :: [P__.Int]  -- Bool
t_318 = P__.map P__.fromEnum (P__.show (
    (
      5 `geInteger` 3
      )
  ))

t_321 :: [P__.Int]  -- Bool
t_321 = P__.map P__.fromEnum (P__.show (
    (
      5 >= 3
      )
  ))

t_330 :: [P__.Int]  -- Ordering
t_330 = P__.map P__.fromEnum (P__.show (
    (
      compareInteger 2 10
      )
  ))

t_333 :: [P__.Int]  -- Ordering
t_333 = P__.map P__.fromEnum (P__.show (
    (
      compare 2 10
      )
  ))

