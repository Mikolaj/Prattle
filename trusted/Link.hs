-- | The linker: it determines which definition a name of the printed Core
-- means, what stops, and the text of the linked program for AnTT.
-- 'PrintCore' wrote the Core of each module into a text, one definition a line;
-- `make.sh` made the text of the primitive operations.
-- This module is written by hand, since it determines what a name means;
-- `LinkFiles.hs` reads and writes the files. Every function here terminates and
-- has a result for every input.
module Link
  ( Name (..), Sources (..), prim, link, nameIn, table
  , Linked (..), Definition (..), Part (..), Stop (..), Reason (..)
  , message, programText, Mark, mark, spelled, written
  ) where

import Data.Char (isAsciiUpper)
import Data.List (intercalate, sort, sortOn, stripPrefix)
import Data.Maybe (fromMaybe, listToMaybe)

-- | A name: the module that defines it, and what it is called there.
data Name = Name { home :: String, called :: String } deriving (Eq, Ord)

-- | The texts of the modules, each with the name of its module, and two texts
-- about names of GHC.
data Sources = Sources
  { program :: [(String, String)]  -- ^ the modules of the program
  , library :: [(String, String)]  -- ^ GHC's, with the primitive operations as the module 'prim'
  , cuts :: String                 -- ^ names of GHC with a meaning by hand; the meaning @original@ is GHC's own text
  , builtIn :: String              -- ^ names that GHC has built in, so that their source is not always what it runs
  , moved :: String }              -- ^ lines @OLD NEW@: a module of an older GHC, and the one of the GHC that the cuts were written for

prim :: String
prim = "GHC.Internal.Prim"

-- | A definition that the program reaches, in the order in which it is reached.
data Definition = Definition
  { name :: Name
  , caller :: Maybe Name  -- ^ the first that uses it; none for a requested name
  , body :: [Part] }

data Part = Refers Name | Remark String | Plain Char

data Linked = Linked { reached :: [Definition], stops :: [Stop] }

-- | A name without a meaning, the reason, and the first definition that uses
-- it.
data Stop = Stop Name Reason (Maybe Name)

data Reason
  = NoModule | Missing | Refused String | BuiltIn | InBoth | Bracket | Alike Name | Unreadable String

type Definitions = Either Reason [(String, String)]

-- | The definitions of a text. A line is @`NAME = MEANING@, and a remark may
-- follow after @ -- @; an empty line and one that begins with @--@ are
-- ignored.
definitions :: String -> Definitions
definitions text = do
  defs <- traverse definition [ line | line <- lines text, line /= "", take 2 line /= "--" ]
  case twice (map fst defs) of
    [] -> Right defs
    n : _ -> Left (Unreadable (n ++ " is defined twice"))

definition :: String -> Either Reason (String, String)
definition line = case splitOn " = " line of
  ('`' : n, Just rest) -> Right (n, fst (splitOn " -- " rest))
  _ -> Left (Unreadable ("not a definition: " ++ take 60 line))

twice :: [String] -> [String]
twice names = [ a | (a, b) <- zip sorted (drop 1 sorted), a == b ]
 where sorted = sort names

-- | The part of a text before the first @by@, and the part after it, if there
-- is one.
splitOn :: String -> String -> (String, Maybe String)
splitOn by s | Just rest <- stripPrefix by s = ("", Just rest)
splitOn _ "" = ("", Nothing)
splitOn by (c : s) = (c : before, rest)
 where (before, rest) = splitOn by s

-- | 'Sources' with the definitions of each text, and with the modules that
-- moved.
data World = World [(String, Definitions)] [(String, Definitions)] Definitions [String] (Either Reason [(String, String)])

world :: Sources -> World
world s = World (each (program s)) (each (library s)) (definitions (cuts s)) (lines (builtIn s)) (table (moved s))
 where each texts = [ (m, definitions text) | (m, text) <- texts ]

-- | The lines of 'moved'. An empty one, and one that begins with @--@, is
-- ignored.
table :: String -> Either Reason [(String, String)]
table text = traverse row [ line | line <- lines text, line /= "", take 2 line /= "--" ]
 where row line = case words line of
         [old, new] -> Right (old, new)
         _ -> Left (Unreadable ("no row of moved.modules: " ++ take 60 line))

-- | The rule of the linker: the text that a name stands for, or the reason
-- why it has none. A name is looked up in the module that the printer wrote
-- before it and nowhere else. A name of GHC is first looked up among the
-- cuts, by the module that it is in now.
meaning :: World -> Name -> Either Reason String
meaning (World ours theirs byHand wired rows) (Name m n)
  | '(' `elem` n = Left Bracket
  | otherwise = case (lookup m ours, lookup m theirs) of
      (Just _, Just _) -> Left InBoth
      (Just defs, Nothing) -> defs >>= meaningIn n
      (Nothing, found) -> do
        now <- fromMaybe m . lookup m <$> rows
        cut <- lookup (now ++ ":" ++ n) <$> byHand
        case cut of
          -- a primitive operation gets its meaning from a row
          Nothing | (m ++ ":" ++ n) `elem` wired, now /= prim -> Left BuiltIn
          Just text | text /= "original" -> Right text
          _ -> fromMaybe (Left NoModule) (if now == prim then lookup prim theirs else found) >>= meaningIn n

meaningIn :: String -> [(String, String)] -> Either Reason String
meaningIn n defs = case lookup n defs of
  Nothing -> Left Missing
  Just text -> maybe (Right text) (Left . Refused) (stripPrefix "refused " text)

-- | The parts of a text of the module @m@. A name begins with a backquote and
-- ends before a space or a closing bracket; a remark is not part of the
-- program.
parts :: String -> String -> [Part]
parts m text = case text of
  "" -> []
  '`' : s -> let (word, rest) = break (`elem` " )") s in Refers (nameIn m word) : parts m rest
  '{' : '-' : s -> let (remark, rest) = splitOn "-}" s in Remark remark : parts m (fromMaybe "" rest)
  c : s -> Plain c : parts m s

-- | What a word means in the module @m@: @MODULE:NAME@ is a name of that
-- module, any other word a name of @m@. A module begins with a capital
-- letter; a name with a colon in it never does, since it is an operator or
-- generated by GHC, such as @$fShow:+:@.
nameIn :: String -> String -> Name
nameIn m word = case break (== ':') word of
  (c : other, ':' : n) | isAsciiUpper c, n /= "" -> Name (c : other) n
  _ -> Name m word

-- | Everything that the names reach. The main module of the program is @main@.
link :: String -> Sources -> [Name] -> Linked
link main sources names = Linked defs (failed ++ alike (mark sources main) defs)
 where Linked defs failed = reach (world sources) [] [] [ (n, Nothing) | n <- names ]

-- | The arguments are the finished definitions and stops, and the names still
-- to be processed, each with the name that uses it. The function terminates:
-- no name is looked up twice, and all come from the texts.
reach :: World -> [Definition] -> [Stop] -> [(Name, Maybe Name)] -> Linked
reach _ done failed [] = Linked (reverse done) failed
reach w done failed ((n, by) : rest)
  | n `elem` map name done || n `elem` [ s | Stop s _ _ <- failed ] = reach w done failed rest
  | otherwise = case meaning w n of
      Left why -> reach w done (Stop n why by : failed) rest
      Right text -> let ps = parts (home n) text
                    in reach w (Definition n by ps : done) failed (rest ++ [ (r, Just n) | Refers r <- ps ])

-- | Two names that would be the same in AnTT.
alike :: Mark -> [Definition] -> [Stop]
alike marks defs = [ Stop (name b) (Alike (name a)) (caller b) | (a, b) <- zip sorted (drop 1 sorted), spell a == spell b ]
 where spell = spelled marks . name
       sorted = sortOn spell defs

-- | A name in AnTT, where it has no dot: the mark of its module, a backquote,
-- and what it is called.
spelled :: Mark -> Name -> String
spelled marks (Name m n) = marks m ++ "`" ++ concatMap (\c -> if c == '.' then "dot" else [c]) n

-- | How the names of a module begin in AnTT.
type Mark = String -> String

-- | @z@ for the main module, @Base@ for @GHC.Internal.Base@, @Data_Map@ for
-- @Data.Map@; a module that moved has the mark of the new one.
mark :: Sources -> String -> Mark
mark sources main = \m -> if m == main then "z" else short (fromMaybe m (lookup m rows))
 where rows = either (const []) id (table (moved sources))
       short m = map (\c -> if c == '.' then '_' else c) (fromMaybe m (stripPrefix "GHC.Internal." m))

-- | A stop in words, with a chain of at most twelve callers.
message :: Mark -> [Definition] -> Stop -> String
message marks defs (Stop (Name m n) reason by) = m ++ ":" ++ n ++ ": " ++ why ++ "; called by " ++ who
 where
  who = if by == Nothing then "the command line" else intercalate " < " (map (spelled marks) (callers 12 defs by))
  why = case reason of
    NoModule -> "the module " ++ m ++ " is not printed"
    Missing | marks m == "Prim" -> "not in primops.txt.pp by this name: an operation on vectors or an access to memory"
            | otherwise -> "the module does not have it (GHC drops a definition that is not exported if it inlines it where it is used), or has two things of this name, such as the same field in two records"
    Refused text -> (if marks m == "Prim" then "a primitive operation without a meaning: " else "refused by the plugin: ") ++ take 160 text
    BuiltIn -> "built into GHC, and cuts.core says nothing about it"
    InBoth -> "the program has a module of this name and GHC's library too, and the name does not say which"
    Bracket -> "a name with a bracket, which AnTT does not have"
    Alike (Name m' n') -> m' ++ ":" ++ n' ++ " has the same name in AnTT, " ++ spelled marks (Name m n)
    Unreadable what -> "its text, cuts.core or moved.modules cannot be read: " ++ what

callers :: Int -> [Definition] -> Maybe Name -> [Name]
callers k defs by = case by of
  Just n | k > 0 -> n : callers (k - 1) defs (listToMaybe [ c | Definition d (Just c) _ <- defs, d == n ])
  _ -> []

-- | The text of a definition in AnTT.
written :: Mark -> Definition -> String
written marks = concatMap part . body
 where part (Refers n) = "(top " ++ spelled marks n ++ ")"
       part (Remark s) = "{-" ++ s ++ "-}"
       part (Plain c) = [c]

-- | `Program.antt`: a type of names, and the program, which gives what each
-- name stands for. The functions after it serve the proofs, and AnTT checks
-- them.
programText :: Mark -> [Definition] -> String
programText marks defs = unlines $
  [ "-- Written by the linker, trusted/Link.hs. Not edited by hand.", ""
  , "from Deep.Core use " ++ intercalate ", " ("Expr" : filter (`elem` used) forms)
  , "from Prim.Native.Nat use ℕ", "from RattleIntegers.Integer use negsuc, pos", "from native.Bool use eqb", "from std.Bool use cond"
  , "from std.Path use refl, ◌≡◌", "", "pub data Name : Type 0 where" ]
  ++ [ "  " ++ n ++ " : Name" | n <- names ]
  ++ [ "", "unfoldable pub program : Name → Expr Name" ]
  ++ [ "program " ++ n ++ " = " ++ written marks d | (n, d) <- zip names defs ]
  ++ [ "", "-- a number for each name, and back: names can be compared. Not trusted.", "unfoldable pub place : Name → ℕ" ]
  ++ [ "place " ++ n ++ " = " ++ show i | (i, n) <- numbered ]
  ++ [ "", "unfoldable pub named : ℕ → Name"
     , "named n = " ++ concat [ "cond (eqb n " ++ show i ++ ") " ++ n ++ " (" | (i, n) <- numbered ] ++ concat (take 1 names) ++ map (const ')') names
     , "", "pub back : (d : Name) → named (place d) ≡ d", "unfolding named place" ]
  ++ [ "back " ++ n ++ " = refl" | n <- names ]
 where
  names = map (spelled marks . name) defs
  numbered = zip [0 :: Int ..] names
  used = concat [ words [ if c `elem` "()" then ' ' else c | Plain c <- body d ] | d <- defs ] ++ [ "top" | Definition _ _ ps <- defs, Refers _ <- ps ]

-- | The names of the forms of an expression in `Core.antt`, except for the
-- type.
forms :: [String]
forms = words "add alt alt_lit app band bind bor bxor case con def eq fdiv field fmod lam letrec lit lit_int lit_whole lt monus no_alt no_def op other power quot raise rem times top var"
