-- | What `assay` is for: it fits a straight line to the standards of a
-- photometer and reads the concentrations of the samples off that line. It
-- refuses standards that give no trustworthy line, and it says of each sample
-- name either the mean of its replicates or what is wrong with them.
-- free: which way an exact tie goes when a mean or a squared correlation coefficient is printed
-- free: whether standards that are refused still give their refusal when there are no samples at all, or whether the answer is then an empty list
-- free: what happens at a slope of zero, or at a squared correlation coefficient of 0.99, but only within the rounding errors of Double
-- free: whether a slope above zero that is no larger than the rounding errors of Double on these standards counts as zero, "slope not positive", or as the slope that it is
-- free: whether a line end, a tab or another control character in the name of a sample is printed as it is or as one space; names that differ only there are still different names
-- free: whether the space between the name and what follows is there when the name is empty
-- free: what the result is when numbers are so large or so small that the sums of the fit leave the range of Double
module AssayProps where

import Assay (assay)
import Say

-- The answer is "not enough standards" exactly when fewer than three standards
-- are left after dropping, or all that are left have the same concentration,
-- even if their line falls or fits badly.
-- Three standards at two concentrations are enough, and a concentration such as
-- 0.1 three times is one concentration.
p_notEnough :: Integer -> [(Bool, Maybe Double)] -> Say
p_notEnough c rows = is ((assay ts [("A", 1, 1)] == Left "not enough standards") == tooFew (usable ts))
  where
    ts = tubes c rows

-- A standard that contains NaN or an infinite number changes nothing, wherever
-- it is in the list.
-- It affects neither the line nor the range: the sample has the other number of
-- that standard as its absorbance.
p_brokenStandard :: Integer -> Integer -> Bool -> Double -> Say
p_brokenStandard place i inFirst v = is (assay (putIn place (spoilt i inFirst v) stair) [("A", v, 1)] == assay stair [("A", v, 1)])

-- If the slope of the line is zero or negative, the answer is "slope not
-- positive", even if the fit is poor as well.
-- With a positive slope, here a whole number from 1 to 10, I never get that
-- answer.
p_slopeNotPositive :: Integer -> Integer -> Integer -> Say
p_slopeNotPositive a0 b0 d0 = is ((assay (swaying a b d) [("A", whole b, 1)] == Left "slope not positive") == (a <= 0))
  where
    a = within (-10) 10 a0
    b = within 0 50 b0
    d = within (-3) 3 d0

-- I get the same "slope not positive" for any three to six standards whose
-- least-squares line falls, however badly they fit, even if the last standard
-- is higher than the first.
p_fallingLine :: Integer -> Integer -> [(Integer, Integer)] -> Say
p_fallingLine a0 b0 rows = is (not (tooFew ts)) ==> is (assay ts [("A", 1, 1)] == Left "slope not positive")
  where
    ts = leaning (negate (within 1 100 a0)) (within 0 150 b0) 1 (spotsOf rows)

-- With a positive slope the standards are refused if the squared correlation
-- coefficient is below 0.99, and not if it is above. It is compared before any
-- rounding, so 0.9899 is refused although it is printed as 0.990.
-- At exactly 0.99, which the standards here can reach, I accept a refusal too,
-- because of the rounding errors of Double.
-- The refusal gives the coefficient rounded to three decimals, and all three
-- are printed, including zeros, as in 0.051 and 0.007.
-- This holds for any three to six standards of `leaning`; if `near` is set, the
-- slope is chosen so that the coefficient is close to 0.99.
p_poorFit :: Bool -> Integer -> Integer -> Integer -> [(Integer, Integer)] -> Say
p_poorFit near a0 b0 s0 rows = is (not (tooFew ts)) ==> is (judged (assay ts [("A", 1, 1)]))
  where
    spots = spotsOf rows
    atLimit = root (99 * wide (bends spots) `div` max 1 (wide (map fst spots)))
    a = if near then max 1 (atLimit + within (-3) 2 a0) else within 1 100 a0
    b = within 0 150 b0
    ts = leaning a b (within 1 1000 s0) spots
    -- the coefficient is top / bot: the spread of the points on the line,
    -- divided by the spread of the absorbances
    top = wide (map (\(x, _) -> a * x) spots)
    bot = wide (heights a b spots)
    judged (Left why) = 100 * top <= 99 * bot && elem why ["poor fit: " ++ decimals 3 p | p <- nearest (1000 * top) bot]
    judged (Right _) = 100 * top >= 99 * bot

-- All standards count for the line, not only the first and the last: a sample
-- in range is read off the least-squares line, and no other line has a smaller
-- sum of squared differences from the standards.
-- This holds for any three to six standards of `leaning`, in any order, even
-- with several at one concentration; a sample below the intercept gives 0.
p_leastSquares :: [(Integer, Integer)] -> Integer -> Integer -> Integer -> (Integer, Integer) -> Say
p_leastSquares rows a0 b0 s0 (y, k0) = is (not (tooFew ts)) ==> is (elem answer [Right ["A " ++ decimals 2 p ++ " (n=1)"] | p <- nearest (100 * k * max 0 (m - b)) a])
  where
    spots = spotsOf rows
    -- so steep that the squared correlation coefficient is above 0.99
    a = 20 * sum (map (abs . snd) spots) + within 1 100 a0
    b = within 0 150 b0
    s = within 1 1000 s0
    k = within 1 20 k0
    ts = leaning a b s spots
    hs = heights a b spots
    -- the absorbance of the sample is m / s, from the lowest to the highest of
    -- the standards
    m = lowest hs + within 0 (highest hs - lowest hs) y
    answer = assay ts [("A", whole m / whole s, whole k)]

-- If all concentrations are a thousand or a million times larger or smaller,
-- the same standards are refused, with the same message.
-- Otherwise the result before rounding is larger or smaller by the same
-- factor: I get the same line if the dilution makes up for the change of unit.
p_units :: Bool -> (Integer, Integer) -> Integer -> Integer -> (Integer, Integer) -> Say
p_units million (c0, z0) a0 d0 (y0, k0) = is (assay larger [("A", y, k)] == assay ts [("A", y, f * k)]) /\ is (assay smaller [("A", y, f * k)] == assay ts [("A", y, k)])
  where
    f = if million then 1000000 else 1000
    -- an odd slope, so that no result is an exact tie
    a = 2 * within (-3) 15 a0 + 1
    d = within (-3) 3 d0
    -- the concentrations start at c and go up in steps of z; if z = 0 they are
    -- all the same
    c = whole (within 0 9 c0)
    z = whole (within 0 4 z0)
    ts = [(c + z * x, v) | (x, v) <- swaying a 10 d]
    larger = [(x * f, v) | (x, v) <- ts]
    smaller = [(x / f, v) | (x, v) <- ts]
    y = whole (10 + d + within 0 (3 * abs a) y0)
    k = whole (within 1 9 k0)

-- The replicates of one name, all in range (including the lowest and the
-- highest absorbance), give one line: the mean of concentration times dilution
-- with two decimals, and their number.
-- The concentration of a replicate is where the line has exactly its
-- absorbance, or 0 if the replicate is below the intercept. The absorbance
-- counts with all its decimals, and the dilution counts as I give it, 2.5 as
-- two and a half.
-- The fitted line is the least-squares one, not one through the first and last
-- standard.
-- The printed line begins with the name as I typed it. Only a control character
-- in it may also be printed as a space, and the space after the name may be
-- missing only if the name is empty: I type no such names, and a line end
-- printed as it is would split the line in two.
p_meanOfReplicates :: String -> Integer -> Integer -> Integer -> Integer -> (Integer, Integer) -> [(Integer, Integer)] -> Say
p_meanOfReplicates name s0 a0 b0 d0 r rs = oneOf (nearest (100 * total) (a * s * n)) (\p -> is (isLine name (" " ++ decimals 2 p ++ " (n=" ++ numeral n ++ ")") (onlyLine answer)))
  where
    -- all absorbances, including those of the standards, and all dilutions are
    -- whole numbers divided by s
    s = within 1 1000 s0
    a = within 30 60 a0
    b = within 3 50 b0
    d = within (-3) 3 d0
    -- how far the absorbance is above the intercept, and the dilution, from 1
    -- to 20, both multiplied by s
    reps = [(d + within 0 (3 * a) y, s + within 0 (19 * s) k) | (y, k) <- r : take 4 rs]
    n = toInteger (length reps)
    total = sum [k * max 0 y | (y, k) <- reps]
    answer = assay [(x, v / whole s) | (x, v) <- swaying a b d] [(name, whole (b + y) / whole s, whole k / whole s) | (y, k) <- reps]

-- A sample is above range exactly when its absorbance is above the highest
-- absorbance of the standards, and below range exactly when it is below their
-- lowest; between these, both included, it gets a number.
-- The standards here form two groups, and within a group the higher absorbance
-- may well belong to the lower concentration: the concentrations of the two do
-- not matter.
-- The sample is at most 2000 away from the highest or the lowest absorbance,
-- which is enough to go past the other one too; without a bound the number
-- might be too large for a Double.
p_range :: (Integer, Integer) -> (Integer, Integer) -> (Bool, (Integer, Integer)) -> [(Bool, (Integer, Integer))] -> Bool -> Integer -> Say
p_range low high other more fromTop far0
  | y > highest hs = is (answer == Right ["A above range"])
  | y < lowest hs = is (answer == Right ["A below range"])
  | otherwise = is (measured answer)
  where
    points = map bundled ((False, low) : (True, high) : other : take 5 more)
    hs = map snd points
    far = within (-2000) 2000 far0
    y = if fromTop then highest hs - far else lowest hs + far
    answer = assay [(whole x, whole h) | (x, h) <- points] [("A", whole y, 1)]

-- If a sample has several problems, the line names the first of them in this
-- order: no reading, bad dilution, above range, below range.
-- The standards here go from absorbance 1 to 4; a sample at 1 or at 4, or with
-- dilution 1, has no problem and gets a number.
p_firstProblem :: Either Integer Double -> Either Integer Double -> Say
p_firstProblem r s
  | broken y || broken k = says "no reading"
  | k < 1 = says "bad dilution"
  | y > 4 = says "above range"
  | y < 1 = says "below range"
  | otherwise = is (measured answer)
  where
    y = number r
    k = number s
    answer = assay stair [("A", y, k)]
    says why = is (answer == Right ["A " ++ why])

-- If replicates without a problem are followed by one with a problem, I get the
-- line that this replicate would get as the only sample, whatever comes after
-- it.
-- So neither the good ones nor a later problem of another kind is mentioned.
p_firstBadReplicate :: Integer -> [(Integer, Integer)] -> [(Double, Double)] -> Say
p_firstBadReplicate i good rest = is (assay stair (map (named "A") (map sound good ++ troubled i : rest)) == assay stair [named "A" (troubled i)])

-- There is one line for each different name, in the order in which the names
-- first appear, even if replicates of other names are in between; no samples
-- give no lines.
-- Each line begins with the full name as I typed it, even if it reports a
-- problem. The rest is the same as in the line that the samples of this name
-- get when they are the only ones and are called A.
-- Only a control character in a name may also be printed as a space, and the
-- space after the name may be missing only if the name is empty: I type no such
-- names, and a line end printed as it is would split the line in two. Names
-- that then look the same still have a line each.
p_oneLinePerName :: [String] -> [(Integer, (Integer, Integer))] -> Say
p_oneLinePerName names rows = is (either (const False) (inOrder samples (firsts (map nameOf samples))) (assay stair samples))
  where
    samples = [(label names i, reading y, whole (within 0 20 k)) | (i, (y, k)) <- rows]

-- ---- standards

-- Four standards, deliberately not in order. Those at 0 and 3 are d above the
-- line a * x + b, those at 1 and 2 are d below it.
-- These deviations add up to 0, even when each is multiplied by its
-- concentration, so a * x + b is the least-squares line for every d.
swaying :: Integer -> Integer -> Integer -> [(Double, Double)]
swaying a b d = [(2, whole (2 * a + b - d)), (0, whole (b + d)), (3, whole (3 * a + b + d)), (1, whole (a + b - d))]

-- Standards exactly on a line, with the absorbances 1, 2, 3 and 4.
stair :: [(Double, Double)]
stair = swaying 1 1 0

-- Up to six pairs of a concentration from 0 to 12 and a number that determines
-- how far the standards there are from the line.
spotsOf :: [(Integer, Integer)] -> [(Integer, Integer)]
spotsOf rows = [(within 0 12 x, within (-9) 9 t) | (x, t) <- take 6 rows]

-- How far each standard is above or below the line. For every three consecutive
-- p, q, r in the list, t * (r - q), t * (p - r) and t * (q - p) are added to
-- their deviations.
-- These three add up to 0, even when they are multiplied by p, q and r. So the
-- same is true of all deviations together, and this is what makes a line the
-- least-squares one.
bends :: [(Integer, Integer)] -> [Integer]
bends ((p, t) : (q, u) : (r, v) : more) = addOn [t * (r - q), t * (p - r), t * (q - p)] (0 : bends ((q, u) : (r, v) : more))
bends spots = map (const 0) spots

addOn :: [Integer] -> [Integer] -> [Integer]
addOn (d : ds) (e : es) = (d + e) : addOn ds es
addOn _ es = es

-- The line a * x + b at each concentration x, with the deviation added.
heights :: Integer -> Integer -> [(Integer, Integer)] -> [Integer]
heights a b spots = addOn [a * x + b | (x, _) <- spots] (bends spots)

-- Standards whose least-squares line is (a * x + b) / s.
leaning :: Integer -> Integer -> Integer -> [(Integer, Integer)] -> [(Double, Double)]
leaning a b s spots = zip [whole x | (x, _) <- spots] [whole h / whole s | h <- heights a b spots]

-- A standard with concentration and absorbance both from 0 to 9, or both from
-- 1000 to 1009.
bundled :: (Bool, (Integer, Integer)) -> (Integer, Integer)
bundled (high, (x, y)) = (base + within 0 9 x, base + within 0 9 y)
  where
    base = if high then 1000 else 0

-- Standards at only two concentrations, c / 10 and one more than that; a
-- missing absorbance is NaN.
tubes :: Integer -> [(Bool, Maybe Double)] -> [(Double, Double)]
tubes c rows = [(if low then whole c / 10 else whole c / 10 + 1, maybe (0 / 0) id y) | (low, y) <- rows]

usable :: [(Double, Double)] -> [(Double, Double)]
usable ps = [(x, y) | (x, y) <- ps, not (broken x), not (broken y)]

tooFew :: [(Double, Double)] -> Bool
tooFew ps = length ps < 3 || allSame (map fst ps)

allSame :: [Double] -> Bool
allSame [] = True
allSame (x : xs) = all (== x) xs

-- A standard that has to be dropped, with v as its other number.
spoilt :: Integer -> Bool -> Double -> (Double, Double)
spoilt i inFirst v = if inFirst then (noNumber i, v) else (v, noNumber i)

putIn :: Integer -> (Double, Double) -> [(Double, Double)] -> [(Double, Double)]
putIn n p ps = take k ps ++ p : drop k ps
  where
    k = fromInteger (n `mod` 5)

-- ---- samples

named :: String -> (Double, Double) -> (String, Double, Double)
named n (y, k) = (n, y, k)

nameOf :: (String, Double, Double) -> String
nameOf (n, _, _) = n

-- One of my names, or one of those given.
label :: [String] -> Integer -> String
label names i = pile !! fromInteger (i `mod` toInteger (length pile))
  where
    pile = ["urine 1", "urine 2", "A", "a", "A 1", "A\t1", "B"] ++ names

-- An absorbance from 0 to 5, which may be out of range for `stair`, or NaN.
reading :: Integer -> Double
reading y = if v == 6 then 0 / 0 else whole v
  where
    v = within 0 6 y

-- Absorbance and dilution without a problem, for the standards `stair`.
sound :: (Integer, Integer) -> (Double, Double)
sound (y, k) = (whole (within 1 4 y), whole (within 1 20 k))

-- Absorbance and dilution with a problem, for the standards `stair`.
troubled :: Integer -> (Double, Double)
troubled i = case i `mod` 5 of
  0 -> (0 / 0, 1)
  1 -> (2, 0.5)
  2 -> (5, 1)
  3 -> (0, 1)
  _ -> (2, 1 / 0)

-- The names without repetitions, in the order in which they first appear.
firsts :: [String] -> [String]
firsts [] = []
firsts (n : ns) = n : firsts (filter (/= n) ns)

-- Exactly one line for each of these names, in the same order.
inOrder :: [(String, Double, Double)] -> [String] -> [String] -> Bool
inOrder samples (n : ns) (l : ls) = isLine n (behindName samples n) l && inOrder samples ns ls
inOrder _ ns ls = null ns && null ls

-- What follows the name A, including the space, when the samples of this name
-- are called A and are the only ones.
behindName :: [(String, Double, Double)] -> String -> String
behindName samples n = drop 1 (onlyLine (assay stair [("A", y, k) | (m, y, k) <- samples, m == n]))

-- The line is the name followed by the text, which begins with a space; after
-- an empty name this space may be missing.
isLine :: String -> String -> String -> Bool
isLine name text line = begins name text line || (name == "" && line == drop 1 text)

-- The name, character by character, where a space may replace a control
-- character, followed by exactly the text.
begins :: String -> String -> String -> Bool
begins [] text line = line == text
begins (c : cs) text (d : ds) = (d == c || (control c && d == ' ')) && begins cs text ds
begins _ _ [] = False

-- Line ends, tabs and the other control characters; the last two are additional
-- line ends of Unicode.
control :: Char -> Bool
control c = c < ' ' || (c >= '\127' && c <= '\159') || c == '\8232' || c == '\8233'

-- The line, if there is exactly one; empty for a refusal, for several lines or
-- for none.
onlyLine :: Either String [String] -> String
onlyLine (Right [line]) = line
onlyLine _ = ""

-- Exactly one line, which ends in the number of replicates, as only a line with
-- a mean does.
measured :: Either String [String] -> Bool
measured (Right [line]) = take 6 (reverse line) == reverse " (n=1)"
measured _ = False

-- ---- numbers

whole :: Integer -> Double
whole n = fromInteger n

-- n itself if it is from lo to hi, and otherwise some number from lo to hi.
within :: Integer -> Integer -> Integer -> Integer
within lo hi n = lo + (n - lo) `mod` (hi - lo + 1)

lowest :: [Integer] -> Integer
lowest [] = 0
lowest (h : hs) = foldr min h hs

highest :: [Integer] -> Integer
highest [] = 0
highest (h : hs) = foldr max h hs

-- The spread of these numbers: the sum of the squared differences between every
-- two of them.
wide :: [Integer] -> Integer
wide hs = sum [(g - h) * (g - h) | g <- hs, h <- hs]

-- The square root, rounded down.
root :: Integer -> Integer
root v = toInteger (length (takeWhile (\r -> r * r <= v) [1 ..]))

broken :: Double -> Bool
broken v = isNaN v || isInfinite v

noNumber :: Integer -> Double
noNumber i = case i `mod` 3 of
  0 -> 0 / 0
  1 -> 1 / 0
  _ -> negate (1 / 0)

number :: Either Integer Double -> Double
number (Left i) = noNumber i
number (Right v) = v

-- The whole numbers nearest to top / bot: one of them, or two at an exact tie.
nearest :: Integer -> Integer -> [Integer]
nearest top bot = [p | p <- [top `div` bot, top `div` bot + 1], 2 * abs (p * bot - top) <= bot]

-- p with a point before its last n digits: decimals 2 7250 is "72.50".
decimals :: Int -> Integer -> String
decimals n p = numeral (p `div` 10 ^ n) ++ "." ++ lastDigits n p

numeral :: Integer -> String
numeral p = if p < 10 then [digit p] else numeral (p `div` 10) ++ [digit (p `mod` 10)]

lastDigits :: Int -> Integer -> String
lastDigits n p = if n == 0 then "" else lastDigits (n - 1) (p `div` 10) ++ [digit (p `mod` 10)]

digit :: Integer -> Char
digit p = "0123456789" !! fromInteger p
