-- | Sets a plain text in two columns of a given width.
--
-- The text is split into paragraphs of words, each paragraph is set in lines
-- of one column, and the lines of all paragraphs, taken together, are split
-- into the left and the right column, which are printed side by side.
module TwoColumns (twoColumns) where

import Data.Function (on)
import Data.List (groupBy, intercalate)

-- | @twoColumns columnWidth text@ is the text in two columns.
twoColumns :: Int -> String -> String
twoColumns columnWidth text =
  unlines (zipWith (row width) left (right ++ repeat ""))
  where
    width = max 1 columnWidth
    allLines = intercalate [""] (map (setParagraph width) (paragraphs text))
    (left, rest) = splitAt ((length allLines + 1) `div` 2) allLines
    right = case rest of
      "" : below -> below
      _ -> rest

-- From the text to paragraphs of words

-- | The words of each paragraph. Each paragraph has at least one word.
paragraphs :: String -> [[String]]
paragraphs text = filter (not . null) (map concat blocks)
  where
    -- Groups of lines with words and of lines without, in turn.
    blocks = groupBy ((==) `on` null) (map wordsOfLine (lines text))

-- | Only spaces and tabs separate the words of a line. For 'Prelude.words', in
-- contrast, a no-break space is a separator, too.
wordsOfLine :: String -> [String]
wordsOfLine line = case dropWhile isBlank line of
  "" -> []
  start -> let (word, rest) = break isBlank start in word : wordsOfLine rest
  where
    isBlank c = c == ' ' || c == '\t'

-- From a paragraph to lines of one column

-- | The lines of a paragraph, all but the last one stretched.
setParagraph :: Int -> [String] -> [String]
setParagraph width = stretchAllButLast . fill width . concatMap (cut width)
  where
    stretchAllButLast [] = []
    stretchAllButLast [lastLine] = [unwords lastLine]
    stretchAllButLast (line : rest) =
      stretch width line : stretchAllButLast rest

-- | Cuts a word into pieces of full width and the remainder, if any. A word
-- that is not longer than the width is a single piece.
cut :: Int -> String -> [String]
cut width word = case splitAt width word of
  (piece, "") -> [piece]
  (piece, rest) -> piece : cut width rest

-- | Puts as many words on each line as fit in the width, one space between. A
-- piece of full width fits only on an otherwise empty line, so a word that
-- was cut starts on a new line.
fill :: Int -> [String] -> [[String]]
fill _ [] = []
fill width (word : rest) = (word : followers) : fill width others
  where
    (followers, others) = splitAt (length fittingLengths) rest
    fittingLengths = takeWhile (<= width) (drop 1 lineLengths)
    -- The length of the line with zero, one, two, ... words of the rest added.
    lineLengths = scanl (\len next -> len + 1 + length next) (length word) rest

-- | Widens the gaps between the words evenly; where the spaces do not come out
-- even, the leftmost gaps get one more. A single word stays as it is.
stretch :: Int -> [String] -> String
stretch _ [word] = word
stretch width ws = concat (zipWith (++) ws (gaps ++ [""]))
  where
    gapCount = length ws - 1
    (narrow, widerCount) = (width - length (concat ws)) `divMod` gapCount
    gaps = replicate widerCount (spaces (narrow + 1))
           ++ replicate (gapCount - widerCount) (spaces narrow)

-- From two columns to rows

-- | The left line filled to the width, three spaces, the right line. Neither of
-- the two lines ends with a space, so a row would end with one only if its
-- right line is empty; such a row is just the left line.
row :: Int -> String -> String -> String
row _ leftLine "" = leftLine
row width leftLine rightLine =
  leftLine ++ spaces (width - length leftLine) ++ spaces 3 ++ rightLine

spaces :: Int -> String
spaces n = replicate n ' '
