-- | The list of the tests, with the time and the version of Prattle at which
-- each last passed and last failed. Pure; "Main" reads and writes the files.
--
-- A table is a text with a line for each test. The fields of a line are
-- separated by tabs: the name; the last pass; the last failure; the reason why
-- the test is expected to fail, or the condition under which it passes, if
-- there is one; and the words of the last failure, if they are not the same as
-- the reason.
--
-- A pass or a failure is given by a time in UTC and a version, as @2030-01-02
-- 03:04:05 abc1234@; or by @-@, for never; or by @*@, for the last run that had
-- all tests of the table, whose time and version are in the first line. So a
-- run with the same results as the run before it changes one line. A later run
-- of all may have skipped what had not changed: the first line then has the
-- time of that run too, and a @*@ means that it found nothing else there.
module Ledger (Name, Stamp, Verdict (..), inWords, Entry (..), Table (..), empty, table, text, ofRun, entered, joined, noted, marked, passes, expected, unexpected, worst, asForeseen, wrong, better, under, strays, summary) where

import Data.List (dropWhileEnd, inits, intercalate, isInfixOf, isPrefixOf, sort, stripPrefix, tails)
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

-- | With the last run that had all of its tests, and a later one that had all
-- except those that were skipped.
data Table = Table { whole, partly :: Stamp, entries :: Map Name Entry } deriving (Eq, Show)

empty :: Table
empty = Table "" "" Map.empty

fields :: String -> [String]
fields s = case break (== '\t') s of
  (a, _ : rest) -> a : fields rest
  (a, []) -> [a]

header, but :: String
header = "# * is the last run of all these tests: "
but = "; a later run, which skipped what had not changed, had the same results: "

table :: String -> Either String Table
table s = mapM entry [l | l <- lines s, take 1 l /= "#", l /= ""] >>= \es -> let ns = sort (map fst es) in
  case [a | (a, b) <- zip ns (drop 1 ns), a == b] of n : _ -> Left ("two lines for " ++ n); [] -> Right (Table w w' (Map.fromList es))
 where
  (w, w') = case lines s of
    l : _ | Just t <- stripPrefix header l -> case [(a, r) | (a, b) <- zip (inits t) (tails t), Just r <- [stripPrefix but b]] of (a, r) : _ -> (given a, r); [] -> (given t, "")
    _ -> ("", "")
  entry l = case fields l of
    n : p : f : more | n /= "", length more < 3, x <- concat (take 1 more), s' <- concat (drop 1 more), e <- Entry (given p) (given f) x s' -> Right (n, if s' == "" && failed e /= "" && not (passes e) then e { said = x } else e)
    _ -> Left ("not a line of a table: " ++ l)
  given = \case "-" -> ""; "*" -> w; t -> t

text :: Table -> String
text (Table w w' es) = unlines ((header ++ shown "" w ++ (if w' == "" then "" else but ++ w')) : "# test\tlast passed\tlast failed\twhy it is expected to fail, or the condition under which it passes\twhat the last failure said, if different" : map line (Map.toList es))
 where
  line (n, e@(Entry p f x s)) = dropWhileEnd (== '\t') (intercalate "\t" [n, shown w p, shown w f, x, if s == x && not (passes e) then "" else s])
  shown star t = if t == "" then "-" else if t == star then "*" else t

-- | One run as a table. If a test has two verdicts, a failure counts. The words
-- are cut to what fits on a line.
ofRun :: Stamp -> Bool -> [(Name, Verdict)] -> Table
ofRun t full vs = Table (if full then t else "") "" (Map.fromListWith (\a b -> if failed a /= "" then a else b) [(n, entry v) | (n, v) <- vs])
 where
  entry = \case
    Passed -> Entry t "" "" ""
    PassedIf s -> Entry t "" (cut s) ""
    Foreseen x s -> Entry "" t "" (cut (known ++ x ++ "; " ++ s))
    -- otherwise its own words would excuse it
    Failed s -> Entry "" t "" (let w = cut s in if known `isPrefixOf` w then cut ("it says " ++ w) else w)

-- | The table after a run, some of whose tests may have been skipped: the
-- argument @left@ has the times at which these ran. If the result of a
-- skipped test is the same as before, its line stays. In a run of all tests
-- in which any was skipped, this holds too for the results from the last run
-- of all before it, since the new run did not check what the skipped tests
-- would give now.
entered :: Stamp -> Map Name Stamp -> Bool -> [(Name, Verdict)] -> Table -> Table
entered t left full vs old = if part then new { partly = t } else new
 where
  part = full && whole old /= "" && any ((`Map.member` left) . fst) vs
  new = (old `joined` (ofRun t (full && not part) []) ) `joined` Table "" "" (Map.fromListWith (\a b -> if failed a /= "" then a else b) (concat [Map.toList (entries (ofRun (at n v) False [(n, v)])) | (n, v) <- vs]))
  at n v = case Map.lookup n (entries old) of
    Just e | s <- max (passed e) (failed e), [(_, now)] <- Map.toList (entries (ofRun s False [(n, v)])), s /= "", passes e == passes now, if passes e then mark e == mark now else said e == said now, Map.member n left || part && s == whole old -> s
    _ -> Map.findWithDefault t n left

-- | The first line of the words, as far as it fits on a line of the table; the
-- kinds of a refusal, which are in front in braces, are all kept, since a
-- mark is given for these.
cut :: String -> String
cut s = case unwords (words (takeWhile (/= '\n') s)) of
  '{' : r | (kinds, '}' : more) <- break (== '}') r -> '{' : kinds ++ '}' : take 100 more
  w -> take 100 w

-- | For each test the later pass and the later failure, in whichever order the
-- tables are given: those of two branches, or a list and a run.
joined :: Table -> Table -> Table
joined (Table v v' a) (Table w w' b) = Table u (if max v' w' > u then max v' w' else "") (Map.unionWith both a b)
 where
  u = max v w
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

-- | Words of a failure for which no mark counts: a function has another value
-- here than in GHC, which is what the kind @loop@ checks for, and may have
-- been marked while it was refused; a failure differs from the one in
-- @tests/expected.tsv@; or the scripts of the loop died, which says nothing
-- about the function.
worst :: String -> Bool
worst w = any (`isPrefixOf` cut w) ["different", "refused: the loop:"]

-- | Another value too, but one that GHC may give as well: a line in
-- @tests/expected.tsv@ excuses it, and a mark in a table does not.
byLine :: String -> Bool
byLine = ("GHC need not give the value of the machine" `isPrefixOf`)

-- | A failure is not an expected one if some part of it has none of the WORDS
-- in its line in @tests/expected.tsv@. The first argument splits the failure
-- into parts; without WORDS any failure is meant.
asForeseen :: (String -> [String]) -> [String] -> Verdict -> Verdict
asForeseen apart ws v = case v of
  Failed w | not (null ws || other `isPrefixOf` w), p : _ <- [p | p <- apart w, not (any (`isInfixOf` p) ws)] -> Failed (other ++ "`" ++ intercalate "` or `" ws ++ "`: " ++ p ++ concat ["; all of it: " ++ w | p /= w])
  _ -> v
 where other = "different from the failure in tests/expected.tsv, which has "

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
 where one n e = if not (worst (said e) || byLine (said e)) && (unexpected e && (named n || meant n && passed e == "") || named n && expected e && said e /= "") then e { mark = if said e == "" then "no reason was given" else said e } else e

-- | What makes a run red: each failure that is not expected, by
-- @tests/expected.tsv@, the table before the run and the results of the
-- run. The table after the run is not enough, since another run, whose times
-- are later, may have passed the same test. The first argument tells from the
-- words of both whether a failure is of another kind than the one that was
-- marked: then the mark does not count.
wrong :: (String -> String -> Bool) -> Map Name String -> Table -> [(Name, Verdict)] -> [String]
wrong other given old vs = [n ++ (if before == "" then ": fails, and is not expected to: " else ": lost, it passed at " ++ before ++ "; now ") ++ cut w
  | (n, Failed w) <- vs, let { e = Map.lookup n (entries old); before = maybe "" passed e }
  , worst w || Map.notMember n given && maybe True (\x -> passes x || mark x == "" || other (mark x) (cut w)) e]

-- | What was expected to fail, by @tests/expected.tsv@ or by the table before
-- the run, and now passes.
better :: Map Name String -> Table -> [(Name, Verdict)] -> [String]
better given old vs = concat [maybe [n ++ ": passes, and was expected to fail: " ++ (if mark e == "" then said e else mark e) | Just e <- [Map.lookup n (entries old)], expected e]
  (\w -> [n ++ ": passes, so its line in tests/expected.tsv can go: " ++ w]) (Map.lookup n given) | (n, v) <- vs, v < Foreseen "" ""]

-- | What passes under a condition, and passed before without one or under
-- another one: it is not a failure, but it should be reported.
under :: Table -> [(Name, Verdict)] -> [String]
under old vs = [n ++ ": passes " ++ (if not (passes e) then "again, but only under a condition" else if mark e == "" then "only under a condition, and did without" else "under another condition than before, " ++ mark e) ++ ": " ++ cut w
  | (n, PassedIf w) <- vs, Just e <- [Map.lookup n (entries old)], passed e /= "", not (passes e) || mark e /= cut w]

-- | The table without the marks of tests that now fail for another reason than
-- the marked one, by the words of both, as in 'wrong'. The given names have
-- their reason elsewhere.
strays :: (String -> String -> Bool) -> Map Name String -> Table -> Table
strays other given t = t { entries = Map.mapWithKey (\n e -> if expected e && mark e /= "" && Map.notMember n given && other (mark e) (said e) then e { mark = "" } else e) (entries t) }

-- | The state of a table, on one line.
summary :: Table -> String
summary t = show (length (filter passes es)) ++ " of " ++ show (length es) ++ " pass, " ++ concat [show n ++ " of them under a condition, " | n <- [length [() | e <- es, passes e, mark e /= ""]], n > 0] ++ show (length (filter expected es)) ++ " are expected to fail, "
  ++ show (length (filter unexpected es)) ++ " fail otherwise; the last run of all tests: " ++ (if whole t == "" then "none" else whole t) ++ (if partly t == "" then "" else ", and at " ++ partly t ++ " except for what had not changed")
 where es = Map.elems (entries t)
