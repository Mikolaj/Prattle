{-# LANGUAGE GHC2024 #-}
-- | What the customer probably wants. All sums are exact, in Rational.
module Assay (assay) where

import Data.List (nub)

assay :: [(Double, Double)] -> [(String, Double, Double)] -> Either String [String]
assay standards samples
  | length points < 3 || length (nub concs) < 2 = Left "not enough standards"
  | slope <= 0 = Left "slope not positive"
  | fit < 99 / 100 = Left ("poor fit: " ++ decimals 3 fit)
  | otherwise = Right (map lineOf (nub [n | (n, _, _) <- samples]))
  where
    points = [(toRational x, toRational y) | (x, y) <- standards, not (broken x), not (broken y)]
    concs = map fst points
    absorbs = map snd points
    midX = mean concs
    midY = mean absorbs
    sxx = sum [(x - midX) * (x - midX) | x <- concs]
    syy = sum [(y - midY) * (y - midY) | y <- absorbs]
    sxy = sum [(x - midX) * (y - midY) | (x, y) <- zip concs absorbs]
    slope = sxy / sxx
    intercept = midY - slope * midX
    fit = sxy * sxy / (sxx * syy)

    lineOf name = case concatMap problem reps of
      why : _ -> name ++ " " ++ why
      [] -> name ++ " " ++ decimals 2 (mean (map amount reps)) ++ " (n=" ++ show (length reps) ++ ")"
      where
        reps = [(y, k) | (n, y, k) <- samples, n == name]

    problem :: (Double, Double) -> [String]
    problem (y, k)
      | broken y || broken k = ["no reading"]
      | k < 1 = ["bad dilution"]
      | toRational y > maximum absorbs = ["above range"]
      | toRational y < minimum absorbs = ["below range"]
      | otherwise = []

    amount :: (Double, Double) -> Rational
    amount (y, k) = max 0 ((toRational y - intercept) / slope) * toRational k

broken :: Double -> Bool
broken v = isNaN v || isInfinite v

mean :: [Rational] -> Rational
mean vs = sum vs / fromIntegral (length vs)

-- | A number that is not negative, with this many digits after the point.
decimals :: Int -> Rational -> String
decimals n v = show whole ++ "." ++ replicate (n - length after) '0' ++ after
  where
    (whole, rest) = (round (v * 10 ^ n) :: Integer) `divMod` (10 ^ n)
    after = show rest
