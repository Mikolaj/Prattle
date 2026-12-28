-- | What `waterBill` is for: it divides the one water bill of an allotment
-- garden among the plots, by their meters and with the leaked water in equal
-- parts, to the cent. A list with a mistake in it gets no bill, but a line
-- for each thing to put right.
-- free up to 300: waterBill: not free, only not covered: a changed function differs at one to three small texts, such as the empty one, while the properties are about whole bills and lists; in the usual two minutes about ten of the 300 are tried, and none is refused
-- free: what happens with tabs, carriage returns and anything else that is not plain ASCII
module WaterBillProps where

import Numeric.Natural (Natural)
import Say
import WaterBill

-- Numbers and amounts as they are written

digit :: Natural -> Char
digit d = toEnum (48 + fromIntegral d)

digits :: Natural -> String
digits n = if n < 10 then [digit n] else digits (n `div` 10) ++ [digit (n `mod` 10)]

money :: Natural -> String
money c = digits (c `div` 100) ++ "." ++ [digit (c `div` 10 `mod` 10), digit (c `mod` 10)]

-- The list that I type: a plot is its old reading and its use, and the plots
-- are called P1, P2 and so on

count :: [a] -> Natural
count [] = 0
count (_ : xs) = 1 + count xs

used :: [(Natural, Natural)] -> Natural
used [] = 0
used ((_, u) : ps) = u + used ps

meter :: String -> Natural -> Natural -> String
meter name old use = name ++ " " ++ digits old ++ " " ++ digits (old + use)

plotLines :: Natural -> [(Natural, Natural)] -> [String]
plotLines _ [] = []
plotLines i ((old, u) : ps) = meter ('P' : digits i) old u : plotLines (i + 1) ps

-- | The bill in cents, the old reading of the main meter, the loss, the plots.
sheet :: Natural -> Natural -> Natural -> [(Natural, Natural)] -> String
sheet c m l ps = unlines (("bill " ++ money c) : meter "main" m (l + used ps) : plotLines 1 ps)

-- The parts of the answer

lastOf :: [String] -> String
lastOf [] = ""
lastOf [x] = x
lastOf (_ : xs) = lastOf xs

cents :: Natural -> String -> Natural
cents n [] = n
cents n (c : cs)
  | '0' <= c && c <= '9' = cents (10 * n + fromIntegral (fromEnum c - 48)) cs
  | otherwise = cents n cs

-- | The amounts in cents of all lines except the last two.
amounts :: [String] -> [Natural]
amounts (x : y : z : more) = cents 0 (lastOf (words x)) : amounts (y : z : more)
amounts _ = []

paid :: String -> [Natural]
paid input = amounts (lines (fst (waterBill input)))

answerLines :: Natural -> [(Natural, Natural)] -> [Natural] -> [String]
answerLines i ((_, u) : ps) (a : as) = unwords ['P' : digits i, digits u, money a] : answerLines (i + 1) ps as
answerLines _ _ _ = []

-- not proved: not attempted yet
-- | The plots together pay the bill, to the cent.
p_addsUp :: Natural -> Natural -> Natural -> (Natural, Natural) -> [(Natural, Natural)] -> Say
p_addsUp c m l p ps = is (sum (paid (sheet c m l (p : ps))) == c)

-- not proved: not attempted yet
-- | The exact text of the answer, whatever the amounts are: each plot in my
-- order with its use, then the loss, then the main use and the bill.
p_toTheLetter :: Natural -> Natural -> Natural -> (Natural, Natural) -> [(Natural, Natural)] -> Say
p_toTheLetter c m l p ps = is (waterBill input == (unlines (answerLines 1 (p : ps) (paid input) ++ ends), True))
  where
    input = sheet c m l (p : ps)
    ends = ["loss " ++ digits l, unwords ["total", digits (l + used (p : ps)), money c]]

-- With n plots, a plot has n times its use plus the loss as its part, out of n
-- times the main use

parts :: Natural -> Natural -> [(Natural, Natural)] -> [Natural]
parts _ _ [] = []
parts n l ((_, u) : ps) = (n * u + l) : parts n l ps

near :: Natural -> Natural -> [Natural] -> [Natural] -> Bool
near _ _ [] [] = True
near c whole (w : ws) (a : as) = a * whole < c * w + whole && c * w < a * whole + whole && near c whole ws as
near _ _ _ _ = False

-- not proved: not attempted yet
-- | Every plot pays its exact share, for its use and an equal part of the loss,
-- with a difference of less than one cent up or down. A share of whole cents
-- stays as it is.
p_nearTheShare :: Natural -> Natural -> (Natural, Natural) -> [(Natural, Natural)] -> Say
p_nearTheShare c l p ps = is (l + used (p : ps) > 0) ==> is (near c (n * (l + used (p : ps))) (parts n l (p : ps)) (paid (sheet c 0 l (p : ps))))
  where n = count (p : ps)

-- | For each plot whether it got a missing cent, and what it had lost by
-- rounding down.
lost :: Integer -> Integer -> [Natural] -> [Natural] -> [(Bool, Integer)]
lost c whole (w : ws) (a : as) = (up, if up then rest + whole else rest) : lost c whole ws as
  where
    rest = c * toInteger w - toInteger a * whole
    up = rest < 0
lost _ _ _ _ = []

before :: (Bool, Integer) -> [(Bool, Integer)] -> Bool
before _ [] = True
before (up, x) ((up', y) : more) = (up == up' || (if up then x >= y else x < y)) && before (up, x) more

mostFirst :: [(Bool, Integer)] -> Bool
mostFirst [] = True
mostFirst (x : xs) = before x xs && mostFirst xs

-- not proved: not attempted yet
-- | No plot gets a missing cent if another one that gets none lost more by
-- rounding, or lost the same and comes earlier in the list.
p_missingCents :: Natural -> Natural -> (Natural, Natural) -> [(Natural, Natural)] -> Say
p_missingCents c l p ps = is (mostFirst (lost (toInteger c) (toInteger (n * (l + used (p : ps)))) (parts n l (p : ps)) (paid (sheet c 0 l (p : ps)))))
  where n = count (p : ps)

alike :: Natural -> [Natural] -> [(Natural, Natural)]
alike _ [] = []
alike u (old : olds) = (old, u) : alike u olds

-- | Whether the first amount is followed by equal ones, and then perhaps only
-- by ones that are a cent less.
level :: Natural -> [Natural] -> Bool
level _ [] = True
level a (b : bs) = (a == b && level a bs) || (a == b + 1 && level' b bs)

level' :: Natural -> [Natural] -> Bool
level' _ [] = True
level' b (x : xs) = b == x && level' b xs

levelAll :: [Natural] -> Bool
levelAll [] = False
levelAll (a : as) = level a as

-- not proved: not attempted yet
-- | Plots that all used the same pay the same, except that the first ones in
-- the list may pay a cent more.
p_sameUse :: Natural -> Natural -> Natural -> Natural -> [Natural] -> Say
p_sameUse c l u old olds = is (levelAll (paid (sheet c 0 l (alike u (old : olds)))))

-- not proved: not attempted yet
-- | When no meter moved at all, the bill is still paid, in equal parts, with
-- the odd cents on the first ones in the list.
p_nobodyUsedAny :: Natural -> Natural -> Natural -> [Natural] -> Say
p_nobodyUsedAny c m old olds = is (levelAll as && sum as == c && count as == count (old : olds))
  where as = paid (sheet c m 0 (alike 0 (old : olds)))

fromZero :: [(Natural, Natural)] -> [(Natural, Natural)]
fromZero [] = []
fromZero ((_, u) : ps) = (0, u) : fromZero ps

-- not proved: not attempted yet
-- | Only the use matters, not where a meter stood before.
p_oldReadings :: Natural -> Natural -> Natural -> (Natural, Natural) -> [(Natural, Natural)] -> Say
p_oldReadings c m l p ps = is (waterBill (sheet c m l (p : ps)) == waterBill (sheet c 0 l (fromZero (p : ps))))

times :: Natural -> Char -> String
times n c = if n == 0 then "" else c : times (n - 1) c

zerosInFront :: Natural -> String -> String
zerosInFront _ [] = []
zerosInFront z (c : cs) = if '0' <= c && c <= '9' then times z '0' ++ c : cs else c : cs

looseWords :: Natural -> Natural -> [String] -> String
looseWords g _ [] = times g ' '
looseWords g z (w : ws) = times (g + 1) ' ' ++ zerosInFront z w ++ looseWords g z ws

-- | Each line with more spaces and zeros, and a blank line before it; no end of
-- line after the last.
loose :: Natural -> Natural -> [String] -> String
loose _ _ [] = ""
loose g z (x : xs) = times g ' ' ++ "\n" ++ looseWords g z (words x) ++ (if count xs == 0 then "" else "\n") ++ loose g z xs

-- not proved: not attempted yet
-- | More spaces, blank lines, leading zeros and a missing line end after the
-- last line change nothing in the answer.
p_looseTyping :: Natural -> Natural -> Natural -> (Natural, Natural) -> [(Natural, Natural)] -> Say
p_looseTyping g z c p ps = is (waterBill (loose (g `mod` 4) (z `mod` 4) (lines (sheet c 7 1 (p : ps)))) == waterBill (sheet c 7 1 (p : ps)))

larger :: Natural -> [(Natural, Natural)] -> [(Natural, Natural)]
larger _ [] = []
larger k ((old, u) : ps) = (old, k * u) : larger k ps

-- not proved: not attempted yet
-- | If all uses and the loss are multiplied by the same number, everybody pays
-- what they paid before, even with readings of more than twenty digits.
p_onlyProportions :: Natural -> Natural -> Natural -> (Natural, Natural) -> [(Natural, Natural)] -> Say
p_onlyProportions k c l p ps = is (paid (sheet c 0 (k' * l) (larger k' (p : ps))) == paid (sheet c 0 l (p : ps)))
  where k' = (k + 1) * 100000000000000000000

-- | A plot line of one of five kinds, and what is wrong with it, if anything.
kind :: Natural -> Natural -> (String, String)
kind i k
  | k == 0 = (name ++ " 3 3", "")
  | k == 1 = (name ++ " 10 9", "meter ran backwards")
  | k == 2 = (name ++ " 4", "plot expected")
  | k == 3 = (name ++ " Smith 3 4", "plot expected")
  | otherwise = ("", "")
  where name = 'P' : digits i

kinds :: Natural -> [Natural] -> [(String, String)]
kinds _ [] = [("Last 5 x", "plot expected")]
kinds i (k : ks) = kind i (k `mod` 5) : kinds (i + 1) ks

mainKind :: Maybe Bool -> (String, String)
mainKind Nothing = ("main 5 5", "")
mainKind (Just True) = ("main 10 9", "meter ran backwards")
mainKind (Just False) = ("Main 5 5", "main expected")

-- | The lines of the answer for these reasons, the first of which is for line
-- n; an empty reason means no mistake.
report :: Natural -> [String] -> [String]
report _ [] = []
report n (r : rs) = if r == "" then report (n + 1) rs else ("line " ++ digits n ++ ": " ++ r) : report (n + 1) rs

-- not proved: not attempted yet
-- | Every wrong line is named once with its number and its reason, in the order
-- of the list. Right lines and blank ones are not named, and nobody gets a
-- bill.
p_allMistakes :: Bool -> Maybe Bool -> [Natural] -> Say
p_allMistakes b m ks = is (waterBill (unlines (map fst rows)) == (unlines (report 1 (map snd rows)), False))
  where rows = (if b then ("bill 5.00", "") else ("5.00", "bill expected")) : mainKind m : kinds 1 ks

nameOf :: String -> String
nameOf [] = []
nameOf (c : cs) = if '!' <= c && c <= '~' then c : nameOf cs else nameOf cs

reading :: Bool -> String
reading backwards = if backwards then " 5 4" else " 4 5"

-- not proved: not attempted yet
-- | A name from an earlier plot line is reported where it occurs again, even
-- if the meter of the earlier line ran backwards. If its own meter ran
-- backwards, that is the only reason given. A name that differs in a capital
-- is another name.
p_nameAgain :: Bool -> Bool -> String -> [(Natural, Natural)] -> Say
p_nameAgain b b' s ps = is (waterBill input == (unlines (first ++ [second]), False))
  where
    name = nameOf s
    input = unlines (["bill 5.00", "main 0 9", 'x' : name ++ reading b] ++ plotLines 1 ps ++ ['x' : name ++ reading b', 'X' : name ++ " 1 1"])
    first = if b then ["line 3: meter ran backwards"] else []
    second = "line " ++ digits (4 + count ps) ++ ": " ++ (if b' then "meter ran backwards" else 'x' : name ++ " again")

-- not proved: not attempted yet
-- | A plot line that does not have the right form does not use up its name: if
-- the name occurs on a right line later, only the first line is wrong.
p_nameStillFree :: Bool -> String -> [(Natural, Natural)] -> Say
p_nameStillFree short s ps = is (waterBill input == ("line 3: plot expected\n", False))
  where
    name = 'x' : nameOf s
    input = unlines (["bill 5.00", "main 0 9", name ++ (if short then " 4" else " 4 5 6")] ++ plotLines 1 ps ++ [name ++ " 4 5"])

-- not proved: not attempted yet
-- | If the plots used more than went through the main meter, there is no bill
-- but one line with both uses.
p_moreThanMain :: Natural -> Natural -> Natural -> Natural -> [(Natural, Natural)] -> Say
p_moreThanMain c m y d ps = is (waterBill input == ("plots use " ++ digits (used plots) ++ ", main only " ++ digits y ++ "\n", False))
  where
    plots = (m, y + 1 + d) : ps
    input = unlines (("bill " ++ money c) : meter "main" m y : plotLines 1 plots)

plain :: String -> String
plain [] = []
plain (c : cs) = if ' ' <= c && c <= '~' then c : plain cs else plain cs

-- not proved: not attempted yet
-- | If there are no more than two lines that are not blank, that is all I am
-- told, whatever they say.
p_notEnough :: String -> String -> Natural -> Say
p_notEnough s t g = is (waterBill (unlines ["", plain s, times (g `mod` 4) ' ', plain t, ""]) == ("not enough lines\n", False))

-- not proved: not attempted yet
-- | An amount without exactly two digits after a point and one before it is no
-- amount, and a reading with anything but digits is no reading.
p_oddNumbers :: Natural -> Say
p_oddNumbers n = each [d, d ++ ".", d ++ ".5", d ++ ".500", ".50", "-" ++ d ++ ".50", d ++ ",50", d ++ ".5x"] badAmount /\ each [d ++ "a", "-" ++ d, "+" ++ d, d ++ ".0", d ++ ",0"] badReading
  where
    d = digits n
    badAmount a = is (waterBill ("bill " ++ a ++ "\nmain 0 9\nAda 0 9\n") == ("line 1: bill expected\n", False))
    badReading r = is (waterBill ("bill 5.00\nmain " ++ r ++ " 9\nAda " ++ r ++ " 9\nBob 0 " ++ r ++ "\n") == ("line 2: main expected\nline 3: plot expected\nline 4: plot expected\n", False))
