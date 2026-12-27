-- | What `classReport` is for: from the tests of a term and the marks of each
-- pupil it makes the lines of my report, one for each pupil with the result
-- in percent and the grade, and at the end one for the class. I hand these
-- grades out, so a mark that I mistyped has to be pointed out to me, and
-- the rounding, the struck out mark and the limits of the grades have to be
-- exact.
-- free: which of two marks with the same share and the same weight is struck out, since the report is the same either way
-- free: whether digits of other scripts than 0 to 9 count as digits in a mark
-- free: whether a pupil whose name is empty, or nothing but blanks, has "(no name)" instead of the name
-- free: whether blanks before and after the name of a pupil are printed; a blank is any character that Unicode calls white space: the space, the tab, all line ends (U+000A to U+000D, U+0085, U+2028, U+2029) and the wide, narrow and non-breaking spaces
module ClassReportProps where

import ClassReport (classReport)
import Say

-- ---- texts

nth :: Integer -> String -> Char
nth _ [] = ' '
nth n (c : cs) = if n <= 0 then c else nth (n - 1) cs

digits :: Integer -> String
digits n
  | n < 10 = [nth n "0123456789"]
  | otherwise = digits (n `div` 10) ++ [nth (n `mod` 10) "0123456789"]

-- The mark for this many half points: 35 is "17.5".
halves :: Integer -> String
halves h = digits (h `div` 2) ++ (if odd h then ".5" else "")

-- Marks of all kinds: points, and from the negative numbers an absence, an
-- excuse and a mark that has to be checked.
mark :: Integer -> String
mark h
  | h >= 0 = halves h
  | h `mod` 3 == 2 = "a"
  | h `mod` 3 == 1 = "e"
  | otherwise = "8,5"

firstLine :: [String] -> String
firstLine [] = ""
firstLine (l : _) = l

lastLine :: [String] -> String
lastLine [] = ""
lastLine [l] = l
lastLine (_ : ls) = lastLine ls

-- ---- tests and marks

leftOut :: (Integer, Integer) -> Bool
leftOut (full, weight) = full < 1 || weight < 1

-- The report for Ana as the only pupil, given each test with her mark in it.
alone :: [((Integer, Integer), String)] -> [String]
alone cs = classReport (map fst cs) [("Ana", map snd cs)]

-- A test of 1000 * g points and a mark in it, given by its share in
-- thousandths and its weight. A share of 0 is written as an absence.
column :: Integer -> (Integer, Integer) -> ((Integer, Integer), String)
column g (share, weight) =
  ((1000 * g, weight), if share == 0 then "a" else digits (g * share))

weights :: [(Integer, Integer)] -> Integer
weights [] = 0
weights ((_, weight) : ms) = weight + weights ms

-- The sum of weight times share; a share above the full one counts as full.
weighted :: [(Integer, Integer)] -> Integer
weighted [] = 0
weighted ((share, weight) : ms) = weight * min 1000 share + weighted ms

-- The report for a single mark whose share is the weighted average of these.
single :: [(Integer, Integer)] -> [String]
single ms = alone [((1000 * weights ms, 1), digits (weighted ms))]

-- ---- marks that have to be checked

aMark :: String -> Bool
aMark s = s == "a" || s == "e" || aNumber s

aNumber :: String -> Bool
aNumber [] = False
aNumber (c : cs) =
  c >= '0' && c <= '9' && (cs == "" || cs == ".5" || aNumber cs)

-- A proper mark, or a wrong one in a test that is left out.
harmless :: (Bool, Bool) -> ((Integer, Integer), String)
harmless (True, b) = ((10, 1), if b then "07.5" else "e")
harmless (False, b) = (if b then (0, 3) else (3, -1), "??")

inTest :: String -> ((Integer, Integer), String)
inTest s = ((10, 1), s)

letter :: Integer -> Char
letter n = nth (n `mod` 12) "5.0aeAEx+,- "

-- A mark has to be digits, possibly followed by .5, or the small letter a, or
-- the small letter e. Any other text, such as A or E, gives "check mark" with
-- its place in my list as I wrote it, and no result for the class.
-- The columns of tests that are left out count for the place, but the marks in
-- them are not checked, and the first wrong mark is the one that is named.
p_checkMark :: [(Bool, Bool)] -> [Integer] -> [String] -> Say
p_checkMark before letters after = is (not (aMark s)) ==> is (report == ["Ana: check mark " ++ place, "Class: none"])
  where
    s = map letter letters
    report = alone (map harmless before ++ inTest s : map inTest after)
    place = digits (1 + toInteger (length before))

-- ---- rounding and grades

-- Chosen so that most tests are near a limit.
limit :: Integer -> Integer
limit 0 = 50
limit 1 = 65
limit 2 = 80
limit 3 = 90
limit 4 = 100
limit _ = 0

grade :: Integer -> Char
grade k
  | k >= 90 = 'A'
  | k >= 80 = 'B'
  | k >= 65 = 'C'
  | k >= 50 = 'D'
  | otherwise = 'F'

-- A test of 100 * m points with some weight, and a mark in it from k - 0.5
-- percent to just below k + 0.5 percent of the points: r says where in between,
-- in steps of half a point. The mark has up to two leading zeros.
near :: Integer -> ((Integer, Integer), (Integer, Integer)) -> ((Integer, Integer), String)
near k ((m0, w), (r, z)) = ((100 * m, 1 + abs w), zeros ++ halves (max 0 ((2 * k - 1) * m + r `mod` (2 * m))))
  where
    m = 1 + m0 `mod` 1000
    zeros = replicate (fromInteger (z `mod` 3)) '0'

-- If each mark is from k - 0.5 percent to just below k + 0.5 percent of its
-- points, then so is the result, and it is written as k percent with the grade
-- for k, whatever points and weights the tests have and however many there are.
-- So it is rounded only once, from the exact result, and the grade is decided
-- after rounding: 79.45 percent is 79% and a C, 79.5 percent is 80% and a B.
-- Leading zeros in a mark change nothing, and slightly more than the full
-- points is still 100 percent.
p_percentAndGrade :: Integer -> Integer -> ((Integer, Integer), (Integer, Integer)) -> [((Integer, Integer), (Integer, Integer))] -> Say
p_percentAndGrade i d first more = is (alone (map (near k) (first : more)) == ["Ana: " ++ digits k ++ "% " ++ [grade k], "Class: " ++ digits k ++ "%"])
  where
    k = (limit (i `mod` 6) + d) `mod` 101

number :: Integer -> String -> Integer
number n [] = n
number n (c : cs) = number (10 * n + toInteger (length (takeWhile (/= c) "0123456789"))) cs

-- Whatever the tests are and however different the marks, the grade is the one
-- for the whole percent printed before it: from 90 A, from 80 B, from 65 C,
-- from 50 D, below that F.
-- A pupil with at least one counted mark has such a line, and one without any
-- has "no marks".
p_gradeFitsPercent :: [((Integer, Integer), Integer)] -> Say
p_gradeFitsPercent rows = is (line == (if any counted cs then "Ana: " ++ percent ++ "% " ++ [grade (number 0 percent)] else "Ana: no marks"))
  where
    cs = map goodColumn rows
    line = firstLine (alone cs)
    percent = takeWhile (\c -> elem c "0123456789") (drop 5 line)

-- ---- the weighted average

-- A share between 0 and 12 tenths, and a weight of at least 1.
tenths :: (Integer, Integer) -> (Integer, Integer)
tenths (a, b) = (100 * (a `mod` 13), 1 + abs b)

withExcuse :: [((Integer, Integer), String)] -> [((Integer, Integer), String)]
withExcuse [] = []
withExcuse (c : cs) = c : inTest "e" : cs

-- With one, two or three counted marks, and an excused one as well, nothing is
-- struck out: the result is the sum of weight times share, divided by the sum
-- of the weights, however many points each test has.
-- An absence counts as 0 points, and points above the full points count as
-- full.
p_weightedAverage :: (Integer, Integer) -> [(Integer, Integer)] -> Say
p_weightedAverage a more = is (alone (withExcuse (zipWith column [1, 2, 5] ms)) == single ms)
  where
    ms = map tenths (a : take 2 more)

-- ---- the worst mark

-- A mark that must not be struck out before the given one: its share is
-- higher, or it is the same and the weight is not smaller.
notWorse :: (Integer, Integer) -> (Integer, Integer) -> (Integer, Integer)
notWorse (share, weight) (d, v)
  | more == 0 = (share, weight + abs v)
  | otherwise = (share + more, 1 + abs v)
  where
    more = d `mod` 401

-- At least three of these pairs; if there are fewer, some are added.
threeOrMore :: [(Integer, Integer)] -> [(Integer, Integer)]
threeOrMore ps = take (max 3 (length ps)) (ps ++ [(0, 2), (400, 1), (0, 1)])

-- With four or more counted marks the result is that of all the marks except
-- one. That one has the lowest share of the full points, not the fewest points;
-- among equal shares it is the one with the smallest weight.
-- Only one mark is struck out, however many there are, and it is struck out
-- wherever it is, even as the first or the last.
p_worstStruck :: (Integer, Integer) -> Integer -> [(Integer, Integer)] -> Say
p_worstStruck (a, b) place more = is (alone (map (column 1) front ++ column 10 worst : map (column 1) back) == single others)
  where
    worst = (a `mod` 600, 1 + abs b)
    others = map (notWorse worst) (threeOrMore more)
    (front, back) = splitAt (fromInteger (place `mod` (1 + toInteger (length others)))) others

-- The same columns in another order: each number picks the next one from those
-- that are left, and what is left at the end keeps its order.
shuffled :: [Integer] -> [((Integer, Integer), String)] -> [((Integer, Integer), String)]
shuffled _ [] = []
shuffled [] cs = cs
shuffled (n : ns) (c : cs) = take 1 (drop k (c : cs)) ++ shuffled ns (take k (c : cs) ++ drop (k + 1) (c : cs))
  where
    k = fromInteger (n `mod` toInteger (length (c : cs)))

-- If I put the tests in another order, together with their weights and all
-- marks, the report for a pupil without a bad mark stays the same, whether or
-- not there are excused marks and left out tests among them.
-- With `filled` there are at least four counted marks, so that one is struck
-- out.
p_anyOrder :: Bool -> [Integer] -> [((Integer, Integer), Integer)] -> Say
p_anyOrder filled order rows = is (alone (shuffled order cs) == alone cs)
  where
    cs = map goodColumn rows ++ (if filled then fourCounted else [])

-- ---- what is not counted

-- Chosen so that most tests are not left out.
raised :: (Integer, Integer) -> (Integer, Integer)
raised (full, weight) = (full + 3, weight + 3)

inPlace :: (Integer, Integer) -> (Integer, Integer)
inPlace t = if leftOut t then (10, 1) else t

-- A test, occasionally one that is left out, and a mark in it that is not bad.
goodColumn :: ((Integer, Integer), Integer) -> ((Integer, Integer), String)
goodColumn (test, h) = (raised test, if h >= 0 then halves h else if even h then "a" else "e")

counted :: ((Integer, Integer), String) -> Bool
counted (test, m) = not (leftOut test) && m /= "e"

fourCounted :: [((Integer, Integer), String)]
fourCounted = [((20, 1), "17"), ((10, 3), "4.5"), ((50, 2), "41.5"), ((5, 1), "2")]

-- Excused marks, tests that are left out, and tests at the end for which the
-- pupil has no mark make no difference: without these columns the report is the
-- same.
-- So they do not change what is struck out either: with `filled` there are at
-- least four counted marks, and the worst of these is struck out, however many
-- others there are.
p_uncounted :: Bool -> [((Integer, Integer), Integer)] -> [(Integer, Integer)] -> Say
p_uncounted filled rows later = is (classReport (map fst cs ++ later) [("Ana", map snd cs)] == alone (filter counted cs))
  where
    cs = map goodColumn rows ++ (if filled then fourCounted else [])

-- One mark for each test, with "e" where the test is left out or there is no
-- mark.
excusing :: [(Integer, Integer)] -> [String] -> [String]
excusing [] _ = []
excusing (_ : ts) [] = "e" : excusing ts []
excusing (t : ts) (m : ms) = (if leftOut t then "e" else m) : excusing ts ms

-- A test that is left out, whatever is in its column, gives the same report as
-- a proper test in its place with "e" in it, and so does a mark missing at the
-- end.
-- Marks beyond the last test, even wrong ones, change nothing.
p_notCounted :: [(Integer, Integer)] -> [Integer] -> Say
p_notCounted ts hs = is (classReport tests [("Ana", marks)] == classReport (map inPlace tests) [("Ana", excusing tests marks)])
  where
    tests = map raised ts
    marks = map mark hs

unmarked :: String -> (Integer, Integer) -> String
unmarked s t = if leftOut t then s else "e"

-- A pupil with "e" in each test that counts gets "no marks", whatever text is
-- in the columns of the left out tests, and then the class has no average.
p_noMarks :: [(Integer, Integer)] -> String -> Say
p_noMarks ts s = is (classReport ts [("Eli", map (unmarked s) ts)] == ["Eli: no marks", "Class: none"])

-- ---- the class

-- Half points from 0 to the full points.
got :: Integer -> Integer -> Integer
got full h = h `mod` (2 * full + 1)

-- Up to two excuses.
excuses :: Integer -> [String]
excuses i = replicate (fromInteger (i `mod` 3)) "e"

-- A pupil with the same mark in one to four of the tests, or one without a
-- result.
pupil :: Integer -> (Integer, Maybe Integer) -> (String, [String])
pupil full (i, Just h) = ("Cy", excuses i ++ replicate (fromInteger (1 + (i `div` 3) `mod` 4)) (halves (got full h)))
pupil _ (i, Nothing) = ("Cy", if even i then excuses i else ["8,5"])

results :: [(Integer, Maybe Integer)] -> Integer
results [] = 0
results ((_, Just _) : ps) = 1 + results ps
results ((_, Nothing) : ps) = results ps

allGot :: Integer -> [(Integer, Maybe Integer)] -> Integer
allGot _ [] = 0
allGot full ((_, Just h) : ps) = got full h + allGot full ps
allGot full ((_, Nothing) : ps) = allGot full ps

-- The class line is the plain average of the results before they are
-- rounded. It is the same as for one pupil who has the points of all the others
-- together, in a test with as many times the full points as there are pupils
-- with a result.
-- Every pupil with a result counts once in it, whether one, two, three or four
-- marks were counted for this pupil, and whatever weights those tests have.
-- Pupils with "no marks" or "check mark" do not count in it, and without any
-- result it is "Class: none".
p_classAverage :: Integer -> [(Integer, Maybe Integer)] -> Say
p_classAverage f ps = is (lastLine (classReport (map (\w -> (full, w)) [1, 3, 2, 5, 1, 4]) (map (pupil full) ps)) == expected)
  where
    full = 1 + abs f
    n = results ps
    together = alone [((n * full, 1), halves (allGot full ps))]
    expected = if n == 0 then "Class: none" else lastLine together

-- One to three marks of a pupil, in tests of these weights.
marksOf :: [Integer] -> (Integer, [Integer]) -> [(Integer, Integer)]
marksOf ws (a, as) = zipWith (\w b -> (100 * (b `mod` 13), w)) ws (a : as)

-- For each pupil a single mark, in a test that only this pupil took: the
-- first pupil in the first test, the second in the second, and so on.
oneEach :: [String] -> [[(Integer, Integer)]] -> [(String, [String])]
oneEach _ [] = []
oneEach es (ms : mss) = ("Cy", es ++ [digits (weighted ms)]) : oneEach ("e" : es) mss

-- Even if the marks of a pupil differ, only the exact result counts for the
-- class line: it is the same if each pupil has, instead of one to three marks,
-- a single mark whose share is their weighted average.
p_classOfResults :: Integer -> Integer -> Integer -> [(Integer, [Integer])] -> Say
p_classOfResults u v w ps = is (lastLine (classReport (map (\n -> (1000, n)) ws) (map several pupils)) == lastLine (classReport (map (\ms -> (1000 * weights ms, 1)) pupils) (oneEach [] pupils)))
  where
    ws = [1 + abs u, 1 + abs v, 1 + abs w]
    pupils = map (marksOf ws) ps
    several ms = ("Cy", map (\m -> snd (column 1 m)) ms)

-- ---- the lines

proper :: (Integer, Integer) -> (Integer, Integer)
proper (full, weight) = (1 + abs full, 1 + abs weight)

written :: (String, [Integer]) -> (String, [String])
written (name, hs) = (name, map mark hs)

-- What Unicode calls white space: everything at which `words` splits, and the
-- line ends U+0085, U+2028 and U+2029, at which it does not.
blank :: Char -> Bool
blank c = null (words [c]) || elem c "\133\8232\8233"

-- This text, and the text without the first of its leading blanks, without
-- the first two, and so on up to all of them.
fewerBlanks :: String -> [String]
fewerBlanks [] = [""]
fewerBlanks (c : cs) = (c : cs) : (if blank c then fewerBlanks cs else [])

-- The ways in which a name may be printed: as it is, or without some blanks at
-- its beginning or end; and if it consists only of blanks, also as "(no name)".
printed :: String -> [String]
printed name = [reverse back | front <- fewerBlanks name, back <- fewerBlanks (reverse front)] ++ (if all blank name then ["(no name)"] else [])

-- The line that Ana gets for the same marks, with this name instead of hers,
-- in each way in which the name may be printed.
linesFor :: [(Integer, Integer)] -> (String, [String]) -> [String]
linesFor tests (name, ms) =
  map (++ drop 3 (firstLine (classReport tests [("Ana", ms)]))) (printed name)

-- One of these lines for each pupil, in the same order, and then exactly one
-- more line.
oneForEach :: [(Integer, Integer)] -> [(String, [String])] -> [String] -> Bool
oneForEach _ [] ls = length ls == 1
oneForEach _ _ [] = False
oneForEach tests (p : ps) (l : ls) = elem l (linesFor tests p) && oneForEach tests ps ls

-- There is one line for each pupil, in my order, with the name as I wrote it,
-- and then the one line for the class.
-- Only blanks before and after a name may be missing, and a name that is empty
-- or consists only of blanks may be printed as "(no name)": such names are
-- mistakes in my list, and the place of the line still tells me whose it is.
-- What else a pupil's line says depends on the tests and on the marks of this
-- pupil, not on the other pupils or on the name.
p_inOrder :: [(Integer, Integer)] -> [(String, [Integer])] -> Say
p_inOrder ts ps = is (oneForEach tests pupils (classReport tests pupils))
  where
    tests = map proper ts
    pupils = map written ps
