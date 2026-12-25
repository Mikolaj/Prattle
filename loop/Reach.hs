-- | Finds the cases of the printer of Core in its source and plants a marker in
-- each: the printed Core then shows which cases produced it. These are pure
-- functions from text to text; ReachTool.hs reads and writes the files, and
-- reach.py runs GHC and AnTT.
--
-- A case is an alternative or a guard at the outermost level of one of the
-- functions in 'printing' whose right side returns text: a right side that
-- refuses, or that is `Nothing`, does not count. The marker of case 7 is
-- the comment @{-\@7-}@ before what the case printed, an atom or a group in
-- parentheses.
module Reach (marked, markers, without, names, rows, cuts) where

import Data.Char (isDigit, isSpace)
import Data.List (dropWhileEnd, isInfixOf, isPrefixOf, stripPrefix)

-- | The functions of PrintCore.hs that print an expression or a part of one.
printing :: [String]
printing = ["expr", "signed", "inside", "atType", "alt", "global", "strictly"]

-- | The source with a marker in each case, and the cases: number, function,
-- left side.
marked :: String -> (String, [(Int, String, String)])
marked text = (unlines (concatMap fst done ++ helper), concatMap snd done)
 where
  done = go 1 "" (lines text)
  go _ _ [] = []
  go n f (l : ls) = case edit f' l of
    Just parts -> (([joined n parts], [(n + i, f', trim lhs) | (i, (lhs, _)) <- zip [0 ..] (init' parts)]) :) (go (n + length (init' parts)) f' ls)
    Nothing -> ([l], []) : go n f' ls
   where f' = if startsTop l then takeWhile (not . isSpace) l else f
  init' ps = [p | p@(_, mark) <- ps, mark]
  joined n ps = concat (zipWith (\k (s, mark) -> s ++ if mark then " mark " ++ show k ++ " $" else "") (numbers n ps) ps)
  numbers n ps = scanl (\k (_, mark) -> if mark then k + 1 else k) n ps

-- | Added at the end of the marked source.
helper :: [String]
helper =
  [ "", "class Marked a where mark :: Int -> a -> a"
  , "instance {-# OVERLAPPING #-} Marked String where mark n s = \"{-@\" ++ show n ++ \"-} \" ++ s"
  , "instance {-# OVERLAPPING #-} Marked [String] where mark n s = init s ++ [mark n (last s)]"
  , "instance Marked a => Marked (Maybe a) where mark n = fmap (mark n)" ]

startsTop :: String -> Bool
startsTop l = case l of c : _ -> not (isSpace c) && c `notElem` "-{}"; [] -> False

-- | A line of the function in pieces, each with whether a marker follows it;
-- nothing if the line is not a case.
edit :: String -> String -> Maybe [(String, Bool)]
edit f l
  | f `notElem` printing || "--" `isPrefixOf` body || isSignature = Nothing
  | f == "signed" = case (cut " then" l, cut " else" l) of
      (Just (a, b), Just _) | Just (c, d) <- cut " else" b -> Just [(a ++ " then", True), (c ++ " else", True), (d, False)]
      _ -> Nothing
  | Just (a, b) <- cut " ->" l = to (a ++ " ->") b
  | take 1 body == "|" || "go " `isPrefixOf` body, Just (a, b) <- cut " =" l = to (a ++ " =") b
  | otherwise = Nothing
 where
  body = dropWhile isSpace l
  isSignature = maybe False (const True) (cut " ::" l)
  to a b = if any (`isPrefixOf` dropWhile isSpace b) ["refuse", "Nothing", "False", "True"] then Nothing else Just [(a, True), (b, False)]

-- | The line before and after the first occurrence of this symbol that is
-- outside all brackets and strings.
cut :: String -> String -> Maybe (String, String)
cut sign = go (0 :: Int) ""
 where
  go _ _ [] = Nothing
  go d seen s@(c : cs)
    | d == 0, Just rest <- stripPrefix sign s, all (`elem` " ") (take 1 rest) = Just (reverse seen, rest)
    | c == '"' = let (a, b) = quoted cs in go d (reverse a ++ '"' : seen) b
    | c == '\'', x : '\'' : more <- cs = go d ('\'' : x : c : seen) more
    | otherwise = go (d + (if c `elem` "([" then 1 else if c `elem` ")]" then -1 else 0)) (c : seen) cs
  quoted s = case s of
    '\\' : x : more -> let (a, b) = quoted more in ('\\' : x : a, b)
    '"' : more -> ("\"", more)
    x : more -> let (a, b) = quoted more in (x : a, b)
    [] -> ("", "")

-- | The numbers of the markers in a text, in order of occurrence.
markers :: String -> [Int]
markers s = case s of
  '{' : '-' : '@' : more | (n@(_ : _), '-' : '}' : rest) <- span isDigit more -> read n : markers rest
  _ : more -> markers more
  [] -> []

-- | A program (Program.antt) in which the output of a marked case is replaced
-- by something without a value (a number by another number, and what throws
-- by a constructor), or in which a definition is.
without :: Either Int String -> String -> String
without (Right name) text = unlines [if ("program " ++ name ++ " = ") `isPrefixOf` l then "program " ++ name ++ " = raise" else l | l <- lines text]
without (Left n) text = go text
 where
  sign = "{-@" ++ show n ++ "-} "
  go s | Just rest <- stripPrefix sign s = let g = group rest; old = clean g in (if any (`isPrefixOf` old) ["(pos", "(negsuc"] then "(pos 77)" else if old `begins` "raise" then "(con 77)" else "raise") ++ go (drop (length g) rest)
  go (c : cs) = c : go cs
  go [] = []
  clean s = case s of '{' : '-' : _ -> clean (dropWhile isSpace (behind s)); _ -> s
  begins s t = t `isPrefixOf` s
  behind s = case s of '-' : '}' : rest -> rest; _ : rest -> behind rest; [] -> []
  -- one atom or one group in parentheses, with the comments before it
  group s = case s of
    '{' : '-' : _ -> let rest = behind s; k = length s - length rest in take k s ++ takeWhile isSpace rest ++ group (dropWhile isSpace rest)
    '(' : more -> '(' : inside 1 more
    _ -> takeWhile (\c -> not (isSpace c) && c `notElem` "()") s
  inside :: Int -> String -> String
  inside 0 _ = ""
  inside d s = case s of c : cs -> c : inside (if c == '(' then d + 1 else if c == ')' then d - 1 else d) cs; [] -> ""

-- | The definitions of a program.
names :: String -> [String]
names text = [takeWhile (/= ' ') rest | l <- lines text, Just rest <- [stripPrefix "program " l], " = " `isInfixOf` rest]

-- | The rows of primitives.rows: scheme and operations. For the cuts: their
-- names as in a Program.antt.
rows :: String -> [(String, [String])]
rows text = [(trim a, map ("Prim`" ++) (words b)) | l <- lines text, take 2 l /= "--", (a, '|' : more) <- [break (== '|') l], b <- [takeWhile (/= '|') more]]

cuts :: String -> [String]
cuts text = [spelled (takeWhile (/= ' ') l) | '`' : l <- lines text]
 where
  spelled n = let (m, x) = break (== ':') n in map (\c -> if c == '.' then '_' else c) (maybe m id (stripPrefix "GHC.Internal." m)) ++ "`" ++ drop 1 x

trim :: String -> String
trim = dropWhileEnd isSpace . dropWhile isSpace
