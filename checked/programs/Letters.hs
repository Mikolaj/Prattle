-- A function on one character, and two on strings.
module Letters where

import Data.Char (isAsciiUpper, isDigit)

shift :: Char -> Char
shift c
  | c == 'z' = 'a'
  | isAsciiUpper c = '*'
  | otherwise = c

quote :: String -> String
quote "" = "'"
quote (c : s)
  | c == '\'' = "\\'" ++ quote s
  | otherwise = c : quote s

digits :: String -> Bool
digits "" = True
digits (c : s) = isDigit c && digits s
