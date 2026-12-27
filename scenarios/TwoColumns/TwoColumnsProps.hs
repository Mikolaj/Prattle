-- | What `twoColumns` is for: it sets the text of a newsletter in two columns
-- of a given width. The words of each paragraph fill lines that are stretched
-- to the width, and all the lines go down the left column and then down the
-- right one.
-- free: whether a control character, an invisible character or another kind of space, such as a carriage return or a non-breaking space, separates words, ends a line or is printed at all; `solid` below leaves these characters out
-- free: how wide a character is that is neither in plain ASCII nor in `oneWide` below, such as a separate accent, a double-width letter or an emoji
module TwoColumnsProps where

import Say
import TwoColumns (twoColumns)

-- ---- texts, built from what the generator makes

-- Characters outside of plain ASCII that are as wide as a plain letter: curly
-- quotes, dashes, letters with an accent and signs such as the pound.
oneWide :: String
oneWide =
  "\8217\8211\8212\8220\8221\233\252\163\8364"
    ++ ['\161' .. '\172'] ++ ['\174' .. '\591'] ++ ['\8208' .. '\8231']

-- These, and a combining accent, a double-width letter and an emoji.
beyond :: String
beyond = oneWide ++ "\769\20013\128591"

pick :: String -> Int -> Char
pick cs i = cs !! (i `mod` length cs)

-- Any character, turned into one that takes one place, or into a space.
tame :: Char -> Char
tame c
  | c <= ' ' = ' '
  | c <= '~' || c `elem` oneWide = c
  | otherwise = 'x'

-- The words of one paragraph, maybe none.
wordsOf :: [String] -> [String]
wordsOf ws = words (map tame (unwords ws))

-- The words of each paragraph that has any.
paragraphs :: [[String]] -> [[String]]
paragraphs ts = filter (not . null) (map wordsOf ts)

between :: [a] -> [[a]] -> [a]
between _ [] = []
between _ [x] = x
between s (x : xs) = x ++ s ++ between s xs

-- One space between words, one empty line between paragraphs.
plain :: [[String]] -> String
plain ps = between "\n\n" (map unwords ps)

blank :: Maybe Bool -> Char
blank Nothing = '\n'
blank (Just b) = if b then '\t' else ' '

-- Whether this character is certainly part of a word. The control characters
-- are not, nor are the spaces and invisible characters in this list.
solid :: Char -> Bool
solid c =
  all (\(a, b) -> c < a || c > b)
    [ ('\0', ' '), ('\127', '\160'), ('\173', '\173'), ('\5760', '\5760')
    , ('\6158', '\6158'), ('\8192', '\8207'), ('\8232', '\8239')
    , ('\8287', '\8303'), ('\12288', '\12288'), ('\65279', '\65279') ]

-- One word of any solid characters.
oneWord :: String -> String
oneWord s = case filter solid s of
  "" -> "x"
  cs -> cs

-- A text, and maybe one more character from `beyond` at its end.
extended :: (String, Maybe Int) -> String
extended (s, i) = s ++ maybe "" (\k -> [pick beyond k]) i

-- Words, each followed by what is typed after it: any spaces, tabs and line
-- ends, but one space where otherwise nothing would be between two words.
typed :: [(String, [Maybe Bool])] -> String
typed [] = ""
typed [(s, g)] = oneWord s ++ map blank g
typed ((s, g) : more) =
  oneWord s ++ (if null g then " " else map blank g) ++ typed more

-- The same words with nothing after the last one, an empty line where two or
-- more line ends were typed between two words, and one space elsewhere.
tidy :: [(String, [Maybe Bool])] -> String
tidy [] = ""
tidy [(s, _)] = oneWord s
tidy ((s, g) : more) =
  oneWord s ++ (if lineEnds g > 1 then "\n\n" else " ") ++ tidy more

lineEnds :: [Maybe Bool] -> Int
lineEnds g = length (filter (== '\n') (map blank g))

-- A width: any number, but often one with room for several words.
column :: Int -> Int -> Int
column a b = a + 7 * abs b

-- ---- taking the answer apart

-- The width that is used.
wide :: Int -> Int
wide n = max 1 n

-- A list without the elements at its end that meet the test.
cropped :: (a -> Bool) -> [a] -> [a]
cropped test xs = foldr (\x ys -> if test x && null ys then [] else x : ys) [] xs

-- The left column has a line in every row, maybe an empty one.
left :: Int -> String -> [String]
left n page = map (cropped (== ' ') . take (wide n)) (lines page)

-- The right column ends at its last line that is not empty.
right :: Int -> String -> [String]
right n page = cropped null (map (drop 3 . drop (wide n)) (lines page))

-- The lines in reading order.
reading :: Int -> String -> [String]
reading n page = left n page ++ right n page

-- The three places after the left column.
gutter :: Int -> String -> String
gutter n row = take 3 (drop (wide n) row)

-- ---- the properties; a very wide page takes long, so tests stop at 200

-- Read down the left column and then down the right one, and you find all
-- the words of the text in their order. Only a word longer than the width is
-- cut, into pieces of full width and the remainder; and there are only spaces
-- between the columns.
p_sameWords :: Int -> [[String]] -> Say
p_sameWords n ts =
  tested (n < 200)
    (is (concatMap words (reading n page)
         == concatMap (pieces (wide n)) (concat ps))
     /\ is (all (all (== ' ') . gutter n) (lines page)))
  where
    ps = paragraphs ts
    page = twoColumns n (plain ps)

pieces :: Int -> String -> [String]
pieces w word =
  if null word then [] else take w word : pieces w (drop w word)

-- In a paragraph every line fits in the width, and the first word of the next
-- line would not have fitted on it any more.
p_filled :: Int -> [String] -> Say
p_filled n ws =
  tested (n < 200)
    (is (tight (wide n) (map words (reading n page))))
  where
    page = twoColumns n (unwords (wordsOf ws))

tight :: Int -> [[String]] -> Bool
tight _ [] = True
tight w [l] = fits w l
tight w (l : next : ls) =
  fits w l && not (fits w (l ++ take 1 next)) && tight w (next : ls)

fits :: Int -> [String] -> Bool
fits w ws = length (unwords ws) <= w

-- In a paragraph every line of two words or more, except the last line, is
-- exactly as long as the width, with even gaps, the wider ones to the left. The
-- last line keeps single spaces, and a line of one word is just that word.
p_stretched :: Int -> [String] -> Say
p_stretched n ws =
  tested (n < 200) (is (laidOut (wide n) (reading n page)))
  where
    page = twoColumns n (unwords (wordsOf ws))

laidOut :: Int -> [String] -> Bool
laidOut _ [] = True
laidOut _ [line] = line == unwords (words line)
laidOut w (line : ls) = stretched w line && laidOut w ls

stretched :: Int -> String -> Bool
stretched w line = case words line of
  [word] -> line == word
  ws -> length line == w && length (gaps line) == length ws - 1
        && level (gaps line)

-- The number of spaces at each place that has some.
gaps :: String -> [Int]
gaps line = case dropWhile (/= ' ') line of
  "" -> []
  rest -> length (takeWhile (== ' ') rest) : gaps (dropWhile (== ' ') rest)

-- The numbers never grow from left to right, and no two differ by more than
-- one.
level :: [Int] -> Bool
level gs =
  and (zipWith (>=) gs (drop 1 gs)) && all (\g -> maximum gs <= g + 1) gs

-- Take the lines that each paragraph has when it is the only one, with one
-- empty line between paragraphs. The left column has the first half of them,
-- one more if their number is odd, and the right column has the rest, without
-- an empty line at its top.
p_halves :: Int -> [[String]] -> Say
p_halves n ts =
  tested (n < 200)
    (is (l ++ r == whole || l ++ [""] ++ r == whole)
     /\ is (2 * length l == length whole || 2 * length l == length whole + 1)
     /\ is (take 1 r /= [""]))
  where
    ps = paragraphs ts
    page = twoColumns n (plain ps)
    l = left n page
    r = right n page
    whole = between [""] (map (alone n) ps)

-- The lines of a paragraph when it is the only one.
alone :: Int -> [String] -> [String]
alone n ws = reading n (twoColumns n (unwords ws))

-- Only the words and the empty lines between paragraphs matter. Between two
-- words, any spaces and tabs with at most one line end among them have the same
-- effect as one space, and with more line ends the same as one empty line;
-- before the first word and after the last one, spaces, tabs and line ends have
-- no effect.
p_spacing :: Int -> Int -> [Maybe Bool] -> [(String, [Maybe Bool])] -> Say
p_spacing a b g ws =
  tested (n < 200)
    (is (twoColumns n (map blank g ++ typed ws) == twoColumns n (tidy ws)))
  where
    n = column a b

-- Whatever the text, every character of its words is printed as often as the
-- text has it, and none is printed that the text does not have, in plain ASCII
-- and outside of it. This covers all characters that are `solid`.
p_everyCharacter :: Int -> Int -> [(String, Maybe Int)] -> Say
p_everyCharacter a b ts =
  tested (n < 200) (is (sameCounts (filter solid text) (filter solid page)))
  where
    n = column a b
    text = concatMap extended ts
    page = twoColumns n text

sameCounts :: String -> String -> Bool
sameCounts xs ys = all (\c -> count c xs == count c ys) (xs ++ ys)

count :: Char -> String -> Int
count c xs = length (filter (== c) xs)

-- A paragraph typed with single spaces, in a column with two places or more
-- for each of its characters, is one line and comes out just as it was typed,
-- whatever `solid` characters its words are made of.
p_oneLine :: Int -> (String, Maybe Int) -> [(String, Maybe Int)] -> Say
p_oneLine n t ts =
  tested (n < 200)
    (is (twoColumns (max n (2 * length line)) line == line ++ "\n"))
  where
    line = unwords (map (oneWord . extended) (t : ts))

-- Take a text of plain characters and of those in `oneWide`, and replace
-- one character of its words, at every place where it occurs, by a curly
-- quote, a dash, a letter with an accent or another one of `oneWide`. Then
-- the newsletter has the new character in all places of the old one and is
-- otherwise the same.
p_exchanged :: Int -> Int -> Int -> Int -> [[String]] -> Say
p_exchanged a b i k ts =
  tested (n < 200)
    (is (twoColumns n (exchange i k text text)
         == exchange i k text (twoColumns n text)))
  where
    n = column a b
    text = plain (paragraphs ts)

-- Replaces, in s, each occurrence of the i-th character of the words of text by
-- the k-th of `oneWide`.
exchange :: Int -> Int -> String -> String -> String
exchange i k text s =
  map (\c -> if [c] == nth i (filter (> ' ') text) then pick oneWide k else c) s

nth :: Int -> String -> String
nth i cs = take 1 (drop (i `mod` max 1 (length cs)) cs)

-- Whatever the text, no row has a space at its end, and the last row ends with
-- a newline like the others.
p_rowEnds :: Int -> [String] -> Say
p_rowEnds n ts =
  tested (n < 200)
    (is (all (\row -> cropped (== ' ') row == row) (lines page))
     /\ is (null page || last page == '\n'))
  where
    page = twoColumns n (between "\n\n" ts)

-- A text of only spaces, tabs and line ends gives the empty string, not an
-- empty row.
p_noWords :: Int -> [Maybe Bool] -> Say
p_noWords n bs = is (twoColumns n (map blank bs) == "")

-- A width of zero or below gives the same as the width 1, whatever the text.
p_widthBelowOne :: Int -> String -> Say
p_widthBelowOne n t = is (twoColumns (min 0 n) t == twoColumns 1 t)
