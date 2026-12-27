-- | Photometer evaluation: a calibration line is fitted through standards of
-- known concentration, and the concentrations of samples are read off it.
module Assay
  ( assay
    -- * The parts of 'assay'
  , leastSquares
  , groupByName
  , replicatesText
  , valuesOrFirstProblem
  , allEqual
  , meanOf
  , isFinite
  , showDecimals
  , showCount
  ) where

import Numeric (showFFloat)

-- | The standards are pairs (concentration, absorbance), the samples triples
-- (name, absorbance, dilution factor). The result is one line of text for
-- each name of a sample, or what is wrong with the standards.
--
-- The tests of the slope and of the fit are written so that a NaN, which only
-- numbers near the limits of 'Double' lead to, is refused as well.
assay :: [(Double, Double)] -> [(String, Double, Double)]
      -> Either String [String]
assay standards samples
  | length usable < 3 || allEqual concentrations = Left "not enough standards"
  | allEqual absorbances || not (slope > 0) = Left "slope not positive"
  | not (rSquared >= 0.99) = Left ("poor fit: " ++ showDecimals 3 rSquared)
  | otherwise =
      Right [ name ++ " " ++ replicatesText results
            | (name, results) <- groupByName evaluated ]
  where
    usable = [(c, a) | (c, a) <- standards, isFinite c, isFinite a]
    concentrations = map fst usable
    absorbances = map snd usable
    lowest = minimum absorbances
    highest = maximum absorbances
    (slope, intercept, rSquared) = leastSquares usable

    evaluated = [ (name, evaluate absorbance dilution)
                | (name, absorbance, dilution) <- samples ]

    evaluate absorbance dilution
      | not (isFinite absorbance && isFinite dilution) = Left "no reading"
      | dilution < 1 = Left "bad dilution"
      | absorbance > highest = Left "above range"
      | absorbance < lowest = Left "below range"
      | otherwise =
          Right (max 0 ((absorbance - intercept) / slope) * dilution)

-- | Slope, intercept and squared correlation coefficient of the line
-- y = slope * x + intercept that fits the points (x, y) best.
leastSquares :: [(Double, Double)] -> (Double, Double, Double)
leastSquares points = (slope, intercept, rSquared)
  where
    slope = sxy / sxx
    intercept = meanY - slope * meanX
    rSquared = (sxy * sxy) / (sxx * syy)

    sxx = sum [(x - meanX) * (x - meanX) | (x, _) <- points]
    sxy = sum [(x - meanX) * (y - meanY) | (x, y) <- points]
    syy = sum [(y - meanY) * (y - meanY) | (_, y) <- points]
    meanX = meanOf (map fst points)
    meanY = meanOf (map snd points)

-- | Each name once, in order of first appearance, with all that belongs to
-- it, in the order given.
groupByName :: [(String, a)] -> [(String, [a])]
groupByName [] = []
groupByName ((name, x) : rest) =
  (name, x : [y | (other, y) <- rest, other == name])
  : groupByName [(other, y) | (other, y) <- rest, other /= name]

-- | What the line of a sample says after the name: the mean of the replicates
-- and their number, or the first problem among them.
replicatesText :: [Either String Double] -> String
replicatesText results = case valuesOrFirstProblem results of
  Left problem -> problem
  Right values ->
    showDecimals 2 (meanOf values) ++ " (n=" ++ showCount (length values) ++ ")"

-- | All values if there is no problem, else the first problem.
valuesOrFirstProblem :: [Either problem a] -> Either problem [a]
valuesOrFirstProblem [] = Right []
valuesOrFirstProblem (Left problem : _) = Left problem
valuesOrFirstProblem (Right x : rest) = case valuesOrFirstProblem rest of
  Left problem -> Left problem
  Right xs -> Right (x : xs)

-- | Checked on the standards themselves, because the rounding in a mean can
-- make equal numbers seem to differ from it.
allEqual :: Eq a => [a] -> Bool
allEqual [] = True
allEqual (x : xs) = foldr (\y others -> y == x && others) True xs

meanOf :: [Double] -> Double
meanOf xs = sum xs / fromIntegral (length xs)

isFinite :: Double -> Bool
isFinite x = not (isNaN x || isInfinite x)

-- | The number rounded to this many decimals.
showDecimals :: Int -> Double -> String
showDecimals decimals x = showFFloat (Just decimals) x ""

-- | The decimal digits of a number that is not negative.
showCount :: Int -> String
showCount n
  | n < 10 = lastDigit
  | otherwise = showCount (div n 10) ++ lastDigit
  where
    lastDigit = take 1 (drop (mod n 10) "0123456789")
