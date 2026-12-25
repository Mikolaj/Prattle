-- | The output of the scripts of the kit, as tests and verdicts. Pure; "Main"
-- runs the scripts.
module Output (Check (..), checks, pass, chosen, word, tier, foreseen, leftOut, placed, Row, rows) where

import Data.Char (isSpace)
import Data.List (sort, stripPrefix, tails)
import Ledger

-- | A test that is a shell command: its name, a pattern of @grep@ that its
-- output must match, and the command.
data Check = Check String String String deriving (Eq, Show)

-- | A list such as @checked/checks.list@: a line @NAME | PATTERN | COMMAND@ for
-- each test. A line without a pattern is refused, since it would let a silent
-- command pass; so is a name that occurs twice, since a table would keep only
-- one of them.
checks :: String -> Either String [Check]
checks s = mapM check [l | l <- lines s, take 1 l /= "#", any (not . isSpace) l] >>= \cs ->
  let ns = sort [n | Check n _ _ <- cs] in case [n | (n, m) <- zip ns (drop 1 ns), n == m] of n : _ -> Left ("two lines for " ++ n); [] -> Right cs
 where
  check l = case bar l of
    Just (n, r) | Just (w, c) <- bar r, all (any (not . isSpace)) [n, w, c] -> Right (Check n w c)
    _ -> Left ("not a line NAME | PATTERN | COMMAND: " ++ l)
  bar l = case l of
    ' ' : '|' : ' ' : r -> Just ("", r)
    c : r -> (\(a, b) -> (c : a, b)) <$> bar r
    "" -> Nothing

-- | The verdict of a test that passes, by its output: the words after
-- @CONDITIONAL: @ in a line are a condition without which the result does not
-- hold, and which has not been proved.
pass :: String -> Verdict
pass s = case [w | l <- lines s, t <- tails l, Just w <- [stripPrefix "CONDITIONAL: " t]] of w : _ -> PassedIf w; [] -> Passed

-- | Whether a word of the command line selects this test, KIND.NAME: it is the
-- test, or complete parts at its beginning, such as @loop@ or @loop.Board@
-- for @loop.Board.kindOf@.
chosen :: String -> String -> Bool
chosen w test = maybe False (\r -> take 1 r `elem` ["", ".", "-"]) (stripPrefix w test)

-- | The word by which the script of a shared run finds a test: the part before
-- the first dot of its name.
word :: Name -> String
word = takeWhile (/= '.')

-- | The words that a tier stands for, by @tests/tiers.list@: those of
-- its lines, @TIER WORD@, and of the tiers before it. The last tier is
-- everything, for which there is no word.
tier :: String -> String -> Maybe [String]
tier list w = case w of
  "smoke" -> Just (of' ["smoke"])
  "ci" -> Just (of' ["smoke", "ci"])
  "full" -> Just []
  -- not a tier, but all tests that need the full memory that checked/on allows
  -- by default
  "memory" -> Just (of' ["memory"])
  _ -> Nothing
 where of' ts = [drop 1 name | l <- lines list, (t, name) <- [break (== ' ') l], t `elem` ts]

-- | The failures that are expected, by @tests/expected.tsv@: a line @TEST GHC
-- REASON@ for each, with tabs between, where GHC is a version or @*@ for all.
foreseen :: String -> Either String [(String, String, String)]
foreseen s = mapM (\l -> case tabs l of [n, g, w] | all (any (not . isSpace)) [n, g, w] -> Right (n, g, w); _ -> Left ("not a line TEST GHC REASON: " ++ l)) [l | l <- lines s, take 1 l /= "#"] >>= \es ->
  case [n | (i, (n, g, _)) <- zip [0 :: Int ..] es, (j, (m, h, _)) <- zip [0 ..] es, i < j, n == m, g == h || "*" `elem` [g, h]] of n : _ -> Left ("two lines for " ++ n); [] -> Right es

-- | What is wrong with the list of the tests that were tried and are not in the
-- suite: a line @TEST WHERE REASON MORE@ for each, separated by tabs.
leftOut :: String -> [String]
leftOut s = [l | l <- ls, length (tabs l) /= 4 || any (all isSpace) (tabs l)] ++ [n | (n, m) <- zip names (drop 1 names), n == m]
 where
  ls = [l | l <- lines s, take 1 l /= "#"]
  names = sort (map (concat . take 1 . tabs) ls)

-- | A text with these folders replaced by words, where the first one that
-- matches counts: what goes into a table names no folder of this machine.
placed :: [(FilePath, String)] -> String -> String
placed places s = case [w ++ placed places r | (d, w) <- places, length d > 1, Just r <- [stripPrefix d s]] of
  t : _ -> t
  [] -> case s of c : r -> c : placed places r; "" -> ""

type Row = (String, Name, Verdict)  -- ^ with the kind

-- | The verdicts in the output of a shared run, by the name of the run; the run
-- over nofib reports in the common form whether GHC takes its programs. A
-- new script prints its verdicts in the common form, a line @KIND NAME
-- passed|failed WHY@ separated by tabs.
-- The text after a pass counts where 'pass' finds a condition in it. A failure
-- may have a fifth field @expected: REASON@. The word @none@ instead of
-- @failed@ is a test that met a limit.
rows :: String -> String -> [Row]
rows run s = case run of
  "loop" -> loop "" (lines s)
  "nofib" -> common ++ [("nofib", p ++ "." ++ f, if why == "" then Passed else Failed why) | l <- lines s, p : f : _ : own : under : _ <- [tabs l], let why = own ++ (if own /= "" && under /= "" then "; " else "") ++ under]
  _ -> common
 where
  common = [(k, n, verdict v (concat (take 1 why)) (concat (drop 1 why))) | l <- lines s, k : n : v : why <- [tabs l], v `elem` ["passed", "failed", "none"]]
  verdict v why more = case v of
    "passed" -> pass why
    _ | Just x <- stripPrefix "expected: " more -> Foreseen x words'
      | otherwise -> Failed words'
     where words' = if v == "none" then "no answer: " ++ why else why

-- | The output of the standing test: a line for a file, and below it one for
-- each function, up to an empty line. A reason may continue over several
-- lines.
loop :: String -> [String] -> [Row]
loop _ [] = []
loop file (l : ls) = case l of
  "" -> loop "" ls
  ' ' : ' ' : r | file /= "", Just (n, v) <- colon r, ' ' `notElem` n, w <- takeWhile (/= ':') v, w `elem` ["closed", "weaker", "different", "refused"] ->
    ("loop", file ++ "." ++ n, if w == "closed" then Passed else Failed v) : loop file ls
  _ | (f, ' ' : ' ' : '[' : _) <- break (== ' ') l, Just b <- stripPrefix "sh." (reverse f) -> loop (reverse (takeWhile (/= '/') b)) ls
  _ -> loop file ls

-- | The text before the first colon that is followed by a blank, and the text
-- after them.
colon :: String -> Maybe (String, String)
colon s = case s of
  ':' : ' ' : r -> Just ("", r)
  c : r -> (\(a, b) -> (c : a, b)) <$> colon r
  "" -> Nothing

tabs :: String -> [String]
tabs s = case break (== '\t') s of
  (a, _ : r) -> a : tabs r
  (a, []) -> [a]
