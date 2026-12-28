-- of: right liquidhaskell tests/pos/Polyqual.hs nearestCenter
-- The signature, and those definitions in this file that come from its
-- measures, are from there: BSD-3-Clause, Copyright (c) 2013-2014, Ranjit
-- Jhala, see originals/liquidhaskell/LICENSE.
-- more than the original, p_nearestCenter: there is a centre, and all numbers are finite
-- | nearestCenter :: n:Int -> GenPoint a n -> [Point n] -> Point n: given
-- points with n numbers it returns one with n numbers. The points are built
-- to have n numbers, and a is ().
--
-- In Liquid Haskell a `Double` is a real number; in GHC a `Double` can also
-- be an infinity or NaN, and for these the guards `x >= 0` and `x < 0` of the
-- module leave out a case.
module NearestCenterProps where

import Polyqual
import Say

fit :: Int -> [Double] -> [Double]
fit n xs = take n (xs ++ repeat 0)

-- as it stands: false in GHC if there is no centre, since `minimumBy` throws at
-- an empty list and its type in Liquid Haskell does not say so
p_nearestCenterAsItStands :: [Double] -> [[Double]] -> Say
p_nearestCenterAsItStands x cs = claim x (map (fit (length x)) cs)

-- and where a number is not finite
p_nearestCenterOfAnyNumbers :: [Double] -> [Double] -> [[Double]] -> Say
p_nearestCenterOfAnyNumbers x c cs = claim x (map (fit (length x)) (c : cs))

p_nearestCenter :: [Double] -> [[Double]] -> Say
p_nearestCenter x cs = is (not (null cs)) ==> is (all finite (concat (x : cs))) ==> claim x (map (fit (length x)) cs)

finite :: Double -> Bool
finite d = not (isNaN d || isInfinite d)

claim :: [Double] -> [[Double]] -> Say
claim x cs = is (length (nearestCenter n (WrapType x ()) cs) == n) where n = length x
