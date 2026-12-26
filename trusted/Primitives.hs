-- | The primitive operations of GHC as Core for the machine, made from GHC's
-- table `primops.txt.pp`, which has their names and types, and from the rows
-- of `primitives.rows`, which say by which scheme each is computed. The
-- widths come from the types. An operation without a row becomes a stub, at
-- which `Link.hs` stops.
--
-- The schemes are written by hand, since only GHC's code generators say what an
-- operation does.
module Primitives (Entry (..), Row (..), Made (..), generate, arguments, entries, rows, squeeze) where

import Data.Char (isDigit, isSpace)
import Data.List (isPrefixOf)
import Numeric.Natural (Natural)

-- | An operation of the table. A family on vectors is not included, since GHC
-- generates the names of its members. The fields are GHC's constructor (empty
-- for a pseudo-operation), the name, the type as words, and the text with
-- single spaces.
data Entry = Entry String String [String] String

-- | A row: the scheme with its parameters, the names, and the hash of their
-- entries in the table as it was when the row was written.
data Row = Row [String] [String] String

data Made = Made String | Failed String

-- | Takes the table and the rows, and returns the text for `Link.hs`: one line
-- for each operation, those with a row first.
generate :: String -> String -> Made
generate table rowText
  -- `rows` ignores such a line, and its operations would be stubs
  | l : _ <- [ x | x <- lines rowText, take 2 x `notElem` ["", "--"], [] <- [rows x] ] = Failed ("neither a row nor a remark in primitives.rows: " ++ take 60 l)
  | otherwise = go (concatMap one rs) []
 where
  es = entries table
  rs = rows rowText
  one (Row scheme names _) = map (\n -> (scheme, n)) names
  go ((scheme, n) : rest) done
    | n `elem` map fst done = Failed (n ++ ": two rows")
    | otherwise = case [t | Entry _ m t _ <- es, m == n] of
        -- `N` in a scheme is the number in the name, or 64: the type of
        -- `popCnt8#` does not show how many bits it uses
        [t] -> case meaning [ if w /= "N" then w else concat (take 1 (filter (/= "") [filter isDigit n, "64"])) | w <- scheme ] t of
          Just e -> go rest ((n, e) : done)
          Nothing -> Failed (n ++ ": the scheme " ++ unwords scheme ++ " does not fit the type " ++ unwords t)
        _ -> Failed (n ++ ": a row, but not one entry in primops.txt.pp")
  go [] done = Made (unlines (map line (reverse done) ++ [ line (n, "refused no row in primitives.rows, type " ++ unwords t) | Entry _ n t _ <- es, n `notElem` map fst done ]))
  line (n, e) = '`' : n ++ " = " ++ e

rows :: String -> [Row]
rows text = [ Row (words scheme) (words names) (squeeze hash) | l <- lines text, take 1 l `notElem` ["", "-"], [scheme, names, hash] <- [splitAtBar l] ]

splitAtBar :: String -> [String]
splitAtBar s = case break (== '|') s of (a, _ : b) -> a : splitAtBar b; (a, []) -> [a]

squeeze :: String -> String
squeeze = unwords . words

-- | The entries of the table, and those of three operations that read from an
-- address, which GHC's build adds to it (`utils/genprimopcode/AccessOps.hs`):
-- here with the types from there. No check detects a change of these three;
-- GHC compiles `checked/tests/Addresses.hs` against their types.
entries :: String -> [Entry]
entries table = go (filter (\l -> not ("--" `isPrefixOf` l)) (lines table)) ++ concat [ entry (words ("primop IndexOffAddrOp_" ++ e ++ " index" ++ e ++ "OffAddr# GenPrimOp Addr# -> Int# -> " ++ e ++ "#")) | e <- ["Char", "Word8", "Word"] ]
 where
  go [] = []
  go (l : ls) = case words l of
    w : _ | w `elem` ["primop", "pseudoop"], (more, rest) <- span (\x -> all isSpace (take 1 x)) ls -> entry (words (unwords (l : more))) ++ go rest
    _ -> go ls
  entry ws = case ws of
    "primop" : con : name : _ : t | "vector" `notElem` t -> [Entry con (bare name) (typeOf t) (unwords ws)]
    "pseudoop" : name : t -> [Entry "" (bare name) (typeOf t) (unwords ws)]
    _ -> []
  bare = filter (/= '"')
  typeOf = takeWhile (\w -> take 1 w /= "{" && w /= "with")

-- | The numbers of a type: signed or unsigned, and how many bits. A `Char#` is
-- the number of the character.
data Width = Signed { size :: Natural } | Unsigned { size :: Natural }

width :: String -> Maybe Width
width = \case
  "Char#" -> Just (Unsigned 64)
  'I' : 'n' : 't' : n -> Signed <$> bits n
  'W' : 'o' : 'r' : 'd' : n -> Unsigned <$> bits n
  _ -> Nothing
 where
  bits n = case span isDigit n of
    ("", "#") -> Just 64
    (ds, "#") -> Just (number ds)
    _ -> Nothing

number :: String -> Natural
number = foldl (\n c -> 10 * n + fromIntegral (fromEnum c - fromEnum '0')) 0

-- | The meaning that a scheme gives to a type, if it fits. The arguments are
-- the variables of the text, the last one innermost.
meaning :: [String] -> [String] -> Maybe String
meaning scheme t = case (scheme, arguments t) of
  ("is" : e, _) -> Just (unwords e)
  (["printer"], _) -> Just "refused known to the printer, but not as it is used here"
  (["add"], [a, b, c]) | a == b, b == c -> (\w -> fun 2 (within w (sumOf w (x 0) (y 0)))) <$> width a
  (["sub"], [a, b, c]) | a == b, b == c -> (\w -> fun 2 (within w (less w))) <$> width a
  (["mul"], [a, b, c]) | a == b, b == c -> (\w -> fun 2 (within w (op "times" (x 0) (y 0)))) <$> width a
  (["negate"], [a, b]) | a == b, Just (Signed n) <- width a -> Just (fun 1 (within (Signed n) (op "monus" (int 0) (y 0))))
  (["compare", o, no, yes], [a, b, "Int#"]) | a == b, Just _ <- width a -> Just (fun 2 (test (if o == "gt" then op "lt" (y 0) (x 0) else op o (x 0) (y 0)) no yes))
  (["quot"], [a, b, c]) | a == b, b == c -> (\w -> fun 2 (divide "quot" w 0)) <$> width a
  (["rem"], [a, b, c]) | a == b, b == c -> (\w -> fun 2 (divide "rem" w 0)) <$> width a
  (["quotRem"], [a, b, c]) | a == b, c == pair a a -> (\w -> fun 2 (tuple [divide "quot" w, divide "rem" w])) <$> width a
  (["convert"], [a, b]) -> fun 1 <$> (convert <$> width a <*> width b)
  (["narrow", n], [a, b]) | a == b -> (\w -> fun 1 (case w of Signed _ -> within (Signed (number n)) (y 0); Unsigned _ -> within (Unsigned (number n)) (y 0))) <$> width a
  -- the result, and a flag that it is not the true one
  (["overflow", o], ["Int#", "Int#", c]) | c == pair "Int#" "Int#" ->
    Just (fun 2 (tuple [\k -> op o (x k) (y k), \k -> test (op "eq" (toWhole (op o (x k) (y k))) (op o (toWhole (x k)) (toWhole (y k)))) "1" "0"]))
  (["carry", "add"], ["Word#", "Word#", c]) | c == pair "Word#" "Int#" ->
    Just (fun 2 (tuple [\k -> op "rem" (op "add" (x k) (y k)) (lit (power 64)), \k -> test (op "lt" (op "add" (x k) (y k)) (lit (power 64))) "1" "0"]))
  (["carry", "sub"], ["Word#", "Word#", c]) | c == pair "Word#" "Int#" ->
    Just (fun 2 (tuple [\k -> op "rem" (op "monus" (op "add" (x k) (lit (power 64))) (y k)) (lit (power 64)), \k -> test (op "lt" (x k) (y k)) "0" "1"]))
  -- the high word, then the low one
  (["double", o], ["Word#", "Word#", c]) | c == pair "Word#" "Word#" ->
    Just (fun 2 (tuple [\k -> op "quot" (op o (x k) (y k)) (lit (power 64)), \k -> op "rem" (op o (x k) (y k)) (lit (power 64))]))
  -- by the binary digits
  (["digits", o], [a, b, c]) | a == b, b == c -> (\w -> fun 2 (ofDigits w (op o (digits w (x 0)) (digits w (y 0))))) <$> width a
  (["flip"], [a, b]) | a == b -> (\w -> fun 1 (ofDigits w (op "bxor" (digits w (y 0)) (lit (power (size w) - 1))))) <$> width a
  -- the bytes in reverse order
  (["swap"], [a, b]) | a == b, Just (Unsigned 64) <- width a -> Just (fun 1 (foldl1 (op "add") [ op "times" (op "rem" (op "quot" (y 0) (lit (power (8 * i)))) (lit 256)) (lit (power (56 - 8 * i))) | i <- [0 .. 7] ]))
  -- a shift is a product or a quotient by a power of 2; for a signed number the
  -- quotient is rounded down
  (["shift", "left"], [a, "Int#", c]) | a == c -> (\w -> near w (within w (op "times" (x 1) (ofDigits w two)))) <$> width a
  (["shift", "right"], [a, "Int#", c]) | a == c -> (\w -> near w (ofDigits w (op "quot" (digits w (x 1)) two))) <$> width a
  (["shift", "signed"], [a, "Int#", c]) | a == c -> (\w -> near w (op "add" (int 0) (op "fdiv" (toWhole (x 1)) (toWhole two)))) <$> width a
  -- about the lowest n digits: how many are 1; how many are 0 above the highest
  -- 1, and below the lowest
  (["ones", n], [_, "Word#"]) -> Just (fun 1 (foldl1 (op "add") [ op "rem" (op "quot" (y 0) (lit (power i))) (lit 2) | i <- [0 .. number n - 1] ]))
  (["leading", n], [_, "Word#"]) -> Just (fun 1 (first 0 [ (\k -> op "lt" (op "rem" (y k) (lit (power (number n)))) (lit (power i)), number n - i) | i <- [0 .. number n - 1] ]))
  (["trailing", n], [_, "Word#"]) -> Just (fun 1 (first 0 [ (\k -> op "eq" (op "rem" (y k) (lit (power i))) (lit 0), i) | i <- reverse [1 .. number n] ]))
  -- An address is a function from a distance to the number whose digits to the
  -- base 256 are the bytes from there on (`address` in PrintCore.hs). It has no
  -- value outside of its literal, so a word can be read only if its last byte
  -- is there. A sum of distances wraps around, like a sum of addresses.
  (["byte"], ["Addr#", "Int#", c]) | c `elem` ["Char#", "Word8#"] -> Just (fun 2 (op "rem" (app (x 0) (y 0)) (lit 256)))
  (["word"], ["Addr#", "Int#", "Word#"]) -> Just (fun 2 ("(case " ++ op "times" (y 0) (int 8) ++ " (other (case " ++ app (x 1) (op "add" (y 0) (int 7)) ++ " (other " ++ op "rem" (app (x 2) (y 1)) (lit (power 64)) ++ " no_alt)) no_alt))"))
  (["distance"], ["Addr#", "Int#", "Addr#"]) -> Just (fun 3 (app (x 1) (op "add" (y 1) (y 0))))
  _ -> Nothing
 where
  app f e = "(app " ++ f ++ " " ++ e ++ ")"
  -- GHC does not define a shift by the width or more, or by less than 0: here
  -- it is an exception, so no theorem holds of a program that reaches one
  near w e = fun 2 ("(case " ++ op "lt" (op "add" (lit 0) (y 0)) (lit (size w)) ++ " (alt 0 raise (alt 1 " ++ e ++ " no_alt)))")
  two = op "power" (lit 2) (op "add" (lit 0) (y 1))
  -- the number given with the first test that holds, else 0
  first k ((c, n) : ts) = "(case " ++ c k ++ " (alt 0 " ++ first (k + 1) ts ++ " (alt 1 " ++ lit n ++ " no_alt)))"
  first _ [] = lit 0
  x, y :: Natural -> String
  x k = var (k + 1)
  y k = var k
  pair a b = "(# " ++ a ++ ", " ++ b ++ " #)"
  sumOf _ = op "add"
  less = \case Signed _ -> op "monus" (x 0) (y 0); Unsigned n -> op "monus" (op "add" (x 0) (lit (power n))) (y 0)
  -- The least number divided by -1: the processor stops GHC's program, unless
  -- GHC divides two literals itself. The exception is 8 bits, where GHC divides
  -- with 16 bits and the result has the lowest 8 of them. The divisor is tested
  -- first: if it is a literal, a clause has no test.
  divide o w k = case w of
    Unsigned _ -> op o (x k) (y k)
    Signed 8 -> signed 8 k
    Signed n -> "(case (case " ++ op "eq" (y k) (below 1) ++ " (alt 0 (con 0) (alt 1 " ++ op "eq" (x (k + 1)) (below (power (n - 1))) ++ " no_alt))) (alt 0 " ++ signed n (k + 1) ++ " (alt 1 raise no_alt)))"
   where signed n i = within (Signed n) (op "add" (int 0) (op o (toWhole (x i)) (toWhole (y i))))
         below n = "(lit_int (negsuc " ++ show (n - 1) ++ "))"

-- | The arguments and the result of a type; an unboxed tuple counts as one.
arguments :: [String] -> [String]
arguments ws = case break (== "->") ws of (a, _ : b) -> unwords a : arguments b; (a, []) -> [unwords a]

convert :: Width -> Width -> String
convert (Unsigned m) (Unsigned n) = if m <= n then var 0 else within (Unsigned n) (var 0)
convert (Signed m) (Signed n) = if m <= n then var 0 else within (Signed n) (var 0)
convert (Signed _) (Unsigned n) = within (Unsigned n) (op "add" (lit 0) (var 0))
convert (Unsigned _) (Signed n) = within (Signed n) (op "add" (int 0) (var 0))

-- | A number of this width as the unsigned one with the same binary digits, and
-- the inverse.
digits, ofDigits :: Width -> String -> String
digits w e = case w of Unsigned _ -> e; Signed n -> within (Unsigned n) (op "add" (lit 0) e)
ofDigits w e = case w of Unsigned _ -> e; Signed _ -> within w (op "add" (int 0) e)

-- | The number of this width that has the same lowest bits as the given
-- one. The machine does this itself for signed numbers of 64 bits. It is not
-- needed for a conversion to unsigned numbers of 64 bits, which starts from
-- 64 bits or fewer.
within :: Width -> String -> String
within (Signed n) e
  | n == 64 = e
  | otherwise = op "add" (int 0) (op "monus" (op "fmod" (op "add" (toWhole e) (whole (power (n - 1)))) (whole (power n))) (whole (power (n - 1))))
within (Unsigned n) e
  | n == 64, "(op add (lit 0)" `isPrefixOf` e = e
  | otherwise = op "rem" e (lit (power n))

power :: Natural -> Natural
power n = if n == 0 then 1 else 2 * power (n - 1)

op :: String -> String -> String -> String
op o a b = "(op " ++ unwords [o, a, b] ++ ")"

var, lit, int, whole :: Natural -> String
var n = "(var " ++ show n ++ ")"
lit n = "(lit " ++ show n ++ ")"
int n = "(lit_int (pos " ++ show n ++ "))"
whole n = "(lit_whole (pos " ++ show n ++ "))"

toWhole :: String -> String
toWhole = op "add" (whole 0)

-- | One of two `Int#`, depending on whether the test gives 0 or 1.
test :: String -> String -> String -> String
test c no yes = "(case " ++ c ++ " (alt 0 (lit_int (pos " ++ no ++ ")) (alt 1 (lit_int (pos " ++ yes ++ ")) no_alt)))"

fun :: Natural -> String -> String
fun n e = if n == 0 then e else "(lam " ++ fun (n - 1) e ++ ")"

-- | An unboxed tuple: each field is evaluated, with one more variable in scope
-- for each field before it.
tuple :: [Natural -> String] -> String
tuple fields = go 0 fields
 where
  count = length fields
  go k (f : fs) = "(case " ++ f k ++ " (other " ++ go (k + 1) fs ++ " no_alt))"
  go _ [] = foldl (\e i -> "(app " ++ e ++ " (var " ++ show i ++ "))") "(con 0)" (reverse [0 .. count - 1])
