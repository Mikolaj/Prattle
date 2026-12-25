{-# LANGUAGE GHC2024 #-}
-- | Greedy line filling: words are given by their lengths, and a line has as
-- many as fit into the width, with one blank between two words. A word that
-- is longer than the width gets a separate line.
module Fill (fill, takeLine) where

import Numeric.Natural (Natural)

fill :: Natural -> [Natural] -> [[Natural]]
fill _ [] = []
fill width (w : ws) =
  let (line, rest) = takeLine width w ws
  in (w : line) : fill width rest

-- | The words that still fit when @used@ columns are taken, and the remaining
-- ones.
takeLine :: Natural -> Natural -> [Natural] -> ([Natural], [Natural])
takeLine _ _ [] = ([], [])
takeLine width used (w : ws)
  | used + 1 + w <= width =
      let (line, rest) = takeLine width (used + 1 + w) ws
      in (w : line, rest)
  | otherwise = ([], w : ws)
