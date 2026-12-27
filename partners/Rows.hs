{-# LANGUAGE GHC2024, OverloadedRecordDot #-}
-- | The table of partners as text: its blocks, the module for each row, and the
-- report. These are total functions from text to text; `RowsTool.hs` reads
-- and writes the files.
module Rows (Row (..), rowsOf, field, fieldsOf, moduleOf, inlineOf, says, verdict, reportOf) where

import Data.Char (isSpace)
import Data.List (dropWhileEnd, isInfixOf, isPrefixOf, stripPrefix, tails)
import Data.Maybe (fromMaybe, listToMaybe, mapMaybe)

data Row = Row { name :: String, fields :: [(String, String)], code :: [String] }

rowsOf :: String -> [Row]
rowsOf = go . filter (not . ("--" `isPrefixOf`)) . lines
  where
    go ls = case dropWhile (not . ("row " `isPrefixOf`)) ls of
      [] -> []
      l : rest -> let (b, more) = break ("row " `isPrefixOf`) rest
                      (fs, c) = break (== "code") b
                  in Row (drop 4 l) [(w, dropWhile isSpace v) | f <- fs, let (w, v) = break isSpace f, not (null w)] (map (drop 2) (dropWhileEnd null (drop 1 c))) : go more

fieldsOf :: String -> Row -> [String]
fieldsOf f r = [v | (w, v) <- r.fields, w == f]

field :: String -> Row -> String
field f = unwords . fieldsOf f

-- | The comparison of a row, over the module `R` that antt2hs.py printed for
-- it.
moduleOf :: Row -> String
moduleOf r = unlines $ ["module Main where", "import Alike", "import qualified Tries as T", "import R", "import Say"] ++ ["import " ++ i | i <- fieldsOf "import" r] ++ ["main :: IO ()", "main = runRow row"] ++ r.code

-- | Whether one contract of this function in this text contains all these
-- quotes. A name may occur there more than once, for example in a macro for
-- each width, or for another type. `ghost NAME` is a member of an impl that
-- gives the contract of a trait's function, such as `next_gives` for `next`,
-- up to its semicolon.
says :: String -> [String] -> String -> Bool
says fn quotes text = not (null quotes) && any (\c -> all ((`isInfixOf` c) . squeeze) quotes) (map squeeze contracts)
  where
    contracts
      | Just g <- stripPrefix "ghost " fn = [takeWhile (/= ';') rest | t <- tails text, Just rest <- [stripPrefix ("ghost " ++ g ++ " =") t]]
      | otherwise = [contract t | t <- tails text, Just rest <- [stripPrefix ("fn " ++ fn) t], take 1 rest `elem` ["(", "<"]]
    contract t = take 1 t ++ upTo (drop 1 t)
    -- up to the body, which is a line with only its brace, or up to the next
    -- function
    upTo s = case s of [] -> []; '\n' : rest | ends (words (takeWhile (/= '\n') rest)) -> []; c : rest -> c : upTo rest
    ends ws = ws == ["{"] || take 1 (dropWhile (\w -> w `elem` ["pub", "const", "unsafe", "final", "default"] || "pub(" `isPrefixOf` w) ws) == ["fn"]

squeeze :: String -> String
squeeze = unwords . words

-- | An AnTT definition whose right side is the term in the contract, for a
-- contract that names no definition: `result ≡ TERM`.
inlineOf :: Row -> Maybe String
inlineOf r = case (field "inline" r, stripPrefix "result ≡ " (field "quote" r)) of
  ("", _) -> Nothing
  (_, Nothing) -> Nothing
  (i, Just t) -> let (sig, lhs) = break (== ';') i in Just (unlines ("from std.Option use Option, none as None, some as Some" : fieldsOf "uses" r ++ ["", "pub " ++ sig, squeeze (drop 1 lhs) ++ " = " ++ t]))

-- | The result for a row: the word for the verdict, and the example with it. It
-- is taken from the refusal, or from the output of the comparison.
verdict :: String -> (String, String)
verdict out = case lines out of
  l : _ | Just w <- stripPrefix "refused " l -> ("refused", w)
  ls -> let get k = fromMaybe "" (listToMaybe (mapMaybe (stripPrefix (k ++ " ")) ls))
            zero k = get k == "0"
        in if null (get "within") then ("refused", "the comparison did not finish: " ++ unwords (take 3 ls))
           else if not (zero "within") then ("differs", get "within" ++ " of " ++ get "tried" ++ "; smallest: " ++ get "example")
           else if zero "near" then ("not tested", "no value tells the near miss from the partner")
           else if not (zero "beyond") then ("holds, inside", get "tried" ++ "; outside " ++ get "beyond" ++ " differ, smallest: " ++ get "beyondexample")
           else ("holds", get "tried")

reportOf :: String -> [(Row, String)] -> String
reportOf heading rs = unlines $ [heading, "", "| Row | Haskell | Rattle | Definitions | Verdict | What was tried, and the smallest example |", "|---|---|---|---|---|---|"]
  ++ [ "| " ++ concatMap (++ " | ") [r.name, tick (field "haskell" r), tick (field "rattle" r), tick (names r), v, bars (field "tried" r ++ ". " ++ (if null (field "instead" r) then "" else "Instead of " ++ field "instead" r ++ ". ") ++ e)] | (r, out) <- rs, let (v, e) = verdict out ]
  where tick s = "`" ++ s ++ "`"
        names r = unwords (map (reverse . takeWhile (/= ':') . reverse) (words (field "print" r)) ++ ["the contract's term" | not (null (field "inline" r))])
        bars = concatMap (\c -> if c == '|' then "\\|" else [c])
