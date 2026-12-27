-- | Compares what was written by hand with the text of GHC that it stands
-- for. An /item/ is a cut of `cuts.core` or a row of `primitives.rows`, with
-- the hash that was written there and the texts that it stands for now.
--
-- The record has these texts as they were when the hash was written, and hashes
-- of what they rest on: the definitions that the original of a cut calls, and
-- the branches of GHC's constant folder and code generator for an operation. A
-- changed text is a stop. A change in what a text rests on is only a notice: it
-- does not prove that the meaning changed.
module Originals (Report (..), cutItems, moved, rowItems, report, Mode (..), accept, unknown, written, record, hash) where

import Data.List (isPrefixOf, stripPrefix)
import Primitives (Entry (..), Row (..), entries, rows, squeeze)

-- | The label, the handwritten hashes, one for each version of GHC whose text
-- was read, the texts by name, and what they rest on, by name.
data Item = Item String String [(String, Maybe String)] [(String, String)]

-- | The stops and the notices.
data Report = Report [String] [String]

-- | A number for a text, in hexadecimal: the text as digits to the base
-- 1114112, modulo a prime near 2 to the 61.
hash :: String -> String
hash s = digits (12 :: Int) (foldl (\n c -> (n * 1114112 + toInteger (fromEnum c) + 1) `mod` 2305843009213693951) 7 s) ""
 where
  digits k n rest = if k <= 0 then rest else digits (k - 1) (n `div` 16) (pick (n `mod` 16) "0123456789abcdef" : rest)
  pick n cs = case cs of { c : more -> if n <= 0 then c else pick (n - 1) more; [] -> '?' }

-- | The items of the rows, from the table, the rows and the two files of GHC
-- that have a branch for each operation, the code generator last. If an
-- operation has no branch there, that is a stop.
rowItems :: String -> String -> [String] -> [Item]
rowItems table rowText files = map item (rows rowText)
 where
  es = entries table
  item (Row scheme names h) = Item (unwords scheme) h ([ (n, find n) | n <- names ] ++ [ (n ++ " in the code generator", Nothing) | Entry c n _ _ <- es, n `elem` names, c /= "", null (branch c (concat (drop 1 files))) ]) [ (n, hash (concatMap (branch c) files)) | Entry c n _ _ <- es, n `elem` names, c /= "" ]
  find n = case [t | Entry _ m _ t <- es, m == n] of { t : _ -> Just t; [] -> Nothing }

-- | The text of the branches for a constructor. A branch begins at a line that
-- starts with the constructor and an arrow, with or without a blank between
-- them, or a guard, on the same line or the next. It ends before the next
-- line that is not indented further.
branch :: String -> String -> String
branch c = go . lines
 where
  go [] = ""
  go (l : ls) = case words l of
    w : ws | (own, arrow) <- break (`elem` "-|") w, own == c, "->" `isPrefixOf` arrow || arrow == "" && all (`elem` ["->", "|"]) (take 1 ws) -> let (more, rest) = span (\x -> indent x > indent l || words x == []) ls in squeeze (unwords (l : more)) ++ go rest
    _ -> go ls
  indent = length . takeWhile (== ' ')

-- | The items of the cuts, from the text of `cuts.core`, the library by module,
-- as the printer wrote it, and GHC's file with the built-in definitions, for
-- the names of `GHC.Internal.Prim` that its table does not have.
cutItems :: String -> [(String, String)] -> String -> [Item]
cutItems text library builtIn = [ Item n h [(n, original n)] (rest n) | (n, _, h) <- cuts ]
 where
  cuts = [ c | l <- lines text, Just c <- [cut l] ]
  names = [ n | (n, _, _) <- cuts ]
  modules = [ (m, defs t) | (m, t) <- library ]
  -- all texts of a name: if two modules were merged and both define it, the
  -- result is not a text that was read. The exception is the descriptions of a
  -- module and its types, which have the same names in every module
  definition n = case texts of { [] -> Nothing; t : _ | any (`isPrefixOf` own) ["$tr", "$tc", "$krep"] -> Just t; _ -> Just (unwords texts) }
   where { (m, own) = apart n; texts = [ t | Just ds <- [lookup m modules], (k, t) <- ds, k == own ] }
  original n = case stripPrefix "GHC.Internal.Prim:" n of
    Just own | block@(_ : _) <- dropWhile (not . (\l -> (own ++ "Id") `isPrefixOf` l && "=" `elem` words l)) (lines builtIn) ->
      Just (squeeze (unwords (take 1 block ++ takeWhile ((" " ==) . take 1) (drop 1 block))))
    _ -> definition n
  -- up to other cuts, which have separate hashes; nothing is listed for what
  -- builds an exception, since that reaches a large part of the library
  rest n = if "GHC.Internal.Exception:" `isPrefixOf` n then [] else map (\(k, t) -> (k, hash t)) (reach (calls n) [n])
  calls n = maybe [] (\t -> called (fst (apart n)) t) (definition n)
  reach [] _ = []
  reach (n : ns) seen
    | n `elem` seen || n `elem` names = reach ns seen
    | Just t <- definition n = (n, t) : reach (calls n ++ ns) (n : seen)
    | otherwise = reach ns (n : seen)

-- | The library with its modules renamed to the names in the version of GHC
-- that the handwritten files were written for, by the lines @OLD NEW@ of
-- `moved.modules`. Several modules can be merged into one. A name from the
-- same module is written without the module, as the printer does.
moved :: String -> [(String, String)] -> [(String, String)]
moved table library = if null names then library else [ (m, concat [ rename m t | (o, t) <- library, new o == m ]) | m <- once (map (new . fst) library) [] ]
 where
  -- the lines of the table, without its comments; a line for a module that this
  -- version does not have changes nothing
  names = [ (o, n) | l <- lines table, o : n : _ <- [words l], o /= "--" ]
  new m = maybe m id (lookup m names)
  rename m = unlines . map (unwords . map (word m) . splitAtSpace) . lines
  -- brackets, then a name
  word m w = case span (== '(') w of
    (open, '`' : n) | (o, ':' : own) <- break (== ':') n, any (`elem` ['A' .. 'Z']) (take 1 o) ->
      open ++ "`" ++ (if new o == m then "" else new o ++ ":") ++ own
    _ -> w
  splitAtSpace s = case break (== ' ') s of { (a, _ : b) -> a : splitAtSpace b; (a, []) -> [a] }
  once xs seen = case xs of { [] -> []; x : more -> if x `elem` seen then once more seen else x : once more (x : seen) }

-- | A line @\`NAME = MEANING -- HASH@.
cut :: String -> Maybe (String, String, String)
cut l = case words l of
  ('`' : n) : "=" : ws | (body, h) <- break (== "--") ws -> Just (n, unwords body, unwords (drop 1 h))
  _ -> Nothing

defs :: String -> [(String, String)]
defs t = [ (n, drop 3 body) | '`' : l <- lines t, (n, body) <- [break (== ' ') l] ]

-- | Splits a name into its module and the name in it.
apart :: String -> (String, String)
apart n = case break (== ':') n of (m, _ : own) -> (m, own); (own, []) -> ("", own)

-- | The names used in a definition of a module, each with its module.
called :: String -> String -> [String]
called m t = [ if any (`elem` ['A' .. 'Z']) (take 1 n) && ':' `elem` n then n else m ++ ":" ++ n | w <- words t, '`' : n <- [filter (`notElem` "()") w] ]

-- | What changed since the hashes were written. The old texts are taken from
-- the record.
report :: String -> [Item] -> Report
report old items = Report (concatMap stop items) (concatMap notice items)
 where
  (texts, below) = readRecord old
  stop (Item label h now _)
    | gone@(_ : _) <- [ n | (n, Nothing) <- now ] = [ label ++ ": GHC has no longer " ++ unwords gone ]
    | hashOf now `elem` words h = []
    | otherwise = (label ++ ": the original has changed, or it was never read (hash " ++ h ++ ", now " ++ hashOf now ++ ")") :
        concat [ ["  " ++ n ++ " before: " ++ maybe "not in the record" id (lookup n texts), "  " ++ n ++ " now:    " ++ t] | (n, Just t) <- now, lookup n texts /= Just t ]
  notice (Item label _ _ on) = case [ n | (n, h) <- on, (n, h) `notElem` below ] of
    [] -> []
    ns -> [ label ++ ": the text is unchanged or was read, but something that it depends on has changed or is new: " ++ unwords (take 12 ns) ++ (if length ns > 12 then " .." else "") ]

hashOf :: [(String, Maybe String)] -> String
hashOf now = hash (unlines [ n ++ " = " ++ maybe "" id t | (n, t) <- now ])

-- | How the hash of a text is saved after somebody has read the text: in place
-- of the old hash, or beside it, for another version of GHC that the kit
-- supports too.
data Mode = Instead | Also deriving Eq

accepted :: [String] -> Item -> Bool
accepted labels (Item l _ _ _) = l `elem` labels || labels == ["all"]

-- | The labels that no item has. `all` is valid only if it is the only label,
-- as in `accepted`.
unknown :: [String] -> [Item] -> [String]
unknown labels items = if labels == ["all"] then [] else [ l | l <- labels, l `notElem` [ n | Item n _ _ _ <- items ] ]

-- | Each item with one of these labels: its label, and the hash of its current
-- texts.
written :: [String] -> [Item] -> [String]
written labels items = [ l ++ ": " ++ hashOf now | i@(Item l _ now _) <- items, accepted labels i ]

-- | A handwritten file with new hashes for the items with these labels; `all`
-- selects every item.
accept :: Mode -> [String] -> [Item] -> String -> String
accept mode labels items = unlines . map line . lines
 where
  new label old = case [ hashOf now | i@(Item l _ now _) <- items, l == label, accepted labels i ] of
    h : _ -> Just (if mode == Instead then h else if h `elem` words old then old else unwords (words old ++ [h]))
    [] -> Nothing
  line l
    | Just (n, body, o) <- cut l, Just h <- new n o = '`' : n ++ " = " ++ body ++ " -- " ++ h
    | [Row scheme names o] <- rows l, Just h <- new (unwords scheme) o = unwords scheme ++ " | " ++ unwords names ++ " | " ++ h
    | otherwise = l

-- | The record. A text is a line @NAME = TEXT@, and the hash of something that
-- a text rests on is a line @~ NAME = HASH@. What was not accepted stays as
-- it is in the old record. So do the texts if the new hash is for another
-- version: they are those of the version that the kit follows.
record :: Mode -> [String] -> [Item] -> String -> String
record mode labels items old = unlines (concatMap textOf items ++ once ([ line b | b@(n, _) <- below, n `notElem` replaced ] ++ [ line b | i@(Item _ _ _ on) <- items, accepted labels i, b <- on ]) [])
 where
  (texts, below) = readRecord old
  line (n, h) = "~ " ++ n ++ " = " ++ h
  replaced = if mode == Also then [] else [ n | i@(Item _ _ _ on) <- items, accepted labels i, (n, _) <- on ]
  textOf i@(Item _ _ now _)
    | mode == Instead && accepted labels i = [ n ++ " = " ++ t | (n, Just t) <- now ]
    | otherwise = [ n ++ " = " ++ t | (n, _) <- now, Just t <- [lookup n texts] ]
  once xs seen = case xs of { [] -> []; x : more -> if x `elem` seen then once more seen else x : once more (x : seen) }

readRecord :: String -> ([(String, String)], [(String, String)])
readRecord t = ([ pair l | l <- ls, take 2 l /= "~ " ], [ pair (drop 2 l) | l <- ls, take 2 l == "~ " ])
 where
  ls = lines t
  pair l = let (n, rest) = break (== ' ') l in (n, drop 3 rest)
