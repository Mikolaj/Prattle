-- | Counts the reasons for which the functions of a survey are refused: reads
-- the facts of survey.py, one line for each function, and prints tables in
-- Markdown.
--
-- A line has these fields, separated by tabs: program, function, its kind, its
-- own reasons, the reasons of the functions below it, what it reaches. A reason
-- is @STEP|GROUP|DETAIL@; reasons are in the order in which the kit meets them,
-- separated by @; @.
module Main (main) where

import Data.List (intercalate, sortOn)
import qualified Data.Map.Strict as Map
import Data.Ord (Down (..))
import qualified Data.Set as Set

main :: IO ()
main = interact tables

type Reason = (String, String, String)

data Fact = Fact { program :: String, kind :: String, own :: [Reason], below :: [Reason], reached :: [(String, String)] }

-- | The parts of a text between the occurrences of @by@.
splitOn :: String -> String -> [String]
splitOn by = go ""
 where
  go part s | take (length by) s == by = reverse part : go "" (drop (length by) s)
  go part (c : s) = go (c : part) s
  go part "" = [reverse part]

fact :: String -> [Fact]
fact line = case splitOn "\t" line of
  [p, _, k, a, b, r] -> [Fact p k (reasons a) (reasons b) [ (x, drop 1 y) | s <- splitOn "; " r, (x, y@(_ : _)) <- [bar s] ]]
  _ -> []
 where
  reasons s = [ (x, y, drop 1 z) | part <- splitOn "; " s, (x, _ : rest) <- [bar part], (y, z@(_ : _)) <- [bar rest] ]
  -- the last part may contain a bar itself, as `$c<|>` does
  bar = break (== '|')

group, detail :: Reason -> String
group (_, g, _) = g
detail (_, _, d) = d

hands :: String
hands = "library loop without a hand file"

-- | How many facts there are for each key, the most frequent first, and in how
-- many programs.
count :: Ord a => [(a, Fact)] -> [(a, Int, Int)]
count xs = sortOn (\(_, n, _) -> Down n) [ (k, length fs, Set.size (Set.fromList (map program fs))) | (k, fs) <- Map.toList (Map.fromListWith (++) [ (k, [f]) | (k, f) <- xs ]) ]

-- | The reasons for which a function is refused, both its own and those below
-- it, as groups.
inWay :: Fact -> Set.Set String
inWay f = Set.fromList (map group (own f ++ below f))

-- | The order in which to remove reasons. Each time it is the reason whose
-- removal leaves the most functions without any; if no removal frees a
-- function, it is the one that occurs in the most functions with the fewest
-- groups. Each comes with the number of functions that pass then.
order :: [Set.Set String] -> [(String, Int)]
order sets = case Map.toList weight of
  [] -> []
  ws -> let g = snd (maximum [ (w, g') | (g', w) <- ws ]); rest = map (Set.delete g) sets in (g, length (filter Set.null rest)) : order rest
 where weight = Map.fromListWith (\(a, b) (c, d) -> (a + c, b + d)) [ (g, (if Set.size s == 1 then 1 else 0 :: Int, 1 / 4 ^ Set.size s :: Double)) | s <- sets, g <- Set.toList s ]

tables :: String -> String
tables text = unlines $
  [ show n ++ " functions of " ++ show (Set.size (Set.fromList (map program facts))) ++ " programs, " ++ show (length (filter ((== "constant") . kind) facts)) ++ " of them constants. "
      ++ part passing ++ " pass; " ++ part byThemselves ++ " stop by themselves; " ++ part (filter (null . own) stopping) ++ " stop only because a function below them does."
  , "", show (length wholes) ++ " of " ++ show (Set.size (Set.fromList (map program facts))) ++ " programs pass completely, if the functions that need `IO` are left out; with how many functions each: "
      ++ intercalate ", " [ p ++ " " ++ show k | (p, k) <- wholes ] ++ "."
  , "", "**Table 1. The first reason of those that stop by themselves.**", ""
  , "| Reason | Found by | Functions | Programs | functions that have it only below them | anywhere in the way |", "|---|---|---|---|---|---|" ]
  ++ [ row [g, intercalate ", " (Set.toList (Set.fromList [ s | f <- facts, (s, g', _) : _ <- [own f], g' == g ])), show k, show ps, show (length [ () | f <- facts, null (own f), g `elem` map group (below f) ]), show (length (filter (Set.member g . inWay) facts))]
     | (g, k, ps) <- count [ (g, f) | f <- facts, (_, g, _) : _ <- [own f] ] ]
  ++ [ "", "**Table 2. How many more functions would pass if one reason went away,** and the order in which to take them.", ""
     , "| Reason | it alone | it alone, if all loops of the library had hand files |", "|---|---|---|" ]
  ++ [ row [g, show a, show b] | (g, a, b) <- sortOn (\(_, a, b) -> Down (a + b)) [ (g, alone id g, alone (Set.delete hands) g) | g <- groups ], a + b > 0 ]
  ++ [ "", "| In this order, each after those above it | Functions that pass then |", "|---|---|" ]
  ++ [ row [g, show k] | (g, k) <- order (map inWay facts) ]
  ++ [ "", "**Table 3. What the functions reach,** themselves or through functions below them.", "", "| Loop of the library | Functions | Programs |", "|---|---|---|" ]
  ++ top 40 "loop" ++ [ "", "| Class, as a constraint that stops | Functions | Programs |", "|---|---|---|" ] ++ top 25 "class"
  ++ [ "", "**Table 4. The details of the first reasons.**", "", "| Reason | Details, with how many functions |", "|---|---|" ]
  ++ [ row [g, intercalate ", " [ "`" ++ code d ++ "` " ++ show k | (d, k, _) <- take 14 (count [ (detail r, f) | f <- facts, r : _ <- [own f], group r == g ]) ]]
     | (g, _, _) <- count [ (g, f) | f <- facts, (_, g, _) : _ <- [own f] ] ]
 where
  facts = concatMap fact (lines text)
  n = length facts
  stopping = [ f | f <- facts, not (Set.null (inWay f)) ]
  passing = [ f | f <- facts, Set.null (inWay f) ]
  byThemselves = [ f | f <- facts, not (null (own f)) ]
  wholes = [ (p, length fs) | (p, fs) <- Map.toList (Map.fromListWith (++) [ (program f, [f]) | f <- facts, not (io f) ]), all (Set.null . inWay) fs ]
  io f = or [ g == "IO and state" && s `elem` ["type", "linker"] | (s, g, _) <- own f ++ below f ]
  part fs = show (length fs) ++ " (" ++ show (length fs * 100 `div` max 1 n) ++ "%)"
  groups = Set.toList (Set.unions (map inWay facts))
  alone change g = length [ () | s <- map inWay facts, change s /= Set.empty, Set.delete g (change s) == Set.empty ]
  top k what = [ row ["`" ++ code x ++ "`", show a, show b] | (x, a, b) <- take k (count [ (x, f) | f <- facts, x <- Set.toList (Set.fromList [ y | (w, y) <- reached f, w == what ]) ]) ]
  row cells = "| " ++ intercalate " | " cells ++ " |"
  code = concatMap (\c -> case c of '`' -> "."; '|' -> "\\|"; _ -> [c])
