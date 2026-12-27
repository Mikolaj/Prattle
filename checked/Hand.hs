-- | A proof file is a fresh print with the handwritten text inserted. `put`
-- makes it from the two; `takeOut` recovers the handwritten text by comparing
-- a file with its print. `checked/METHOD.md` describes the format of a hand
-- file.
module Hand (Put (..), put, takeOut) where

import Data.List

data Put = Put String | NoPlace [String]

-- | A paragraph: the section it is in ("" outside of all sections, otherwise
-- the word of a loop or of a function that is passed on), the lines up to and
-- including a `mod .. where`, comments, and the statements: a signature, an
-- `unfolding` line, clauses.
data Part = Part { section :: String, opens, notes :: [String], stmts :: [[String]] }

-- | A text: what comes before the paragraphs, its `use` lines, the paragraphs.
data File = File { top :: [String], uses :: [(String, [String])], parts :: [Part] }

indent :: String -> Int
indent = length . takeWhile (== ' ')

isNote, isMod :: String -> Bool
isNote l = "--" `isPrefixOf` dropWhile (== ' ') l
isMod l = take 1 (words l) == ["mod"] && drop (length (words l) - 1) (words l) == ["where"]

shift :: Int -> String -> String
shift n l | all (== ' ') l = "" | n >= 0 = replicate n ' ' ++ l | otherwise = drop (min (indent l) (negate n)) l

-- | the statements of a paragraph: each begins at the indentation of the first
-- line
statements :: [String] -> [[String]]
statements [] = []
statements (l : ls) = let (more, rest) = span (\x -> indent x > indent l) ls in (l : more) : statements rest

-- | what can come before the name of a declaration, or before `mutual`
marks :: [String]
marks = ["abbrev", "unfoldable", "pub", "data", "record", "instance"]

sigName, clauseName :: [String] -> [String]
sigName s = case span (`elem` marks) (words (concat (take 1 s))) of
  (_, "mutual" : _) -> concatMap (sigName . pure) (drop 1 s)
  (_, n : ":" : _) -> [n]
  (marks, n : r) | any (`elem` marks) ["data", "record"] || "{" `isPrefixOf` concat (take 1 r) && ":" `elem` takeWhile (/= "=") r -> [n]
  _ -> []
clauseName s = if isUnfolding s then [] else take 1 (words (concat (take 1 s)))

isUnfolding :: [String] -> Bool
isUnfolding s = take 1 (words (concat (take 1 s))) == ["unfolding"]

names :: Part -> [String]
names p = nub (if null sigs then concatMap clauseName (stmts p) else sigs) where sigs = concatMap sigName (stmts p)

paragraphs :: [String] -> [[String]]
paragraphs ls = case dropWhile null ls of { [] -> []; xs -> let (a, b) = break null xs in a : paragraphs b }

file :: String -> File
file s = File heads (map use us) (inSections (not (any ("_text" `isSuffixOf`) (concatMap (sigName . pure) ls))) "" [] (concatMap apart (paragraphs body)))
 where
  (heads, rest) = break ((== ["from"]) . take 1 . words) (if any ("from " `isPrefixOf`) ls then ls else "from" : ls)
  ls = lines s
  (us, body) = useLines (dropWhile (== "from") rest)
  useLines (l : more) | "from " `isPrefixOf` l = let (a, b) = span ((> 0) . indent) more; (x, y) = useLines (dropWhile null b) in ((l : a) : x, y)
  useLines more = ([], more)
  use l = let (m, xs) = break (== "use") (words (unwords l)) in (unwords (drop 1 m), renamings (words (filter (/= ',') (unwords (drop 1 xs)))))
  renamings = \case { a : "as" : b : r -> unwords [a, "as", b] : renamings r; a : r -> a : renamings r; [] -> [] }
  -- a comment `-- ---- ..` is a separate paragraph
  apart p = case span (" ---- " `isInfixOf`) p of { ([], _) -> [p]; (a, []) -> [a]; (a, b) -> [a, b] }

-- | In a print a section begins at `-- ---- ..` before `WORD_text`; in a hand
-- file a section is the text indented below `mod WORD .. where`.
inSections :: Bool -> String -> [Part] -> [[String]] -> [Part]
inSections _ _ _ [] = []
inSections hand at before (p : ps) = me : inSections hand here [me] ps
 where
  me = Part here o n (statements r)
  (o, p') = case break isMod p of { (_, []) -> ([], p); (a, _) -> let k = length a + length (takeWhile isMod (drop (length a) p)) in splitAt k p }
  (n, r) = span isNote p'
  here | (l : _) <- p, " ---- " `isInfixOf` l = concat [w | q : _ <- [ps], w <- texts q]
       | w : _ <- [w | l <- o, isMod l, indent l == 0, w <- take 1 (drop 1 (words l)), w /= "_"] = w
       | hand, indent (concat (take 1 (r ++ n))) == 0 = ""
       | not hand, not (null at), Part _ _ _ st : _ <- before, (at ++ "-given") `elem` concatMap sigName st = ""
       | otherwise = at
  texts q = [take (length w - 5) w | w <- concatMap sigName (statements (dropWhile isNote q)), "_text" `isSuffixOf` w]

-- | The complete file made from the handwritten text and a print, or the names
-- for which the print has no place.
put :: String -> String -> Put
put handText print_
  | null lost = Put (unlines (top fresh ++ [useLine (m, ys) | (m, xs) <- joinUses (uses fresh) (uses hand), let ys = filter (`notElem` concatMap (concatMap sigName . stmts) hs) xs, not (null ys)] ++ [""] ++ intercalate [""] (concat (zipWith at [0 ..] ps) ++ end)))
  | otherwise = NoPlace lost
 where
  hand = file (unlines (drop 1 (lines handText)))
  first = file print_
  passedOn = [(section q, w) | Part w _ _ st <- parts hand, not (null w), c <- filter ((== [w]) . clauseName) st, w `notElem` map section (parts first)
             , q <- parts first, names q == [section q], section q `notElem` map section (parts hand), sameText w (section q) c [mapWords (freed (otherwise_ (section q) w)) (unlines (lastOf (stmts q)))]]
  entries = nubBy (\x y -> snd x == snd y) passedOn
  -- the variables free in a section get the words of the hand file: for a loop,
  -- skeleton.py has already printed them that way
  otherwise_ a w = words_ (free hand w) (free first a)
  withFree = foldr (\(a, w) -> unlines . inBlock a (mapWords (freed (otherwise_ a w))) . lines) print_ (entries ++ [(w, w) | w <- nub (map section (parts hand)), w `elem` map section (parts first)])
  fresh = file (foldr (\(a, w) -> mapWords (renamed a w)) withFree entries)
  ps = parts fresh
  -- a changed `WORD_type` is already in the print: skeleton.py takes it from
  -- the hand file
  hs = filter (\p -> not (null (stmts p) && null (notes p) || any ("_type" `isSuffixOf`) (names p) && place p /= Nothing)) (parts hand)
  places = [(n, i) | (i, p) <- zip [0 ..] ps, n <- names p] :: [(String, Int)]
  place p = case [i | n <- names p, Just i <- [lookup n places]] of { i : _ -> Just i; [] -> Nothing }
  start w = length (takeWhile ((/= w) . section) ps)
  lost = [unwords (take 1 (names p) ++ ["(in " ++ section p ++ ")" | not (null (section p))]) | p <- hs, Nothing <- [place p]
         , not (null (stmts p) || null (section p)) && section p `notElem` map section ps || null (concatMap sigName (stmts p)) && not (null (stmts p))]
  -- where each new paragraph goes, and how far it is indented: before the first
  -- of the paragraphs that follow it
  new = [(i, k, p) | p : later <- tails hs, Nothing <- [place p], (i, k) <- [goal p later]]
  goal p later = case sort ([(i, level (ps !! i)) | q <- later, section q == section p, Just i <- [place q]] ++ [(start (section q), 0) | null (section p), q <- later, not (null (section q))]) of
    g : _ -> g
    [] | (i, q) : _ <- [(i, q) | (i, q) <- zip [0 ..] ps, names q == [section p ++ "-solves"], not (null (section p))] -> (i + 1, level q)
       | otherwise -> (length ps, 0)
  at i p = case [text k q | (j, k, q) <- new, i == j] ++ [notes whole ++ concat (stmts whole)] of
    x : xs | not (null (opens p)) -> (opens p ++ x) : xs
    xs -> xs
   where whole = foldl merge p [q | q <- hs, place q == Just i]
  end = [text 0 q | (j, _, q) <- new, j == length ps]
  text k q = map (shift (k - level q)) (notes q ++ concat (stmts q))

-- | how far a paragraph is indented
level :: Part -> Int
level p = indent (concat (take 1 (concat (stmts p) ++ notes p)))

-- | a paragraph of the print with the handwritten parts merged in: names added
-- to `unfolding`, and the signature or the clauses that are given
merge :: Part -> Part -> Part
merge p q = p { notes = notes p ++ move (notes q), stmts = if any isMutual (stmts q) then map move (stmts q) else pick isSig ++ unfolded ++ pick isClause }
 where
  move = map (shift (level p - level q))
  isMutual s = take 1 (dropWhile (`elem` marks) (words (concat (take 1 s)))) == ["mutual"]
  isSig s = not (null (sigName s))
  isClause s = not (isSig s || isUnfolding s)
  pick f = case filter f (stmts q) of { [] -> filter f (stmts p); xs -> map move xs }
  opened x = concatMap (drop 1 . words . unwords) (filter isUnfolding (stmts x))
  unfolded = case opened p `union` opened q of { [] -> []; xs -> [[replicate (level p) ' ' ++ unwords ("unfolding" : xs)]] }

joinUses :: [(String, [String])] -> [(String, [String])] -> [(String, [String])]
joinUses old new = [(m, xs `union` concat [ys | (n, ys) <- new, n == m]) | (m, xs) <- old] ++ filter ((`notElem` map fst old) . fst) new

useLine :: (String, [String]) -> String
useLine (m, xs) = "from " ++ m ++ " use " ++ intercalate ", " xs

-- | applies a function to each word of a text; words are separated by spaces
-- and brackets
mapWords :: (String -> String) -> String -> String
mapWords f s = case break bound s of { (w, c : r) -> f w ++ c : mapWords f r; (w, []) -> f w } where bound c = c `elem` " \n(),;[]{}."

-- | renames the function A that is passed on, and the names made from it, to
-- its new word W
renamed :: String -> String -> String -> String
renamed a w x = case stripPrefix a x of { Just r | null r || take 1 r `elem` ["_", "-"] -> w ++ r; _ -> x }

-- | the variables free in a section, from its first line `mod .. (WORD : TYPE)
-- .. where`
free :: File -> String -> [(String, String)]
free f w = if null w then [] else concat (take 1 [ps | p <- parts f, section p == w, l <- opens p, isMod l, ps <- [groups (tokens [l])], not (null ps)])
 where
  groups ts = case break (== "(") ts of { (_, _ : r) -> let (g, r') = upTo (0 :: Int) r; (xs, t) = break (== ":") g in [(x, unwords (drop 1 t)) | x <- xs] ++ groups r'; _ -> [] }
  upTo n = \case { [] -> ([], []); ")" : r | n == 0 -> ([], r); t : r -> let (g, r') = upTo (n + (if t == "(" then 1 else if t == ")" then -1 else 0)) r in (t : g, r') }

-- | Maps the words of a print to those of a hand file, NEW. A word that both
-- have stays, and each of the others gets the first word of its type, as in
-- `words_of` of skeleton.py for a loop.
-- If a word of the hand file fits none, no word is changed.
words_ :: [(String, String)] -> [(String, String)] -> [(String, String)]
words_ new old = go [n | n <- new, fst n `notElem` map fst old] [o | o <- old, fst o `notElem` map fst new]
 where
  go [] _ = []
  go _ [] = []
  go ns ((o, t) : os) = case break (fits t . snd) ns of { (a, (n, _) : b) | rest <- go (a ++ b) os, length rest == length a + length b -> (o, n) : rest; _ -> let rest = go ns os in if length rest == length ns then rest else [] }
  fits t t' = t' == "_" || bare t == bare t'
  bare = filter (`notElem` "() ")

-- | a word, or a name that a print makes from it
freed :: [(String, String)] -> String -> String
freed ws x = case [y | (o, n) <- ws, (from, to) <- [(o, n), ("of_" ++ o, "of_" ++ n), (o ++ "-in", n ++ "-in")], from == x, y <- [to]] of { y : _ -> y; [] -> x }

-- | changes the lines of one section of a print, from its `-- ---- ..` to the
-- next one
inBlock :: String -> (String -> String) -> [String] -> [String]
inBlock a f ls = case break (" ---- " `isInfixOf`) ls of
  (before, l : more) | (its, rest) <- break (" ---- " `isInfixOf`) more -> before ++ (l : (if [a ++ "_text"] `elem` map (sigName . pure) its then map f its else its)) ++ inBlock a f rest
  (before, []) -> before

sameText :: String -> String -> [String] -> [String] -> Bool
sameText w a c r = bare (tokens c) == bare (tokens [mapWords (renamed a w) (unwords r)])
 where
  -- without the parentheses around the complete right side: a print has them, a
  -- handwritten clause mostly does not
  bare ts = let (l, e) = break (== "=") ts in l ++ inside (drop 1 e)
  inside ("(" : m) | Just (e, ")") <- unsnoc m, closed (0 :: Int) e = inside e
  inside e = e
  closed n = \case { [] -> n == 0; "(" : m -> closed (n + 1) m; ")" : m -> n > 0 && closed (n - 1) m; _ : m -> closed n m }

-- | the words and signs of a text, regardless of its line breaks
tokens :: [String] -> [String]
tokens = words . concatMap (\c -> if c `elem` "()[]{},;" then [' ', c, ' '] else [c]) . unwords

lastOf :: [[a]] -> [a]
lastOf xs = concat (drop (length xs - 1) xs)

-- | The handwritten parts of a file, given its print. LINE is the first line
-- of the hand file, and `(A, W)` gives the word W to the function A that is
-- passed on.
takeOut :: String -> [(String, String)] -> String -> String -> String
takeOut line given whole print_ = unlines (line : map useLine extra ++ [""] ++ intercalate [""] (sections "" found))
 where
  anew t = file (foldr (\(a, w) -> mapWords (renamed a w)) t given)
  kept = anew whole
  fresh = anew print_
  olds = [(n, p) | p <- parts fresh, n <- names p]
  found = [q | p <- nubBy (\x y -> not (null (names x)) && names x == names y) (parts kept), Just q <- [differs p]]
  differs p | [w] <- names p, w `elem` map snd given, (w ++ "_size") `notElem` map fst olds = Just p { opens = [], notes = [], stmts = [lastOf (stmts p)] }
            | null (stmts p) = if words (unwords (notes p)) `elem` map (words . unwords . notes) (parts fresh) || printedNote p then Nothing else Just p { opens = [] }
            | any ("-is" `isSuffixOf`) (names p), known = Nothing
            -- a table is handwritten if it refers to something handwritten
            | any (\n -> "_table" `isSuffixOf` n || "_table-right" `isSuffixOf` n) (names p), known, not (any (`elem` tokens (concat (stmts p))) byHand) = Nothing
            | [n] <- names p, "_type" `isSuffixOf` n, known = if any (not . has) (stmts p) then Just p { opens = [], notes = [], stmts = [typeLine n] } else Nothing
            | known, null ss = Nothing
            | otherwise = Just p { opens = [], notes = [l | l <- notes p, words l `notElem` map words (concatMap notes (parts fresh))], stmts = if known then ss else stmts p }
   where
    known = any (`elem` map fst olds) (names p)
    old = concatMap stmts [q | n <- names p, Just q <- [lookup n olds]]
    -- the codes that differ from those in the print; `_` for the others
    typeLine n = [n ++ " = " ++ intercalate " ⇒ " (zipWith (\a b -> if a == b then "_" else unwords a) (codes (lastOf (stmts p))) (codes (lastOf old) ++ repeat []))]
    codes = split 0 [] . drop 2 . tokens
    has s = tokens s `elem` map tokens old
    ss | any (not . has) clauses = signature ++ unfolding_ ++ clauses | otherwise = signature ++ unfolding_
    -- if the handwritten type is different, the print gets a new signature
    signature = [s | s <- stmts p, not (null (sigName s)), not (has s), and [tokens b == tokens (lastOf (stmts r)) | n <- names p, r <- parts kept, names r == [n ++ "_type"], Just q <- [lookup (n ++ "_type") olds], b <- [lastOf (stmts q)]]]
    clauses = filter (\s -> null (sigName s) && not (isUnfolding s)) (stmts p)
    unfolding_ = [[replicate (indent (concat (take 1 s))) ' ' ++ unwords ("unfolding" : xs)] | s <- stmts p, isUnfolding s
                 , let xs = [x | x <- drop 1 (words (unwords s)), x `notElem` concatMap words (concat (filter isUnfolding old))], not (null xs)]
  byHand = [n | p <- parts kept, n <- names p, n `notElem` map fst olds]
  split :: Int -> [String] -> [String] -> [[String]]
  split 0 a ("⇒" : r) = reverse a : split 0 [] r
  split k a (x : r) = split (k + (if x == "(" then 1 else if x == ")" then -1 else 0)) (x : a) r
  split _ a [] = [reverse a]
  printedNote p = any (\x -> any (x `isInfixOf`) (notes p)) ["-- WRITE", "-- ---- the function", "-- ---- the loop", "-- ---- a function that is passed on"]
  body = concatMap (concat . stmts) found
  used x = " as " `isInfixOf` x || if '◌' `elem` x then any (filter (/= '◌') x `isInfixOf`) body else any ((x `elem`) . wordsOf) body
  wordsOf = words . map (\c -> if c `elem` "(),;[]{}." then ' ' else c)
  extra = [(m, xs) | (m, ys) <- uses kept, let xs = [y | y <- ys, y `notElem` concat [zs | (n, zs) <- uses fresh, n == m], used y], not (null xs)]
  sections _ [] = []
  sections at (q : qs)
    | null (section q) = lined 0 q : sections "" qs
    | section q == at = lined 2 q : sections at qs
    | otherwise = (header (section q) : lined 2 q) : sections (section q) qs
  lined k q = let d = indent (concat (take 1 (concat (stmts q) ++ notes q))) in map (shift (k - d)) (notes q ++ concat (stmts q))
  header w = "mod " ++ w ++ concat (take 1 ([drop 5 (unwords (words (unwords (filter (not . isNote) (opens p))))) | p <- parts kept, section p == w, not (null (opens p))] ++ [" where"]))
