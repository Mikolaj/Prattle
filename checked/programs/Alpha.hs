-- A function on one character that uses GHC's Unicode table.
module Alpha where

import Data.Char (isAlpha)

letter :: Char -> Bool
letter c = isAlpha c || c == '_'
