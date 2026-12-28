-- | The matrix of tests. Its rows are the Haskell modules of codes.list, its
-- columns the steps of steps.list, and a cell is one name of a module in one
-- step. Pure; "Main" finds the files and runs the commands.
-- There is one matrix, and each row names where its spec comes from
-- ('Code'). If a cell needs something that only a person can write, such as a
-- theorem, and this is missing, the cell is a hole; holes.tsv has the number of
-- the holes and the reason.
module Matrix
  ( Code (..), classes, codes, misplaced, commands, Kind (..), signed, selectors, Opened, opened, kinds, otherKinds
  , Step (..), steps, stepOf, Facts (..), specified, facts, Cell (..), cells
  , Holes (..), holes, held, mark'
  , Refusal (..), refusals, refusedAs, apart, reasons, kindly, worstFirst, moved, ofIO, answered, against, chart
  , like, bars
  ) where

import Data.Bits (xor)
import Data.Char (isAlpha, isAlphaNum, isSpace, isUpper, ord)
import Data.List (intercalate, isInfixOf, isPrefixOf, isSuffixOf, partition, sort, sortOn, stripPrefix, tails)
import Data.Map.Strict (Map)
import Data.Map.Strict qualified as Map
import Data.Maybe (fromMaybe, isJust, listToMaybe, mapMaybe)
import Data.Set qualified as Set
import Ledger
import Numeric (showHex)
import Output
import Text.Read (readMaybe)

-- ---- the rows

-- | A row: the classes of its spec, its name, and its file, or for a program
-- from outside the word by which its step finds it. A module of properties
-- has the class of the spec that it is; any other row has the classes of the
-- modules of properties that are about it.
data Code = Code { class' :: [String], row :: Name, file :: FilePath } deriving (Eq, Ord, Show)

-- | The classes. @program@ is the spec that each program has, its input and
-- output exactly as they are, and is used where there is no other. The author
-- of a spec of the class @customer@ had not seen the code; the author of one
-- of the class @hardening@ had it in view.
classes :: [String]
classes = ["program", "customer", "hardening"]

-- | Several classes are joined by a @+@: a program can have specs of more than
-- one.
classesOf :: String -> Maybe [String]
classesOf s = if all (`elem` classes) cs && (cs == ["program"] || "program" `notElem` cs && length (Set.fromList cs) == length cs) then Just cs else Nothing
 where cs = go s; go t = case break (== '+') t of (a, _ : r) -> a : go r; (a, "") -> [a]

-- | The fields of a line of a list, separated by bars with a blank on each
-- side.
bars :: String -> [String]
bars s = case [(a, r) | (i, t) <- zip [0 ..] (tails s), Just r <- [stripPrefix " | " t], let a = take i s] of
  (a, r) : _ -> trim a : bars r
  [] -> [trim s]
 where trim = f . f where f = reverse . dropWhile isSpace

entries' :: String -> [[String]]
entries' s = [bars l | l <- lines s, take 1 l /= "#", any (not . isSpace) l]

-- | Whether a word matches a pattern in which @*@ stands for any characters; if
-- the first argument is true, for any except a slash.
like :: Bool -> String -> String -> Bool
like within = go
 where
  go ('*' : p) s = go p s || case s of c : r | not (within && c == '/') -> go ('*' : p) r; _ -> False
  go (a : p) (b : s) = a == b && go p s
  go p s = null p && null s

-- | The commands in codes.list, after a @=@, which print the rows that they
-- stand for.
commands :: String -> [String]
commands s = [c | [_, _, _, '=' : ' ' : c] <- entries' s]

-- | The rows given by codes.list, with lines @CLASS | PREFIX | NUMBER | FILES@,
-- and everything that is wrong with the list. If two lines have the same
-- file, the last one counts. A folder with a slash at its end stands for all
-- files below it.
--
-- A line with @none@ has, instead of the prefix, the reason why its files are
-- not rows: @needs MODULE@, for a module that they import and that is one of a
-- few that no program of the kit uses; @serves ROW@; @refused RULES@, where the
-- printer stops at the module; or @kind NAME@, where a run of tests/runs.list
-- tests them or uses them. Whether there is such a run is checked in "Main".
--
-- The arguments are the texts of all files of the kit, and the output of the
-- commands.
codes :: Map FilePath String -> Map String [String] -> String -> ([Code], [String])
codes texts said list = (rows', wrong')
 where
  ls = zip [0 :: Int ..] (entries' list)
  found = Map.fromList [(f, i) | (i, [_, _, _, fs]) <- ls, not ("= " `isPrefixOf` fs), p <- words fs, f <- if '*' `elem` p then filter (like True p) (Map.keys texts) else if "/" `isSuffixOf` p then filter (p `isPrefixOf`) (Map.keys texts) else [p]]
  of' i = [f | (f, j) <- Map.toList found, i == j]
  own (i, l) = case l of
    [s, p, _, '=' : ' ' : c] | s /= "none" -> [Code (known' s) (pre p ++ x) x | x <- fromMaybe [] (Map.lookup c said)]
    [s, p, _, _] | s /= "none" -> [Code (known' s) (pre p ++ base f) f | f <- of' i]
    _ -> []
  pre p = if p == "-" then "" else p
  known' = fromMaybe [] . classesOf
  rows' = concatMap own ls
  names = sort (map row rows')
  wrong' = concat
    [ ["not a line CLASS | PREFIX | NUMBER | FILES: " ++ unwords l | (_, l) <- ls, length l /= 4]
    , [s ++ " " ++ p ++ ": no class of a spec; the classes are " ++ unwords classes ++ ", with a + between two of them" | (_, [s, p, _, _]) <- ls, s /= "none", null (known' s)]
    , [s ++ " " ++ p ++ ": " ++ show k ++ " files, and the list says " ++ n | (i, [s, p, n, fs]) <- ls, let k = if "= " `isPrefixOf` fs then length (own (i, [s, p, n, fs])) else length (of' i), show k /= n]
    , [f ++ " has no line in the list" | f <- Map.keys texts, Map.notMember f found]
    , [f ++ " is not there" | f <- Map.keys found, take 1 f /= "$", Map.notMember f texts]
    , ["two rows of the name " ++ a | (a, b) <- zip names (drop 1 names), a == b]
    , [f ++ ": " ++ why | (i, ["none", w, _, _]) <- ls, f <- of' i, Just why <- [case words w of
        ["needs", m] | m `notElem` foreign' -> Just ("the import of this module is not a reason to have no row: " ++ m)
                     | m `notElem` imports (fromMaybe "" (Map.lookup f texts)) -> Just ("it does not import " ++ m)
                     | otherwise -> Nothing
        ["serves", r] -> if r `elem` names then Nothing else Just ("there is no row " ++ r)
        ["refused", "RULES"] -> if "{-# RULES" `isInfixOf` fromMaybe "" (Map.lookup f texts) then Nothing else Just "it has no rule by hand that would stop the printer"
        ["kind", _] -> Nothing
        _ -> Just ("this is no reason for having no row: " ++ w)]] ]
  foreign' = ["GHC.Plugins", "Test.QuickCheck", "Test.QuickCheck.Gen", "Language.Haskell.TH", "Test.Tasty"]

base :: FilePath -> String
base f = let b = reverse (takeWhile (/= '/') (reverse f)) in if ".hs" `isSuffixOf` b then take (length b - 3) b else b

imports :: String -> [String]
imports s = [m | l <- lines s, "import" : ws <- [words l], m : _ <- [dropWhile (`elem` ["qualified", "{-#", "SOURCE", "#-}"]) ws]]

-- ---- the names of a module

-- | The kind of a name with its newtypes and synonyms expanded: a function has
-- an argument, 'Io' a state, however many arguments it has.
data Kind = Function | Constant | Io deriving (Eq, Ord)

instance Show Kind where show = \case Function -> "function"; Constant -> "constant"; Io -> "io"

-- | A text without its comments.
bare :: String -> String
bare = go
 where
  go s = case s of
    '{' : '-' : r | take 1 r /= "#" -> ' ' : inside (1 :: Int) r
    '-' : '-' : r | next : _ <- dropWhile (== '-') r ++ "\n", next `notElem` symbols -> go (dropWhile (/= '\n') r)
    '"' : r -> '"' : text' r
    '\'' : '"' : '\'' : r -> "'\"'" ++ go r
    c : r | c `elem` symbols -> let (a, b) = span (`elem` symbols) s in a ++ go b
          | otherwise -> c : go r
    "" -> ""
  text' s = case s of '\\' : c : r -> '\\' : c : text' r; '"' : r -> '"' : go r; c : r -> c : text' r; "" -> ""
  inside n s = case s of '-' : '}' : r -> if n == 1 then go r else inside (n - 1) r; '{' : '-' : r -> inside (n + 1) r; '\n' : r -> '\n' : inside n r; _ : r -> inside n r; "" -> ""
  symbols = "!#$%&*+./<=>?@\\^|-~:"

-- | The parts of a module, each a line that begins at the margin and the lines
-- after it that do not.
parts :: String -> [String]
parts = go . dropWhile blank . lines . bare
 where
  go = \case [] -> []; l : ls -> let (a, b) = break (\x -> not (blank x) && not (isSpace (head' x))) ls in unlines (l : a) : go b
  blank = all isSpace; head' x = case x of c : _ -> c; "" -> ' '

-- | The words of a type or of a line, with each bracket and each comma
-- separate.
tokens :: String -> [String]
tokens s = case dropWhile isSpace s of
  "" -> []
  c : r | c `elem` "()[],{};`" -> [c] : tokens r
        | isAlpha c || c == '_' -> let (a, b) = span (\x -> isAlphaNum x || x `elem` "_'.#") (c : r) in a : tokens b
        | otherwise -> let (a, b) = break (\x -> isSpace x || isAlphaNum x || x `elem` "()[],{};`_") (c : r) in if a == "" then [c] : tokens r else a : tokens b

-- | The names with a signature at the margin, each with its type.
signed :: String -> [(Name, [String])]
signed s = [(n, t) | p <- parts s, (ns, "::" : t) <- [break (== "::") (tokens p)], Just xs <- [listed ns], n <- xs]
 where
  listed ns = case ns of
    "foreign" : "import" : r | n : _ <- reverse r -> Just [n]
    "(" : o : ")" : r -> more o r
    n : r | isName n -> more n r
    _ -> Nothing
  more n r = case r of [] -> Just [n]; "," : r' -> (n :) <$> listed r'; _ -> Nothing
  isName n = not (isUpper (firstOf n)) && (isAlpha (firstOf n) || firstOf n == '_') && n `notElem` ["type", "pattern", "foreign", "default", "data"]
  firstOf n = case n of c : _ -> c; "" -> ' '

-- | The fields of records: GHC generates a function for each, which is not
-- written in the text, so it is not a cell.
selectors :: String -> [Name]
selectors s = [n | p <- parts s, w : ts <- [tokens p], w `elem` ["data", "newtype"], n <- of'' False ts]
 where
  of'' inside ts = case ts of
    "{" : r -> of'' True r
    "}" : r -> of'' False r
    t : r | inside, isLow t, (ns, "::" : _) <- span (\x -> isLow x || x == ",") ts, t `elem` ns -> t : of'' inside r
          | otherwise -> of'' inside r
    [] -> []
  isLow x = case x of c : _ -> (isAlpha c || c == '_') && not (isUpper c); "" -> False

-- | The names that are bound at the margin without a signature. The text
-- does not give their kind for certain: with arguments a name counts as a
-- function.
unsigned :: String -> [(Name, Kind)]
unsigned s = [(n, if take 1 (if w == "(" then drop 2 r else r) `elem` [["="], ["|"]] then Constant else Function) | p <- parts s, ts@(w : r) <- [tokens p], w `notElem` words', "=" `elem` r || "|" `elem` r, "::" `notElem` takeWhile (`notElem` ["=", "|"]) r, Just n <- [defines ts], n `Set.notMember` have]
 where have = Set.fromList (map fst (signed s))
       words' = ["{", "type", "newtype", "data", "class", "instance", "import", "module", "infixl", "infixr", "infix", "deriving", "default", "foreign", "pattern"]

-- | The name that a line at the margin defines, if it defines one: an operator,
-- or a name in backquotes, can come after its first argument.
defines :: [String] -> Maybe Name
defines ts = listToMaybe ([o | "(" : o : ")" : _ <- [ts], operator o] ++ between (0 :: Int) (takeWhile (`notElem` ["=", "|"]) ts) ++ [n | n@(c : _) <- take 1 ts, isAlpha c || c == '_', not (isUpper c)])
 where
  between n = \case
    "`" : o : "`" : _ | n == 0 -> [o]
    -- the signs of a pattern, and those after a literal
    x : r | n == 0 && operator x && x `notElem` ["!", "~", "@", "#", "##"] -> [x]
          | otherwise -> between (n + (if x `elem` ["(", "["] then 1 else if x `elem` [")", "]"] then -1 else 0)) r
    [] -> []
  operator o = not (null o) && not (any (\c -> isAlphaNum c || c `elem` "_()[],{};`\"'") o)

-- | All names that a module binds at the margin.
named' :: String -> [Name]
named' s = map fst (signed s) ++ map fst (unsigned s)

-- | The names whose kind in the Core, by the lines @NAME KIND@ that `take`
-- leaves, differs from that in the text, where the text gives it for certain.
otherKinds :: String -> [(Name, Kind)] -> String -> [String]
otherKinds s ns core = [n ++ " is of the kind " ++ show k ++ " by the text, and " ++ k' ++ " by the Core" | l <- lines core, [n, k'] <- [fields' l], n `elem` map fst (signed s), Just k <- [lookup n ns], show k /= k']

-- | For a synonym what it stands for, for a newtype the type of its field.
type Opened = Map String [String]

opened :: String -> Opened
opened s = Map.fromList [d | p <- parts s, w : r <- [tokens p], w `elem` ["type", "newtype"], (h : _, "=" : t) <- [break (== "=") r], Just d <- [(,) h <$> field w t]]
 where
  field w t = if w == "type" then Just t else case drop 1 t of
    "{" : _ : "::" : u -> Just (takeWhile (/= "}") u)
    u -> Just (takeWhile (/= "deriving") u)

-- | The kind of each name with a signature, by the types of this text and,
-- after these, of others that it may see. 'loop/survey.py' determines it from
-- the Core, and the two have to agree.
kinds :: Opened -> String -> [(Name, Kind)]
kinds others s = [(n, kind' (50 :: Int) t) | (n, t) <- signed s] ++ Map.toList (Map.fromList (unsigned s))
 where
  known' = opened s `Map.union` others
  kind' 0 _ = Constant
  kind' k t = case at "->" (last (at "=>" (dropForall t))) of
    ts@(_ : _ : _) -> if kind' k (last ts) == Io then Io else Function
    [u] | "(" : r <- u, Just i <- closed r -> kind' (k - 1) i
        | c : _ <- u, Just t' <- Map.lookup c known' -> kind' (k - 1) t'
        | c : _ <- u, c `elem` ["IO", "ST"] -> Io
        | c : _ <- u, c `elem` ["ShowS", "ReadS", "StateT", "State", "ReaderT", "Reader"] -> Function
    _ -> Constant
  -- the dot may be attached to the last variable, and an arrow in its place
  -- takes a type
  dropForall t = case t of "forall" : r -> dropForall (go (0 :: Int) r); _ -> t
   where go n = \case [] -> []; x : r | n == 0 && ("." `isSuffixOf` x || x == "->") -> r | otherwise -> go (n + depth x) r
  closed r = if not (null r) && last r == ")" && length (at "," i) == 1 && flat i then Just i else Nothing where i = init r
  flat = go (0 :: Int) where go n = \case [] -> True; x : r | x == ")" && n == 0 -> False | otherwise -> go (n + depth x) r
  depth x = if x `elem` ["(", "["] then 1 else if x `elem` [")", "]"] then -1 else 0
  at sign = go (0 :: Int) [] where
    go n a ts = case ts of
      [] -> [reverse a]
      x : r | x == sign && n == 0 -> reverse a : go n [] r
            | otherwise -> go (n + depth x) (x : a) r

-- ---- the steps

-- | A line of steps.list: @*@ for all rows, or the prefix of some; the name;
-- the words for its cells; the least number of compared values with which a
-- cell can pass; and the command, which gets the row and its file. Without
-- cells the step does not apply there, and 'command' is the reason. The
-- command @?@ stands for one that has not been written yet.
data Step = Step { for' :: String, step :: String, wants :: [String], least :: Int, command :: String } deriving (Eq, Show)

steps :: String -> Either String [Step]
steps s = mapM (\case
  [f, n, "-", "-", why] | why /= "" -> Right (Step f n [] 0 why)
  [f, n, w, l, c] | Just k <- readMaybe l, not (null (words w)), c /= "", all known' (words w) -> Right (Step f n (words w) k c)
  l -> Left ("not a line FOR | STEP | CELLS | LEAST | COMMAND: " ++ unwords l)) (entries' s) >>= \ss ->
    case [n | (n, m) <- zip (sort [for' x ++ " " ++ step x | x <- ss]) (drop 1 (sort [for' x ++ " " ++ step x | x <- ss])), n == m] of n : _ -> Left ("two lines for " ++ n); [] -> Right ss
 where known' w = let (k, f) = break (`elem` "?~") w in k `elem` ["function", "constant", "io", "theorem", "property", "version", "allowed"] && drop 1 f `elem` ["", "theorem", "property", "version", "settled", "never"]

-- | The step of this name for a row: the line with the longest prefix that
-- matches.
stepOf :: [Step] -> Code -> String -> Maybe Step
stepOf ss c n = snd <$> listToMaybe (sortOn (negate . fst) [(length p, s) | s <- ss, step s == n, let p = if for' s == "*" then "" else for' s, p `isPrefixOf` row c])

-- | What people have written for a row. The names in 'theorems' and 'named'
-- are functions of the row that have a theorem, or that a property is about;
-- 'changed' are those that a wrong version changes; 'allowed' are the
-- versions that are right too; and 'settled' are the functions that have such
-- a version, or a line @-- fixed: @ that says why there is only one right
-- answer, which `changed` requires for those that a property is about. The
-- theorems of 'conditional' hold only under claims about other functions that
-- have not been proved. 'origin' has the class of the spec for each property
-- and version.
data Facts = Facts { theorems, conditional, properties, versions, allowed, named, changed, settled :: [Name], origin :: Map Name String } deriving (Eq, Show)

-- | The modules of properties that are about a program, each with the name
-- by which its files are found. The first argument has the lines of
-- @checked/properties/of.sh@, for those whose name is not that of their
-- program.
specified :: String -> [Code] -> Code -> [(String, Code)]
specified others all' c = [(b, p) | any (`isPrefixOf` file c) ["checked/programs/", "scenarios/"], p <- filter ((== ("scenarios/" `isPrefixOf` file c)) . ("props/ten/" `isPrefixOf`) . row) all', "props/" `isPrefixOf` row p, let b = take (length (base (file p)) - 5) (base (file p)), fromMaybe b (lookup b others') == base (file c)]
 where others' = [(a, b) | [a, b] <- map words (lines others)]

-- | The facts of a row, from the texts of the kit: @checked/proofs.list@,
-- the properties with the marks above them, and the wrong versions;
-- @checked/properties/of.sh@ has the programs of the properties that have
-- another name.
facts :: Map FilePath String -> [Code] -> Code -> Facts
facts texts all' c = Facts (map fst theorem ++ provedProperties) [n | (n, True) <- theorem] (map fst ps) (names vs) (names free) (filter (`Set.member` speaks) own) (changes vs)
  (nub' (changes free ++ [f | (_, _, props) <- specs, l <- lines props, Just r <- [stripPrefix "-- fixed: " l], let f = takeWhile (/= ':') r, f `elem` own, f `Set.member` speaks])) (Map.fromList (ps ++ [(n, k) | (n, k, _) <- vs ++ free]))
 where
  text' f = fromMaybe "" (Map.lookup f texts)
  mine = text' (file c); own = named' mine
  -- trees: a name of another module than that of the line comes after the name
  -- of that module and a colon
  trees = [(normal ("checked/programs/" ++ m ++ ".hs"), (takeWhile (not . isPrefixOf "#") ns, drop (length ns - 1) ns == ["conditional"])) | l <- lines (text' "checked/proofs.list"), take 1 l /= "#", _ : m : ns <- [words l]]
  theorem = Map.toList (Map.fromList [(n, k) | (f, (ns, k)) <- trees, x <- ns, let { (a, b) = break (== ':') x; (g, n) = if b == "" || not (isUpper' a) then (f, x) else (folder f ++ a ++ ".hs", drop 1 b) }, g == file c])
  isUpper' a = case a of h : _ -> isUpper h; "" -> False
  provedProperties = if any ((== file c) . fst) trees && "Props" `isSuffixOf` base (file c) then unmarked (lines mine) else []
  unmarked ls = case ls of
    l : r | any (`isPrefixOf` l) ["-- not proved: ", "-- refuted"] -> unmarked (drop 1 (dropWhile (not . isPrefixOf "p_") r))
          | "p_" `isPrefixOf` l, [(n, _)] <- signed l -> n : unmarked r
          | otherwise -> unmarked r
    [] -> []
  specs = [(b, concat (take 1 (class' p)), text' (file p)) | (b, p) <- specified (text' "checked/properties/of.sh") all' c]
  ps = [(n, k) | (_, k, props) <- specs, (n, _) <- signed props, "p_" `isPrefixOf` n]
  -- a name that the module of properties binds itself is not a name of the
  -- program, which then does not export it
  speaks = Set.fromList (concat [filter (`notElem` bound p ++ named' props) (tokens p) | (_, _, props) <- specs, p <- parts props, take 1 (tokens p) `notElem` [["import"], ["module"]], null (signed p)])
  vs = versionsIn "wrong"; free = versionsIn "allowed"; names v = [n | (n, _, _) <- v]; changes v = nub' (concat [ns | (_, _, ns) <- v])
  versionsIn d = [(n, k, if ".hs" `isSuffixOf` at' then own else touched mine at') | (b, k, _) <- specs, l <- lines (text' ("checked/properties/" ++ d ++ "/" ++ b ++ ".txt")), n : at' : _ <- [fields' l]]
  nub' = Set.toList . Set.fromList
  folder f = reverse (dropWhile (/= '/') (reverse f))

-- | The rows whose class is not that of the specs about them, and what is
-- written twice for one program, or for a theorem that is not there. A row
-- that no spec is about is of the class @program@.
misplaced :: Map FilePath String -> [Code] -> [String]
misplaced texts all' = excused ++ concat
  [ if "props/" `isPrefixOf` row c then [row c ++ ": a module of properties is a spec of one class, customer or hardening" | class' c `notElem` [["customer"], ["hardening"]]]
      else [row c ++ ": codes.list has it in the class " ++ intercalate "+" (class' c) ++ ", and " ++ (if null specs then "no module of properties speaks of it" else unwords (map (row . snd) specs) ++ " is of " ++ intercalate "+" is) | null (class' c) || sort (class' c) /= is]
        ++ [row c ++ ": two of the name " ++ a | (a, b) <- zip names (drop 1 names), a == b]
  | c <- all', let { fs = facts texts all' c; specs = specified others all' c; is = if null specs then ["program"] else Set.toList (Set.fromList (concatMap (class' . snd) specs)); names = sort (properties fs ++ versions fs ++ allowed fs) } ]
  ++ [row p ++ " does not mention any row" | p <- all', "props/" `isPrefixOf` row p, p `notElem` concat [map snd (specified others all' c) | c <- all']]
 where
  others = fromMaybe "" (Map.lookup "checked/properties/of.sh" texts)
  -- the calls that a theorem leaves out, for the step `ok`: only the step can
  -- check that the number is right
  outside = [n | l <- lines (fromMaybe "" (Map.lookup "tests/outside.tsv" texts)), take 1 l /= "#", n : _ <- [fields' l], n /= ""]
  proved = Set.fromList [row c ++ "." ++ n | not (null outside), c <- all', n <- theorems (facts texts all' c)]
  excused = ["tests/outside.tsv has " ++ n ++ ", which has no theorem" | n <- outside, n `Set.notMember` proved] ++ ["tests/outside.tsv has two lines for " ++ a | let ns = sort outside, (a, b) <- zip ns (drop 1 ns), a == b]

-- | A path with each @..@ resolved.
normal :: FilePath -> FilePath
normal = go [] . split' where
  go a = \case ".." : r | _ : a' <- a -> go a' r; x : r -> go (x : a) r; [] -> foldr1 (\x y -> x ++ "/" ++ y) (reverse a)
  split' s = case break (== '/') s of (x, _ : r) -> x : split' r; (x, "") -> [x]

fields' :: String -> [String]
fields' s = case break (== '\t') s of (a, _ : r) -> a : fields' r; (a, "") -> [a]

-- | What a part of a module binds, in an argument, a pattern or a definition:
-- such a name is there not a name of the program. The scopes inside the part
-- are not distinguished, so a function that the part also uses can be missed:
-- then `changed` reports a name that is not a cell, which is red.
-- The part is read a line at a time. A pattern begins after the last word that
-- can come before a pattern, and for a generator also after the last comma or
-- bar outside of brackets. If it is not that of a generator, it ends before the
-- first bar, after which there are guards.
bound :: String -> [Name]
bound p = nub' (lambdas (tokens p) ++ concat [names (pattern' b a) | l <- lines p, (a, b : _) <- splits (tokens l), b `elem` ["=", "<-", "->"], "::" `notElem` a])
 where
  nub' = Set.toList . Set.fromList
  names = filter (\n -> any isAlpha (take 1 n) && not (isUpper' n))
  isUpper' n = any isUpper (take 1 n)
  begins = ["let", "where", "of", "{", ";", "do", "in", "then", "else", "\\"]
  pattern' b a
    | b == "<-" = generator (0 :: Int) (reverse a)
    | otherwise = case break (`elem` begins ++ ["=", "->"]) (reverse a) of
        -- after another one on this line there is an expression
        (_, y : _) | y `notElem` begins -> []
        (x, _) -> takeWhile (/= "|") (reverse x)
  generator n = \case
    x : r | x `elem` begins ++ ["=", "->", "<-"] || n == 0 && x `elem` [",", "|", "(", "["] -> []
          | otherwise -> x : generator (if x `elem` [")", "]"] then n + 1 else if x `elem` ["(", "["] then n - 1 else n) r
    [] -> []
  lambdas = \case "\\" : r -> let (a, b) = break (== "->") r in names a ++ lambdas b; _ : r -> lambdas r; [] -> []
  splits ts = [splitAt i ts | i <- [0 .. length ts]]

-- | The names at the margin whose texts a wrong version changes, by the place
-- in its line: a text of the program, or @\@LINES:WORD@. A text in an
-- instance or a type belongs to no name.
touched :: String -> String -> [Name]
touched s place = Set.toList (Set.fromList (mapMaybe (\i -> concat' [n | (_, n) <- take 1 (reverse (takeWhile ((<= i) . fst) starts))]) at'))
 where
  own = named' s; concat' = \case [n] -> n; _ -> Nothing
  -- a remark at the margin does not begin a definition, so the lines are taken
  -- without their remarks
  starts = [(i, defines (tokens l) >>= \n -> if n `elem` own then Just n else Nothing) | (i, l) <- zip [1 :: Int ..] (lines (bare s)), c : _ <- [l], not (isSpace c)]
  at' = case place of
    '@' : r | (a, ':' : _) <- break (== ':') r -> mapMaybe readMaybe (words (map (\c -> if c == ',' then ' ' else c) a))
    _ -> [length (filter (== '\n') before) + 1 | (before, t) <- zip (inits' s) (tails s), place `isPrefixOf` t]
  inits' x = [take i x | i <- [0 .. length x]]

-- | A cell: its name in the row, and whether it is a hole.
data Cell = Cell { cell :: Name, open :: Bool } deriving (Eq, Ord, Show)

-- | The cells of a row in a step. A word of the step is a kind of names; or
-- @KIND?FACT@, for names that are cells where the fact has been written and
-- holes elsewhere; or @KIND~FACT@, for names that are holes where it has not
-- been written, and not cells of this step elsewhere.
cells :: Facts -> [(Name, Kind)] -> Step -> [Cell]
cells fs ns s = Set.toList (Set.fromList (concatMap of' (wants s)))
 where
  of' w = case break (`elem` "?~") w of
    (k, "") -> [Cell n False | n <- names k]
    (k, '?' : f) -> [Cell n (n `notElem` fact f) | n <- names k]
    (k, _ : f) -> [Cell n True | n <- names k, n `notElem` fact f]
  names k = case k of "theorem" -> theorems fs; "property" -> properties fs; "version" -> versions fs; "allowed" -> allowed fs; _ -> [n | (n, x) <- ns, show x == k]
  fact f = case f of "theorem" -> theorems fs; "property" -> named fs; "version" -> changed fs; "settled" -> settled fs; _ -> []

-- ---- the holes

-- | A line of holes.tsv: the steps; the row, a prefix of rows or a class of
-- specs; how many holes each of the steps has there, with a mark of their
-- names; and why they are open.
data Holes = Holes { in' :: [String], where' :: String, many :: String, reason :: String } deriving (Eq, Show)

holes :: String -> Either String [Holes]
holes s = mapM (\l -> case fields' l of
  [a, r, n, w] | all (any (not . isSpace)) [a, r, n, w] -> Right (Holes (commas a) r n w)
  _ -> Left ("not a line STEPS ROW NUMBER REASON: " ++ l)) [l | l <- lines s, take 1 l /= "#", l /= ""]
 where commas x = case break (== ',') x of (a, _ : r) -> a : commas r; (a, "") -> [a]

-- | The number of names and a mark computed from them, so that a name that is
-- gained and one that is lost do not cancel out.
mark' :: [Name] -> String
mark' ns = show (length ns) ++ ":" ++ showHex (foldl (\h c -> ((h `xor` ord c) * 16777619) `mod` 65536) 40389 (unlines (sort ns))) ""

-- | The holes, each with its step and row, at the line that counts for it:
-- that of the row, else that of the longest prefix, else that of its class,
-- else that for all. Then what is wrong: a line with another number, a line
-- without holes, and holes without a line.
held :: (Name -> [String]) -> [Holes] -> [(String, Name, Name)] -> ([(Holes, [(String, Name, Name)])], [String])
held classOf hs all' = (found, wrong')
 where
  fits h (s, r, _) = s `elem` in' h && weight h r > 0
  weight h r | w == r || "/" `isSuffixOf` w && w `isPrefixOf` r = 2 + length w | w `elem` classOf r = 2 | w == "*" = 1 | otherwise = 0 where w = where' h
  best x@(_, r, _) = listToMaybe (sortOn (\(i, h) -> (negate (weight h r), i)) [(i, h) | (i, h) <- zip [0 :: Int ..] hs, fits h x])
  at' = Map.fromListWith (flip (++)) [(fst <$> best x, [x]) | x <- all']
  found = [(h, fromMaybe [] (Map.lookup (Just i) at')) | (i, h) <- zip [0 ..] hs]
  wrong' = [concat [s, " ", where' h, ": holes.tsv has ", many h, ", and there are ", now] | (h, xs) <- found, s <- in' h, let now = mark' [r ++ "." ++ n | (t, r, n) <- xs, t == s], now /= many h]
    ++ [s ++ "." ++ r ++ "." ++ n ++ " is not written, and holes.tsv has no line for it" | (s, r, n) <- fromMaybe [] (Map.lookup Nothing at')]

-- ---- the verdicts

-- | A line of refusals.list: a step, a kind of refusal, and the words by which
-- it is recognized, where @*@ stands for any characters.
data Refusal = Refusal { of' :: String, called, saying :: String } deriving (Eq, Show)

refusals :: String -> Either String [Refusal]
refusals s = mapM (\case [a, b, c] | all (/= "") [a, b, c] -> Right (Refusal a b c); l -> Left ("not a line STEP | KIND | WORDS: " ++ unwords l)) (entries' s)

-- | The kind of a refusal in a step, by its words: that of the first line that
-- matches.
refusedAs :: [Refusal] -> String -> String -> [String]
refusedAs rs s w = take 1 [called r | r <- rs, of' r == s, like False ('*' : saying r ++ "*") w]

-- | The separate reasons in a refusal of a step: @take@ joins reasons with a
-- semicolon, most of them texts with bars, and @run@ joins differences with
-- @; and @. In other texts a semicolon does not separate reasons.
reasons :: String -> String -> [String]
reasons s w = if s == "take" && '|' `notElem` w then [w] else apart (between s) w

between :: String -> String
between s = if s == "take" then "; " else "; and "

apart :: String -> String -> [String]
apart sep t = case [(take i t, drop (length sep) r) | (i, r) <- zip [0 ..] (tails t), sep `isPrefixOf` r] of (a, r) : _ -> a : apart sep r; [] -> [t]

-- | The kinds of all reasons in a refusal, in the order of the list; a reason
-- of no kind counts as itself.
allKinds :: [Refusal] -> String -> String -> [String]
allKinds rs s w = [called r | r <- rs, of' r == s, called r `Set.member` found] ++ Set.toList (Set.filter ("? " `isPrefixOf`) found)
 where found = Set.fromList (concat [if null ks then ["? " ++ p] else ks | p <- reasons s w, let ks = refusedAs rs s p])

-- | The words of a refusal with its kinds in front, for a table, which cuts the
-- words: a mark has to keep the kinds for which it was given. If any reason
-- is of no kind, the words stay as they are. A value that differs from GHC's
-- is of no kind, whatever else is reported beside it.
kindly :: [Refusal] -> String -> String -> String
kindly rs s w = if any worst (reasons s w) then worstFirst s w else if null ks || any ("? " `isPrefixOf`) ks then w else "{" ++ intercalate "; " ks ++ "} " ++ w where ks = allKinds rs s w

-- | Puts a value that differs from GHC's before the other reasons of a failure,
-- since 'worst' looks for it there.
worstFirst :: String -> String -> String
worstFirst s w = intercalate (between s) (uncurry (++) (partition worst (reasons s w)))

-- | Whether a refusal in a step, by its words, is of another kind than those
-- that were marked with these words. If one of the two is of no kind,
-- other words are another refusal. Marks in expected.tsv are handled by
-- 'asForeseen' and not here.
moved :: [Refusal] -> String -> String -> String -> Bool
moved rs s before now = if unknown a || unknown b then words before /= words now else any (`notElem` a) b
 where a = kindsOf rs s before; b = kindsOf rs s now; unknown ks = null ks || any ("? " `isPrefixOf`) ks

-- | The kinds of a refusal in a table, from the words that 'kindly' puts in
-- front, if they are there.
kindsOf :: [Refusal] -> String -> String -> [String]
kindsOf rs s t = case t of '{' : r | (ks, '}' : _) <- break (== '}') r -> apart "; " ks; _ -> allKinds rs s t

-- | Whether @take@ refuses a function because of its type, which is that of
-- @IO@ or @ST@, by the words in its table: for a program of nofib nothing
-- else here shows which names these are, and they are not cells of the steps
-- that call a function. It is the first kind of refusals.list, so that no
-- table cuts it off.
ofIO :: [Refusal] -> String -> Bool
ofIO rs w = take 1 (kindsOf rs "take" w) == take 1 (refusedAs rs "take" "|IO and state|its type")

-- | The output of the command of a step for a row, as verdicts of its cells; or
-- the reason why none of them counts: the command did not end well, or not
-- with the line @end STEP ROW NUMBER@ that has the number of its verdicts; a
-- cell has no verdict; or a name has one that is not a cell. Verdicts for the
-- names in the first list are ignored.
-- The cells are @Nothing@ if they are not known before, as those of nofib. A
-- pass counts only with a number in front that is not below the least one;
-- @all@ is for a type that has fewer values, but not for one of which none was
-- compared.
answered :: [Name] -> Step -> Code -> Maybe [Name] -> Maybe String -> String -> Either String (Map Name Verdict)
answered idle s c cs bad said'
  | Just why <- bad = Left why
  | listToMaybe (reverse (filter (/= "") ls)) /= Just (tabbed ["end", step s, row c, show (length mine)]) = Left ("the step did not finish: its last line is not `end " ++ unwords [step s, row c, show (length mine)] ++ "`")
  | n : _ <- doubled = Left ("two verdicts for " ++ n)
  | Just xs <- cs, "printed" `notElem` xs, Just (Failed w) <- lookup "printed" mine = Left ("the module is not printed: " ++ w)
  | Just xs <- cs, n : _ <- filter (\n -> n `notElem` xs ++ idle && unnumbered n `notElem` idle) (map fst mine) = Left ("it has a verdict for " ++ n ++ ", which is not a cell of this step")
  | Just xs <- cs, n : _ <- filter (`Map.notMember` got) xs = Left ("it says nothing about " ++ n)
  | otherwise = Right got
 where
  -- the second of two fields with one name is printed as `x_2`
  unnumbered n = case break (== '_') (reverse n) of (k@(_ : _), '_' : r) | all (`elem` ['0' .. '9']) k -> reverse r; _ -> n
  ls = lines said'
  mine = [(n, v) | (k, x, v) <- rows (step s) said', k == step s, Just n <- [stripPrefix (row c ++ ".") x]]
  got = Map.mapWithKey enough (Map.fromList [(n, v) | (n, v) <- mine, maybe True (n `elem`) cs])
  doubled = let ns = sort (map fst mine) in [a | (a, b) <- zip ns (drop 1 ns), a == b]
  whys = Map.fromList [(n, concat (take 1 more)) | l <- ls, k : x : "passed" : more <- [fields' l], k == step s, Just n <- [stripPrefix (row c ++ ".") x]]
  enough n v = case words (fromMaybe "" (Map.lookup n whys)) of
    _ | v >= Foreseen "" "" || least s == 0 -> v
    "all" : w : _ | w /= "0" -> v
                  | otherwise -> few "0"
    w : _ | maybe False (>= least s) (readMaybe w) -> v
          | otherwise -> few w
    [] -> few "it does not say how many"
  few w = Failed ("too few are compared: " ++ w ++ ", and the least is " ++ show (least s))

-- | Compares the columns: verdicts of one name that cannot both be right,
-- whatever is wrong with it.
--
-- A theorem that is on the list counts as a pass of @proof@, since one that is
-- not proved is red there. The exception is a theorem under a condition, since
-- what the kit does not support is then in the condition.
--
-- Three pairs that look similar are not contradictions: @run@ fails and @wrong@
-- passes, since @wrong@ never uses the machine; @loop@ passes and @run@ fails,
-- since their inputs differ; and @loop@ supports a library loop without a hand
-- file, with an empty one.
--
-- The arguments are the kinds of refusal, and the rows with all their
-- functions, including those without a spec.
against :: [Refusal] -> [(Code, [Name], Facts)] -> (Code -> String -> Name -> Maybe Entry) -> [String]
against refs rs entry = [concat [row c, ".", n, ": ", why, ", and `take` says that the kit does not support it: ", said e] | (c, ns, fs) <- rs, (why, xs) <- claims c ns fs, n <- xs, Just e <- [entry c "take" n], not (passes e)]
 where claims c ns fs = [("it has a theorem", filter (`notElem` conditional fs) (theorems fs)), ("it closes in `loop`", [n | n <- ns, n `notElem` theorems fs, maybe False passes (entry c "loop" n), maybe True (not . unwritten . said) (entry c "take" n)])]
       unwritten w = let ks = kindsOf refs "take" w in not (null ks) && all (`elem` refusedAs refs "take" "library|library loop without a hand file|") ks

tabbed :: [String] -> String
tabbed = intercalate "\t"

-- ---- the map

-- | The map of the matrix: a line for each step and a column for each group of
-- rows of a class, with the numbers of the cells that pass, that fail, that
-- have no verdict yet, and of the holes. A row with specs of two classes is
-- in the columns of both: its properties and versions each in that of their
-- class, and all its other cells in the first.
chart :: [((String, String), [Code])] -> [String] -> (Code -> Name -> Maybe String) -> (Code -> String -> Maybe [Cell]) -> (Code -> String -> Name -> Maybe Entry) -> [[String]]
chart groups ss originOf cells' entry = ("spec" : map (fst . fst) groups) : ("" : map (snd . fst) groups) : ["rows" : map (show . length . snd) groups] ++ [n : [one k n cs | ((k, _), cs) <- groups] | n <- ss]
 where
  one k n cs = case [(c, [x | x <- xs, fromMaybe (concat (take 1 (class' c))) (originOf c (cell x)) == k]) | c <- cs, Just xs <- [cells' c n]] of
    [] -> "."
    ds -> let { es = [(entry c n (cell x), open x) | (c, xs) <- ds, x <- xs]; count f = length (filter f es)
              ; passed' = count (\(e, o) -> not o && maybe False passes e); failed' = count (\(e, o) -> not o && maybe False (not . passes) e); none = count (\(e, o) -> not o && not (isJust e)); open' = count snd }
          in unwords ([show passed' ++ "+" | passed' > 0] ++ [show failed' ++ "x" | failed' > 0] ++ [show none ++ "?" | none > 0] ++ [show open' ++ "o" | open' > 0] ++ ["0" | null es])
