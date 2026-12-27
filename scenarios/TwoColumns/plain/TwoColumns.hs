{-# LANGUAGE GHC2024 #-}
-- | Sets a text in two columns of a given width.
module TwoColumns (twoColumns) where

import Data.List (intercalate)

twoColumns :: Int -> String -> String
twoColumns n text = unlines (rows left right)
  where
    width = max 1 n
    set = intercalate [""] (map (fill width) (paragraphs text))
    (left, rest) = splitAt ((length set + 1) `div` 2) set
    right = case rest of "" : ls -> ls; _ -> rest
    rows (l : ls) (r : rs) = row l r : rows ls rs
    rows ls _ = ls
    row l "" = l
    row l r = l ++ replicate (width - length l + 3) ' ' ++ r

-- | The words of each paragraph that has any.
paragraphs :: String -> [[String]]
paragraphs text = go (map wordsOf (lines text))
  where
    go ls = case break null (dropWhile null ls) of
      ([], _) -> []
      (p, rest) -> concat p : go rest

-- | The words of a line; only spaces and tabs separate them here.
wordsOf :: String -> [String]
wordsOf line = case break blank (dropWhile blank line) of
  ("", _) -> []
  (w, rest) -> w : wordsOf rest

blank :: Char -> Bool
blank c = c == ' ' || c == '\t'

-- | The lines of a paragraph.
fill :: Int -> [String] -> [String]
fill width = go . concatMap pieces
  where
    pieces "" = []
    pieces w = let (a, b) = splitAt width w in a : pieces b
    go [] = []
    go (w : ws) = case takeLine (length w) ws of
      (more, []) -> [unwords (w : more)]
      (more, rest) -> stretch width (w : more) : go rest
    takeLine used (w : ws)
      | used + 1 + length w <= width =
          let (more, rest) = takeLine (used + 1 + length w) ws
          in (w : more, rest)
    takeLine _ ws = ([], ws)

-- | A line stretched to the width, with the wider gaps to the left.
stretch :: Int -> [String] -> String
stretch _ [w] = w
stretch width ws = concat (zipWith (++) ws (gaps ++ [""]))
  where
    places = length ws - 1
    (even', extra) = (width - sum (map length ws)) `divMod` places
    gaps = [ replicate (if i <= extra then even' + 1 else even') ' '
           | i <- [1 .. places] ]
