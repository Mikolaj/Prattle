-- | What the linker's result has to be, for 'LinkerLaws': a second
-- implementation of the rule of @trusted/Link.hs@, written only from its
-- comments and types, by an agent that had not seen its code. It defines what
-- is right and is not meant to be fast. The comments leave five questions
-- open; the answers here, each marked (code), are those of the code.
module LinkerRule (Texts, Input (..), Why (..), Piece (..), ruleText, pieces, antt, expected) where

import Data.Char (isUpper)
import Data.List (group, isPrefixOf, nub, sort, stripPrefix)
import Data.Maybe (fromMaybe)

-- a module's name and its text
type Texts = [(String, String)]
data Input = Input { ours, theirs :: Texts, cut, wired, movedRows :: String, mainModule :: String } deriving Show
data Why = NoModule | Missing | Refused | BuiltIn | InBoth | Bracket | Unreadable   deriving (Eq, Show)
data Piece = Name (String, String) | Remark String | Char Char    deriving (Eq, Show)

-- | The text that a name stands for, or why it has none.
ruleText :: Input -> (String, String) -> Either Why String
ruleText i = meaning
  where
    meaning (m, n)
      | any (`elem` "()") n = Left Bracket
      | otherwise = case (lookup m program, lookup (place m) library) of
          (Just _, Just _) -> Left InBoth
          (Just text, Nothing) -> text >>= called n >>= notRefused
          (Nothing, text) -> do
            _ <- table (movedRows i)
            cuts <- byHand
            case lookup (now i m ++ ":" ++ n) cuts of
              -- (code) a cut is copied even if it says `refused`
              Just byCut | words byCut /= ["original"] -> Right byCut
              -- (code) a primitive operation gets its meaning from a row
              Nothing | (m, n) `elem` builtIn, now i m /= prim -> Left BuiltIn
              _ -> fromMaybe (Left NoModule) text >>= called n >>= notRefused
    called n = maybe (Left Missing) Right . lookup n
    notRefused text = if take 1 (words text) == ["refused"] then Left Refused else Right text
    -- The text of the primitive operations is written by hand, like the cuts,
    -- so it uses the new name of its module. Any other text uses the name with
    -- which it was printed.
    place m = if now i m == prim then prim else m
    program = byModule (ours i)
    library = byModule (theirs i)
    byHand = definitions (cut i)
    builtIn = [ (m, n) | word <- concatMap words (sayings (wired i))
                             -- (code) by the name that this GHC uses for the
                             -- module
                             , let (m, n) = nameIn "" (dropWhile (== '`') word) ]

prim :: String
prim = "GHC.Internal.Prim"

-- | The definitions of each module; several texts of one module count as one
-- text.
byModule :: Texts -> [(String, Either Why [(String, String)])]
byModule texts = [(m, definitions (unlines [t | (m', t) <- texts, m' == m])) | m <- nub (map fst texts)]

-- | A text with even one line that cannot be read has no definitions at all.
definitions :: String -> Either Why [(String, String)]
definitions text = mapM definition (sayings text) >>= once
  where
    definition line = case splitOn " = " (fst (splitOn " -- " line)) of
      ('`' : n, Just meaning) | words n == [n], not (null (words meaning)) -> Right (n, meaning)
      _ -> Left Unreadable

-- | The rows @OLD NEW@ of the modules that moved.
table :: String -> Either Why [(String, String)]
table text = mapM (row . words) (sayings text) >>= once
  where row [old, new] = Right (old, new)
        row _ = Left Unreadable

-- | The module that a module is in now, or the same module if the table is
-- unreadable.
now :: Input -> String -> String
now i m = either (const m) (fromMaybe m . lookup m) (table (movedRows i))

sayings :: String -> [String]
sayings text = [l | l <- lines text, not (null l), not ("--" `isPrefixOf` l)]

once :: [(String, String)] -> Either Why [(String, String)]
once rows = if all ((== 1) . length) (group (sort (map fst rows))) then Right rows else Left Unreadable

-- | The text before the first @by@, and the text after it, if there is one.
splitOn :: String -> String -> (String, Maybe String)
splitOn by text | Just behind <- stripPrefix by text = ("", Just behind)
splitOn by (c : text) = let (before, behind) = splitOn by text in (c : before, behind)
splitOn _ "" = ("", Nothing)

-- | The parts of a text of the module @m@.
pieces :: String -> String -> [Piece]
pieces m ('`' : text) = let (word, rest) = break (`elem` " )") text in Name (nameIn m word) : pieces m rest
pieces m ('{' : '-' : text) = let (remark, rest) = splitOn "-}" text in Remark remark : maybe [] (pieces m) rest
pieces m (c : text) = Char c : pieces m text
pieces _ "" = []

nameIn :: String -> String -> (String, String)
nameIn m word = case break (== ':') word of
  -- (code) a word that ends with its colon is a name of @m@
  (m'@(c : _), ':' : n) | isUpper c, n /= "" -> (m', n)
  _ -> (m, word)

-- | The name in AnTT, which has no dot.
antt :: Input -> (String, String) -> String
-- (code) a dot is spelled out
antt i (m, n) = [if c == '.' then '_' else c | c <- mark] ++ "`" ++ concat [if c == '.' then "dot" else [c] | c <- n]
  where mark | m == mainModule i = "z"
             | otherwise = fromMaybe (now i m) (stripPrefix "GHC.Internal." (now i m))

-- | Every name that is reached, with its text in AnTT; or, if some of them have
-- no text, each of those with the reason.
expected :: Input -> [(String, String)] -> Either [((String, String), Why)] [((String, String), String)]
expected i asked = if null stops then Right [(name, written name text) | (name, Right text) <- found] else Left stops
  where
    stops = [(name, why) | (name, Left why) <- found]
    found = reach [] asked
    rule = ruleText i
    reach done [] = done
    reach done (name : names)
      | name `elem` map fst done = reach done names
      | otherwise = reach ((name, rule name) : done) (names ++ either (const []) (uses name) (rule name))
    uses (m, _) text = [name | Name name <- pieces m text]
    written (m, _) text = concatMap spelled (pieces m text)
    spelled (Name name) = "(top " ++ antt i name ++ ")"
    spelled (Remark remark) = "{-" ++ remark ++ "-}"
    spelled (Char c) = [c]
