-- | Reads a program that the linker wrote, @Program.antt@: only its lines
-- @program NAME = EXPR@.
module ReadProgram (readProgram, readExpr) where

import Core
import Data.Char (isDigit, isSpace)
import Data.List (stripPrefix)
import Data.Maybe (mapMaybe)
import Numeric.Natural (Natural)

data Tree = Word String | Group [Tree]

-- | Reads a text as words and groups in parentheses; comments are dropped.
trees :: String -> Either String [Tree]
trees = go [] []
 where
  go open done s = case s of
    [] | null open -> Right (reverse done)
    [] -> Left "a parenthesis is not closed"
    '{' : '-' : rest -> go open done (comment rest)
    '(' : rest -> go (done : open) [] rest
    ')' : rest -> case open of
      [] -> Left "a parenthesis closes nothing"
      before : more -> go more (Group (reverse done) : before) rest
    c : rest | isSpace c -> go open done rest
    _ -> let (word, rest) = break (\c -> isSpace c || c `elem` "()") s
         in go open (Word word : done) rest
  comment ('-' : '}' : rest) = rest
  comment (_ : rest) = comment rest
  comment [] = []

wrong :: String -> [Tree] -> Either String a
wrong what parts =
  Left $ "no " ++ what ++ ": " ++ take 200 (concatMap put parts)
 where
  put (Word w) = w ++ " "
  put (Group ts) = "(" ++ concatMap put ts ++ ") "

natural :: Tree -> Either String Natural
natural (Word w) | not (null w), all isDigit w = Right (read w)
natural t = wrong "number" [t]

integer :: Tree -> Either String Integer
integer (Group [Word "pos", n]) = toInteger <$> natural n
integer (Group [Word "negsuc", n]) = (\k -> -1 - toInteger k) <$> natural n
integer t = wrong "integer" [t]

operation :: Tree -> Either String Op
operation t = case t of
  Word "add" -> Right Add
  Word "monus" -> Right Monus
  Word "times" -> Right Times
  Word "quot" -> Right Quot
  Word "rem" -> Right Rem
  Word "fdiv" -> Right Fdiv
  Word "fmod" -> Right Fmod
  Word "band" -> Right Band
  Word "bor" -> Right Bor
  Word "bxor" -> Right Bxor
  Word "power" -> Right Power
  Word "eq" -> Right Eq
  Word "lt" -> Right Lt
  _ -> wrong "operation" [t]

expr :: Tree -> Either String (Expr String)
expr (Word "raise") = Right Raise
expr (Group [t]) = expr t
expr (Group (Word word : parts)) = case (word, parts) of
  ("var", [i]) -> Var <$> natural i
  ("top", [Word name]) -> Right (Top name)
  ("lit", [n]) -> Lit <$> natural n
  ("lit_int", [z]) -> Lit_int <$> integer z
  ("lit_whole", [z]) -> Lit_whole <$> integer z
  ("con", [k]) -> Con <$> natural k
  ("lam", [e]) -> Lam <$> expr e
  ("app", [f, a]) -> App <$> expr f <*> expr a
  ("bind", [a, e]) -> Bind <$> expr a <*> expr e
  ("letrec", [ds, e]) -> Letrec <$> defs ds <*> expr e
  ("case", [e, as]) -> Case <$> expr e <*> alts as
  ("op", [o, a, b]) -> Op <$> operation o <*> expr a <*> expr b
  ("field", [i]) -> field <$> natural i
  _ -> wrong "expression" (Word word : parts)
expr t = wrong "expression" [t]

defs :: Tree -> Either String (Defs String)
defs (Word "no_def") = Right No_def
defs (Group [t]) = defs t
defs (Group [Word "def", e, ds]) = Def <$> expr e <*> defs ds
defs t = wrong "definitions" [t]

alts :: Tree -> Either String (Alts String)
alts (Word "no_alt") = Right No_alt
alts (Group [t]) = alts t
alts (Group [Word "alt", k, e, as]) = Alt <$> natural k <*> expr e <*> alts as
alts (Group [Word "alt_lit", n, e, as]) =
  Alt_lit <$> natural n <*> expr e <*> alts as
alts (Group [Word "other", e, as]) = Other <$> expr e <*> alts as
alts t = wrong "alternatives" [t]

readExpr :: String -> Either String (Expr String)
readExpr s = trees s >>= expr . Group

-- | The names of the program and their definitions, in the order of the file.
readProgram :: String -> Either String [(String, Expr String)]
readProgram = traverse line . mapMaybe (stripPrefix "program ") . lines
 where
  line l = let (name, rest) = break (== ' ') l
           in case readExpr (drop 3 rest) of
                Left e -> Left (name ++ ": " ++ e)
                Right e -> Right (name, e)
