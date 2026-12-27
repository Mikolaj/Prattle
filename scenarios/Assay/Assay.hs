-- | Photometer evaluation: fit a straight line through the standards and
-- determine the concentration of each sample from it.
module Assay (assay) where

import Data.List (nub)
import Numeric (showFFloat)

-- | The standards are pairs of concentration and absorbance, the samples are
-- triples of name, absorbance and dilution factor. The result is one line
-- per name, or the reason why the standards cannot be used.
assay :: [(Double, Double)] -> [(String, Double, Double)]
      -> Either String [String]
assay standards samples
  | length usable < 3 || allEqual concentrations = Left "not enough standards"
  | allEqual absorbances || not (slope > 0) = Left "slope not positive"
  | not (rSquared >= 0.99) = Left ("poor fit: " ++ decimals 3 rSquared)
  | otherwise = Right (map line (nub [name | (name, _, _) <- samples]))
  -- Equal absorbances have slope zero, but rounding may make it positive.
  -- The two negated comparisons hold also for NaN, which the fit gives
  -- when numbers are too large for their squares to be a Double.
  where
    usable = [(c, a) | (c, a) <- standards, finite c, finite a]
    (concentrations, absorbances) = unzip usable

    -- Ordinary least squares, in terms of the deviations from the means.
    dc = deviations concentrations
    da = deviations absorbances
    slope = sumOfProducts dc da / sumOfProducts dc dc
    intercept = mean absorbances - slope * mean concentrations
    correlation = sumOfProducts dc da
                  / (sqrt (sumOfProducts dc dc) * sqrt (sumOfProducts da da))
    rSquared = correlation * correlation

    -- The line for all replicates of one name. Here mapM returns the problem of
    -- the first replicate that has one, or else the values of all replicates.
    line :: String -> String
    line name =
      case mapM evaluate [(a, d) | (n, a, d) <- samples, n == name] of
        Left problem -> name ++ " " ++ problem
        Right values -> name ++ " " ++ decimals 2 (mean values)
                        ++ " (n=" ++ show (length values) ++ ")"

    -- The problem of one replicate, or its concentration before dilution.
    evaluate :: (Double, Double) -> Either String Double
    evaluate (absorbance, dilution)
      | not (finite absorbance && finite dilution) = Left "no reading"
      | dilution < 1 = Left "bad dilution"
      | absorbance > maximum absorbances = Left "above range"
      | absorbance < minimum absorbances = Left "below range"
      | concentration > 0 = Right (concentration * dilution)
      | otherwise = Right 0
      where
        concentration = (absorbance - intercept) / slope

finite :: Double -> Bool
finite x = not (isNaN x || isInfinite x)

allEqual :: [Double] -> Bool
allEqual xs = and (zipWith (==) xs (drop 1 xs))

mean :: [Double] -> Double
mean xs = sum xs / fromIntegral (length xs)

deviations :: [Double] -> [Double]
deviations xs = map (subtract (mean xs)) xs

sumOfProducts :: [Double] -> [Double] -> Double
sumOfProducts xs ys = sum (zipWith (*) xs ys)

-- The number rounded to this many decimals, never with an exponent.
decimals :: Int -> Double -> String
decimals n x = showFFloat (Just n) x ""
