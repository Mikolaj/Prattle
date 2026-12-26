-- | The linker's output for other scripts: a line of counts, and `linked.json`,
-- from which said.py and prove.sh take which function a name of proofs.list
-- is and which marks a theorem gets.
module Linked (json, counts) where

import Data.List (intercalate, isInfixOf, nub, sort)
import Data.Maybe (fromMaybe)
import Link
import Numeric (showHex)

-- | Takes the main module, the marks of modules, the names of the program's
-- modules, the names requested, and the result of linking.
json :: String -> Mark -> [String] -> [Name] -> Linked -> String
json main marks ours roots (Linked defs _) = object
  [ ("main", string main)
  , ("library", list [ spell n | n <- names, home n `notElem` ours ])
  , ("modules", object (nub [ (home n, string (marks (home n))) | n <- names ]))
  , ("roots", list (map spell roots))
  , ("raw", object (nub [ (marks (home n) ++ " " ++ word n r, string (spell r)) | Definition n _ ps <- defs, Refers r <- ps ]))
  , ("calls", object [ (spell n, list (nub (sort [ spell r | Refers r <- ps ]))) | Definition n _ ps <- defs ])
  , ("core", object [ (spell (name d), string (written marks d)) | d <- defs ])
  , ("found", object [ (spell n, list [home n, called n]) | n <- names ]) ]
 where
  names = map name defs
  spell = spelled marks
  -- as it is written in the text of the module
  word n r = if home r == home n then called r else home r ++ ":" ++ called r

list :: [String] -> String
list xs = "[" ++ intercalate ", " (map string xs) ++ "]"

object :: [(String, String)] -> String
object fields = "{" ++ intercalate ", " [ string k ++ ": " ++ v | (k, v) <- fields ] ++ "}"

string :: String -> String
string s = "\"" ++ concatMap char s ++ "\""
 where
  char c | c `elem` "\"\\" = ['\\', c]
         | ' ' <= c && c <= '~' = [c]
         | n < 0x10000 = unit n
         | otherwise = unit (0xd800 + (n - 0x10000) `div` 0x400) ++ unit (0xdc00 + (n - 0x10000) `mod` 0x400)
   where n = fromEnum c
  unit n = "\\u" ++ drop 1 (showHex (0x10000 + n) "")

-- | Counts the definitions by origin, and lists the cuts among them.
counts :: Sources -> [Definition] -> String
counts sources defs = show (length defs) ++ " definitions: {" ++ intercalate ", " [ "'" ++ k ++ "': " ++ show (length (filter (== k) kinds)) | k <- nub kinds ]
  ++ "} of which cut by hand " ++ show (length cut) ++ " : " ++ unwords cut
 where
  kinds = [ if home n `elem` ours then "the program" else if now (home n) == prim then "primitives" else "libraries" | Definition n _ _ <- defs ]
  cut = sort [ full | Definition n _ _ <- defs, home n `notElem` ours, let full = now (home n) ++ ":" ++ called n
                    , any (\l -> take (length full + 4) l == "`" ++ full ++ " = " && not (" = original" `isInfixOf` l)) (lines (cuts sources)) ]
  ours = map fst (program sources)
  now m = fromMaybe m (lookup m (either (const []) id (table (moved sources))))
