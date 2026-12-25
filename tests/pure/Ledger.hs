-- | The list of our tests: when, and at which version of Prattle, each last
-- passed and last failed. This module is pure; "Main" reads and writes the
-- files.
--
-- A table is a text with a line for each test, whose fields are separated by
-- tabs: the name; the last pass; the last failure; why it is expected to fail,
-- or under which condition it passes, if either is so; and what was reported
-- for the last failure, if that is something else. A pass or a failure is a
-- time in UTC and a version, such as @2030-01-02 03:04:05 abc1234@; or @-@, for
-- never; or @*@, for the last run that had all tests of the table, whose time
-- and version are in the first line. So a run with the same results as the run
-- before it changes one line.
module Ledger (Name, Stamp, Verdict (..), inWords, Entry (..), Table (..), empty, table, text, ofRun, joined, noted, marked, passes, expected, unexpected, worst, wrong, better, summary) where

import Data.List (dropWhileEnd, intercalate, isPrefixOf, stripPrefix)
import Data.Map.Strict (Map)
import Data.Map.Strict qualified as Map

type Name = String

-- | A time and a version, where a later one compares as greater; the empty text
-- stands for never.
type Stamp = String

-- | The result of a test in one run, with some words for a failure. 'PassedIf'
-- is a proof that holds only under a condition that has not been proved;
-- 'Foreseen' is a failure for which the script gives the reason why it is
-- expected, in the first field. The greater one counts.
data Verdict = Passed | PassedIf String | Foreseen String String | Failed String deriving (Eq, Ord, Show)

-- | Changes the words.
inWords :: (String -> String) -> Verdict -> Verdict
inWords f = \case Passed -> Passed; PassedIf w -> PassedIf (f w); Foreseen x w -> Foreseen (f x) (f w); Failed w -> Failed (f w)

-- | @mark@: for a test that fails, why it is expected to; for one that passes,
-- its condition; or empty.
data Entry = Entry { passed, failed :: Stamp, mark, said :: String } deriving (Eq, Show)

-- | A table with the last run that had all of its tests.
data Table = Table { whole :: Stamp, entries :: Map Name Entry } deriving (Eq, Show)

empty :: Table
empty = Table "" Map.empty

fields :: String -> [String]
fields s = case break (== '\t') s of
  (a, _ : rest) -> a : fields rest
  (a, []) -> [a]

header :: String
header = "# * is the last run of all these tests: "

table :: String -> Either String Table
table s = Table w . Map.fromList <$> mapM entry [l | l <- lines s, take 1 l /= "#", l /= ""]
 where
  w = case lines s of l : _ | Just t <- stripPrefix header l -> given t; _ -> ""
  entry l = case fields l of
    n : p : f : more | n /= "", length more < 3, x <- concat (take 1 more), s' <- concat (drop 1 more), e <- Entry (given p) (given f) x s' -> Right (n, if s' == "" && failed e /= "" && not (passes e) then e { said = x } else e)
    _ -> Left ("not a line of a table: " ++ l)
  given = \case "-" -> ""; "*" -> w; t -> t

text :: Table -> String
text (Table w es) = unlines ((header ++ shown "" w) : "# test\tlast passed\tlast failed\twhy it is expected to fail, or the condition under which it passes\twhat the last failure said, if different" : map line (Map.toList es))
 where
  line (n, e@(Entry p f x s)) = dropWhileEnd (== '\t') (intercalate "\t" [n, shown w p, shown w f, x, if s == x && not (passes e) then "" else s])
  shown star t = if t == "" then "-" else if t == star then "*" else t

-- | One run as a table. If a test has two verdicts, a failure counts. The words
-- are cut to what fits on a line.
ofRun :: Stamp -> Bool -> [(Name, Verdict)] -> Table
ofRun t full vs = Table (if full then t else "") (Map.fromListWith (\a b -> if failed a /= "" then a else b) [(n, entry v) | (n, v) <- vs])
 where
  entry = \case
    Passed -> Entry t "" "" ""
    PassedIf s -> Entry t "" (cut s) ""
    Foreseen x s -> Entry "" t "" (cut (known ++ x ++ "; " ++ s))
    -- otherwise its own words would excuse it
    Failed s -> Entry "" t "" (let w = cut s in if known `isPrefixOf` w then cut ("it says " ++ w) else w)

-- | The first line of a message, cut to what fits in a line of the table.
cut :: String -> String
cut = take 100 . unwords . words . takeWhile (/= '\n')

-- | For each test the later pass and the later failure, in whichever order the
-- tables are given: those of two branches, or a list and a run.
joined :: Table -> Table -> Table
joined (Table v a) (Table w b) = Table (max v w) (Map.unionWith both a b)
 where
  both d e = Entry p f (maximum ("" : [mark x | x <- [d, e], passed x == p, passes x == (p > f)])) (among said failed f)
   where
    (p, f) = (max (passed d) (passed e), max (failed d) (failed e))
    -- the words belong to the later failure, a failure is expected until the
    -- test passes, and a condition belongs to the later pass
    among what of' t = maximum [what x | x <- [d, e], of' x == t]

-- | With the reasons from @tests/expected.tsv@ for the tests that fail. This is
-- for queries, and not for writing: these marks stay in their list, so that
-- they go away with their line.
noted :: Map Name String -> Table -> Table
noted given t = t { entries = Map.mapWithKey (\n e -> maybe e (\w -> if passes e || failed e == "" then e else e { mark = w }) (Map.lookup n given)) (entries t) }

-- | A pass and a failure at the same time count as a failure.
passes :: Entry -> Bool
passes e = passed e > failed e

-- | How the words of a failure begin if its script reports that it is expected.
known :: String
known = "expected: "

-- | Whether these are words of a failure that no mark excuses: a function has
-- another value here than in GHC, which is what the kind @loop@ looks for. It
-- may have been marked while it was refused.
worst :: String -> Bool
worst = isPrefixOf "different" . cut

-- | It fails, and this was expected.
expected :: Entry -> Bool
expected e = failed e /= "" && not (passes e) && not (unexpected e)

-- | It fails, and this was not expected.
unexpected :: Entry -> Bool
unexpected e = failed e /= "" && not (passes e) && (worst (said e) || mark e == "" && not (known `isPrefixOf` said e))

-- | Marks failures as expected, with the words of each as the reason: among
-- the selected tests those that never passed, and also those that are named
-- in full. So a test that passed once is not marked along with a thousand
-- others.
marked :: (Name -> Bool) -> (Name -> Bool) -> Table -> Table
marked meant named t = t { entries = Map.mapWithKey one (entries t) }
 where one n e = if unexpected e && not (worst (said e)) && (named n || meant n && passed e == "") then e { mark = if said e == "" then "no reason was given" else said e } else e

-- | What makes a run red, by @tests/expected.tsv@, the table before the run
-- and what the run found: each failure that is not expected. The table after
-- the run cannot show it, since another run, whose times are later, may have
-- passed the same test.
wrong :: Map Name String -> Table -> [(Name, Verdict)] -> [String]
wrong given old vs = [n ++ (if before == "" then ": fails, and is not expected to: " else ": lost, it passed at " ++ before ++ "; now ") ++ cut w
  | (n, Failed w) <- vs, let { e = Map.lookup n (entries old); before = maybe "" passed e }, worst w || Map.notMember n given && maybe True (\x -> passes x || mark x == "") e]

-- | What was expected to fail, by @tests/expected.tsv@ or by the table before
-- the run, and now passes.
better :: Map Name String -> Table -> [(Name, Verdict)] -> [String]
better given old vs = concat [maybe [n ++ ": passes, and was expected to fail: " ++ (if mark e == "" then said e else mark e) | Just e <- [Map.lookup n (entries old)], expected e]
  (\w -> [n ++ ": passes, so its line in tests/expected.tsv can go: " ++ w]) (Map.lookup n given) | (n, v) <- vs, v < Foreseen "" ""]

-- | The state of a table, on one line.
summary :: Table -> String
summary t = show (length (filter passes es)) ++ " of " ++ show (length es) ++ " pass, " ++ concat [show n ++ " of them under a condition, " | n <- [length [() | e <- es, passes e, mark e /= ""]], n > 0] ++ show (length (filter expected es)) ++ " are expected to fail, "
  ++ show (length (filter unexpected es)) ++ " fail otherwise; the last run of all tests: " ++ (if whole t == "" then "none" else whole t)
 where es = Map.elems (entries t)
