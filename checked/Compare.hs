-- | Runs a plain function in AnTT and the Haskell function that it is proved
-- equal to on inputs that you write. This module makes the program that GHC
-- runs and the definition that `antt nf` evaluates, and compares what the two
-- print. A type variable stands for `Natural`, and its dictionary of `Eq`,
-- `Ord` or `Num` is that of `Natural`. A function as an argument has a name
-- that INPUTS defines for both sides.
module Compare (haskell, antt, differences) where

import Data.Char (isDigit, ord)
import Data.List

-- | A value, as Haskell and AnTT both print it.
data V = Num Integer | Con String [V] | Many [V] | Tup [V] deriving Eq

lexer :: String -> [String]
lexer s = case dropWhile space s of
  [] -> []
  '"' : r -> let (cs, r') = literal '"' r in "[" : intersperse "," (map show cs) ++ "]" : lexer r'
  '\'' : r -> let (cs, r') = literal '\'' r in map show cs ++ lexer r'
  -- AnTT prints the unit like this
  t | Just r <- stripPrefix "record {}" t -> "(" : ")" : lexer r
  c : r | c `elem` "()[]{},∷" -> [c] : lexer r
        | otherwise -> let (a, b) = break (\x -> space x || x `elem` "()[]{},∷") (c : r) in a : lexer b

-- | the character codes of a literal, up to its closing quote, and the rest of
-- the input
literal :: Char -> String -> ([Int], String)
literal end s = case s of
  '\\' : '&' : r -> literal end r
  '\\' : r -> let (c, r') = escape r in more c (literal end r')
  c : r | c == end -> ([], r)
        | otherwise -> more (ord c) (literal end r)
  [] -> ([], [])
 where more c (cs, r) = (c : cs, r)

-- | Only plain literals are accepted, in the form in which `show` and AnTT
-- print them: any other expression would have one value here and another in
-- GHC, and the inputs would not be those that are compared.
unread :: String -> a
unread t = errorWithoutStackTrace ("STOP: this is neither a plain literal nor a constructor with its fields: " ++ take 80 t)

-- | what follows a backslash: a number, an ASCII name, a letter, or the
-- character itself
escape :: String -> (Int, String)
escape s = case span isDigit s of
  (n@(_ : _), r) -> (fromInteger (number n), r)
  _ -> case [(i, drop (length n) s) | (i, n) <- names, n `isPrefixOf` s] of
    x : _ -> x
    [] -> case s of { c : r | c `elem` "\"\\'" -> (ord c, r); _ -> unread ('\\' : s) }
 where
  names = zip [7 ..] (map pure "abtnvfr") ++ (127, "DEL") : zip [0 ..] (words
    "NUL SOH STX ETX EOT ENQ ACK BEL BS HT LF VT FF CR SO SI DLE DC1 DC2 DC3 DC4 NAK SYN ETB CAN EM SUB ESC FS GS RS US")

-- | the values at the start of a text, one after another
values :: [String] -> ([V], [String])
values ts = case ts of
  "(" : r -> let (xs, r') = list r in more (case xs of { [x] -> x; _ -> Tup xs }) r'
  "[" : r -> let (xs, r') = list r in more (Many xs) r'
  ('-' : n) : r | not (null n), all isDigit n -> more (Num (negate (number n))) r
  t@(c : _) : r | all isDigit t -> more (Num (number t)) r
                | isDigit c -> unread t
                | c `notElem` ")]},∷" -> more (Con (name t) []) r
  _ -> ([], ts)
 where more v r = let (vs, r') = values r in (v : vs, r')

number :: String -> Integer
number = foldl (\n d -> 10 * n + toInteger (ord d - 48)) 0

-- | the items between commas, up to the closing bracket
list :: [String] -> ([V], [String])
list ts = case values ts of
  ([], _ : r) -> ([], r)
  (vs, "," : r) -> let (xs, r') = list r in (chain vs : xs, r')
  (vs, "∷" : r) -> let (xs, r') = list r in (tie (chain vs) xs, r')
  (vs, _ : r) -> ([chain vs], r)
  (vs, []) -> ([chain vs], [])

tie :: V -> [V] -> [V]
tie v (Many xs : r) = Many (v : xs) : r
tie v r = v : r

-- | a constructor and its fields, with the different names of the two sides
-- unified
chain :: [V] -> V
chain vs = case vs of
  [Con "pos" [], n] -> n
  [Con "negsuc" [], Num n] -> Num (negate n - 1)
  Con c [] : r | "tuple" `isPrefixOf` c, all isDigit (drop 5 c), not (null r) -> Tup r
  -- the plain function of a function printed with `partial` returns an outcome
  [Con "gives" [], v] -> v
  Con c [] : r -> Con c r
  [v] -> v
  v : _ -> unread ("something follows " ++ (case v of { Num n -> show n; Many _ -> "a list"; Tup _ -> "a tuple"; Con c _ -> c }))
  [] -> Tup []

-- `toLower`, `isAlphaNum`, and `isSpace` for a wide character use Unicode
-- tables, which the machine does not have
space :: Char -> Bool
space c = c `elem` " \n\t"

lower :: Char -> Char
lower c = if c >= 'A' && c <= 'Z' then toEnum (ord c + 32) else c

name :: String -> String
name s = case first (reverse (dropWhile (== '_') (takeWhile (/= '.') (reverse s)))) of { "some" -> "just"; "none" -> "nothing"; n -> n }
 where
  -- makes the same name as `word` and `lower` of codes.py do for AnTT, and
  -- leaves a name that is already in AnTT's form as it is: the capitals at the
  -- start become small, except the last of several if a small letter follows
  first w = case span (`elem` ['A' .. 'Z']) w of
    (big@(_ : _ : _), r@(c : _)) | c `elem` ['a' .. 'z'] -> map lower (take (length big - 1) big) ++ drop (length big - 1) big ++ r
    (big, r) -> map lower big ++ r

one :: String -> V
one s = case list (lexer s ++ [")"]) of { (v : _, _) -> v; _ -> Tup [] }

-- | The data types, from the lines that `start.sh` prints: the code, the type,
-- and each constructor with the codes of its fields.
types :: String -> [(String, String, [(String, [String])])]
types s = [(c, t, [(k, args (unwords fs)) | k : fs <- map words (cut "|" (drop 1 (dropWhile (/= "AnTT:") more)))]) | "own" : "type" : c : t : more <- map (words . filter (/= ',')) (lines s)]
 where cut b ws = case break (== b) ws of { (a, _ : r) -> unwords a : cut b r; (a, []) -> [unwords a] }

-- | splits a sequence of codes
args :: String -> [String]
args = go (0 :: Int) "" where
  go _ a [] = [reverse a | not (null a)]
  go 0 a (c : r) | space c = [reverse a | not (null a)] ++ go 0 "" r
  go k a (c : r) = go (if c == '(' then k + 1 else if c == ')' then k - 1 else k) (c : a) r

bare :: String -> String
bare ('(' : r) | (s, ")") <- splitAt (length r - 1) r = s
bare s = s

type Types = [(String, String, [(String, [String])])]

-- | a value at a code, in AnTT; `named` maps the names in the inputs to their
-- definitions
term :: [(String, String)] -> Types -> String -> V -> String
term named ts code v = case (args (bare code), v) of
  (_, Con k []) | Just t <- lookup k named -> "(" ++ t ++ ")"
  ("pure" : _, Con k []) -> "?no-line-for-" ++ k
  (["later", c], _) | ["to", c'] <- args (bare c) -> "(gives " ++ go c' v ++ ")"
  (["box", c], _) -> go c v
  (["any", _], Num n) -> show n
  ([c], Num n) | c `elem` ["whole", "int"] -> if n < 0 then "(negsuc " ++ show (negate n - 1) ++ ")" else "(pos " ++ show n ++ ")"
               | otherwise -> show n
  (["list", c], Many xs) -> if null xs then "[]" else "[ " ++ intercalate ", " (map (go c) xs) ++ " ]"
  (["maybe", c], Con "just" [x]) -> "(some " ++ go c x ++ ")"
  (["maybe", _], Con "nothing" []) -> "none"
  (["both", a, b], Tup [x, y]) -> "(" ++ go a x ++ ", " ++ go b y ++ ")"
  ([c], _) | [(k, fs)] <- [(k, fs) | (c', _, ks) <- ts, c == c', (k, fs) <- ks, name k == con, length fs == length xs] -> "(" ++ unwords (k : zipWith go fs xs) ++ ")"
   where (con, xs) = case v of { Con k ys -> (k, ys); Tup ys -> ("tuple" ++ show (length ys), ys); _ -> ("", []) }
  _ -> case v of { Con k [] -> k; _ -> "?no-value-of-this-code" }
 where go = term named ts

-- | The dictionary that a code requires, if it requires one. For a class of the
-- library it is that of `Natural`, with the methods in their order; other
-- classes are not supported.
dictionary :: Types -> String -> Maybe String
dictionary ts code = case [takeWhile (/= '_') c | (c, _, [("tuple", _)]) <- ts, c == code] of
  "eq" : _ -> Just eq
  "ord" : _ | [[l, e, g]] <- [map fst ks | (_, "Ordering", ks) <- ts] -> Just ("(" ++ intercalate ", " [eq, two ("cond (ltb x y) " ++ unwords [l, "(cond (eqb x y)", e, g ++ ")"]), two "ltb x y", two "leb x y", two "ltb y x", two "leb y x", two "cond (leb x y) y x", two "cond (leb x y) x y"] ++ ")")
  "num" : _ -> Just ("(" ++ intercalate ", " [two "gives (x + y)", two "cond (ltb x y) throws (gives (x - y))", two "gives (x * y)", "λ x. cond (eqb x 0) (gives 0) throws", "λ x. gives x"
    , "λ x. gives (cond (eqb x 0) 0 1)", "λ x. cond (ltb_ℤ x (pos 0)) throws (gives (positive_part x))"] ++ ")")
  c : _ -> Just ("?no-dictionary-of-" ++ c ++ "-for-numbers")
  [] -> Nothing
 where
  eq = "(" ++ two "eqb x y" ++ ", " ++ two "not (eqb x y)" ++ ")"
  two = ("λ x y. " ++)

inputs :: String -> [String]
inputs = filter (\l -> not (null l) && not ("--" `isPrefixOf` l) && null (given_ "haskell" l ++ given_ "antt" l)) . lines

-- | The definitions of the names in the inputs for one side: the lines `haskell
-- NAME = ..` or `antt NAME = ..`.
given_ :: String -> String -> [(String, String)]
given_ side s =[(n, drop 1 (dropWhile (/= '=') l)) | l <- lines s, w : n : "=" : _ <- [words l], w == side]

-- | The module Main, which applies the function to each input. The third
-- argument lists the types that have no `Show` instance yet, each as its
-- name, a slash and the number of its variables.
haskell :: String -> [String] -> [String] -> String -> String
haskell f modules shown given = unlines (["{-# LANGUAGE StandaloneDeriving, ExtendedDefaultRules, NoMonomorphismRestriction #-}", "module Main (main) where", "import Control.Exception", "import Numeric.Natural (Natural)"] ++ map ("import " ++) modules
  ++ ["default (Natural)"] ++ map derive shown ++ ["main :: IO ()", "main = do"]
  ++ ["  say (" ++ f ++ " " ++ i ++ ")" | i <- inputs given] ++ [" where"] ++ ["  " ++ n ++ " =" ++ t | (n, t) <- given_ "haskell" given] ++ ["  say :: Show a => a -> IO ()"
  , "  say x = putStrLn . either (\\e -> \"throws \" ++ takeWhile (/= '\\n') (show (e :: SomeException))) id =<< try (evaluate (let s = show x in length s `seq` s))"])
 where
  derive s = case break (== '/') s of
    (t, r) -> let vs = ["a" ++ show i | i <- [1 .. number (drop 1 r)]]
              in "deriving instance (" ++ intercalate ", " (map ("Show " ++) vs) ++ ") => Show (" ++ unwords (t : vs) ++ ")"

-- | The module Try, with `ok` and the result of the plain function for each
-- input; a type variable stands for the numbers. EQ is the text of the Eq
-- file, X the name of the plain function.
antt :: String -> String -> String -> String -> String -> String
antt eqName x eqFile shapes given = unlines
  ["mod Try where"
  , if open then "from Deep.Mono use As, Rs, names, shape\nfrom Deep.Program use program\nfrom Deep.Related program names As shape Rs use rel\nfrom Deep.Types use nat" else ""
  , "from Deep." ++ eqName ++ (if open then " (λ _. ℕ) (λ _. rel nat)" else "") ++ " use " ++ x ++ ", " ++ x ++ "_ok"
  , "from Deep.Outcome use Outcome, gives, on, throws", "from Prim.Native.Nat use suc, zero, ℕ, ◌%◌, ◌*◌, ◌+◌, ◌-◌, ◌/◌", "from native.Bool use eqb, leb, ltb"
  , "from RattleIntegers.Integer use eqb_ℤ, leb_ℤ, ltb_ℤ, negsuc, pos, positive_part, ℤ, ◌*ℤ◌, ◌+ℤ◌, ◌-ℤ◌", "from std.Bool use Bool, cond, false, not, true, ◌&&◌, ◌||◌"
  , "from std.List use List, [], ◌++◌, ◌∷◌", "from std.Option use Option, none, some"
  , if null own then "" else "from Deep.Own use " ++ intercalate ", " own, ""
  , "tried : List (Bool × (" ++ gives ++ "))"
  , "tried = [ " ++ calls ++ " ]"]
 where
  calls = intercalate ",\n    " ["(" ++ x ++ "_ok " ++ foldr (\a b -> "(" ++ a ++ ", " ++ b ++ ")") "_" as ++ ", " ++ unwords (x : as) ++ ")" | i <- inputs given, let as = arguments codes (case values (lexer i) of { (vs, []) -> vs; (_, r) -> unread (unwords r) })]
  open = any (\l -> any (\v -> ("mod " ++ eqName ++ " (" ++ v ++ " :") `isPrefixOf` l) ["Vars", "As"]) (lines eqFile)
  ts = types shapes
  -- only the names that occur in the calls: a type of the program can have a
  -- constructor with the same name as one in the lines above
  own = filter (`elem` words (map (\c -> if c `elem` "(),[]" then ' ' else c) (calls ++ " " ++ gives))) (nub (concat [t : map fst ks | (_, t, ks) <- ts, map fst ks /= ["tuple"]]))
  -- the arguments of the Core: the dictionaries, which are not written in
  -- Haskell, and those in the input
  arguments (c : cs) vs | Just d <- dictionary ts c = d : arguments cs vs
  arguments (c : cs) (v : vs) = term (given_ "antt" given) ts c v : arguments cs vs
  -- a constant has the input ()
  arguments [] (v : _) | v /= Tup [] = unread "one argument more than the function has"
  arguments _ _ = []
  statement k = unwords (concat (take 1 [words (unwords (l : takeWhile ((== " ") . take 1) r)) | l : r <- tails (lines eqFile), (k ++ " =") `isPrefixOf` l]))
  codes = let cs = arrows "⇒" (drop 2 (words (statement (x ++ "_type")))) in map unwords (take (length cs - 1) cs)
  gives = unwords (numbers (concat (take 1 (reverse (arrows "→" (words signature))))))
  numbers ws = case ws of  -- a type variable is written `Vars 0` or `As 0`
    w : n : r | (a, v) <- span (== '(') w, v `elem` ["Vars", "As"] -> (a ++ "ℕ" ++ dropWhile isDigit n) : numbers r
    w : r -> w : numbers r
    [] -> []
  signature = concat (take 1 [unwords (l : takeWhile ((== " ") . take 1) r) | l : r <- tails (lines eqFile), ("pub " ++ x ++ " :") `isInfixOf` l])
  arrows a = go (0 :: Int) [] where
    go _ b [] = [reverse b]
    go 0 b (w : r) | w == a = reverse b : go 0 [] r
    go k b (w : r) = go (k + length (filter (== '(') w) - length (filter (== ')') w)) (w : b) r

-- | AnTT's results for the inputs: for each, whether `ok` holds, and the value.
answers :: String -> [V]
answers anttSaid = case one anttSaid of { Many xs -> xs; _ -> [] }

-- | For each input on which the two results differ, both of them. Then the
-- number of inputs, and the number of those for which the theorem says
-- nothing, because `ok` is false or the plain function throws as GHC does.
differences :: String -> String -> String -> ([String], Int, Int)
differences given ghcSaid anttSaid = (concat (zipWith3 differ is gs as) ++ ["the number of answers differs from the number of inputs" | length gs /= length is || length as /= length is] ++ ["there are no inputs" | null is], length is, length [() | Tup [Con b _, v] <- as, b == "false" || v == Con "throws" []])
 where
  (is, gs) = (inputs given, lines ghcSaid)
  as = answers anttSaid
  differ i g a = case a of
    Tup [Con "true" _, v] | if "throws" `isPrefixOf` g then v /= Con "throws" [] else one g /= v -> ["DIFFERENT for " ++ i ++ ": GHC gives " ++ g ++ ", the plain function " ++ say v]
                          | otherwise -> []
    Tup [Con "false" _, _] -> []
    _ -> ["DIFFERENT for " ++ i ++ ": GHC gives " ++ g ++ ", and the answer does not say whether `ok` holds: " ++ say a]
  say v = case v of { Num n -> show n; Con c vs -> unwords (c : map inner vs); Many vs -> "[" ++ intercalate "," (map say vs) ++ "]"; Tup vs -> "(" ++ intercalate "," (map say vs) ++ ")" }
  inner v = case v of { Con _ (_ : _) -> "(" ++ say v ++ ")"; _ -> say v }
