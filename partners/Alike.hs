{-# LANGUAGE GHC2024 #-}
-- | What the rows of `rows.table` are written with: how a value on each side
-- is converted to a string, and the values to try. The comparison is always
-- of these strings and never by the `==` of a type, since that may treat
-- different values as equal.
module Alike (module Alike, module Data.Function) where

import Control.Exception (SomeException, evaluate, try)
import Data.Char (chr)
import Data.Function (on)
import Data.List (minimumBy)
import Data.Maybe (mapMaybe)
import Data.Ord (comparing)
import Numeric.Natural (Natural)
import Say (Say, Verdict (..), is, (/\), (\/), (==>))
import System.Environment (lookupEnv)
import System.IO.Unsafe (unsafePerformIO)
import System.Timeout (timeout)
import Tries (Tries)
import qualified Tries as T

-- | The value as a string: `nothing` where it throws anywhere inside, `no end`
-- where it is not finished after a fifth of a second times SLOW.
newtype Seen = Seen (IO String)

value :: Show a => a -> Seen
value x = Seen $ lookupEnv "SLOW" >>= \slow -> timeout (round (200000 * maybe 1 read slow :: Double)) (try (let s = show x in evaluate (length s) >> pure s)) >>= \r -> pure case r of
  Nothing -> "no end"
  Just (Left e) -> const "nothing" (e :: SomeException)
  Just (Right s) -> s

-- | A claim about a result of GHC's function: `No` is a difference. The other
-- side of the row has `kept`.
says, shown :: Say -> Seen
says s = value case s 40 of No -> "No"; _ -> "kept"
-- | The same for a claim that can say `Yes`: everything except `Yes` is a
-- difference.
shown s = value case s 40 of Yes -> "kept"; No -> "No"; Unknown -> "Unknown"

kept :: a -> Seen
kept _ = value "kept"

-- | A result, or `Nothing` where it throws.
attempt :: a -> Maybe a
attempt x = unsafePerformIO (either (\e -> const Nothing (e :: SomeException)) Just <$> try (evaluate x))

-- | Returns the result where a claim says `Yes`, and throws otherwise, like a
-- Rattle function with `panics_only_if`.
under :: Say -> a -> a
under s x = case s 40 of Yes -> x; _ -> error "panics"

-- | One row: values to try; which of them are values that Rattle has (a list is
-- finite, an index is not negative); both sides; and a near miss, a function
-- that is wrong on purpose, which the same tries have to distinguish from the
-- partner.
data Row = forall a. Show a => Row { tries :: [a], inside :: a -> Bool, ghc, rattle, near :: a -> Seen }
  -- each has to be distinguished from the partner
  | forall a. Show a => Nears { tries :: [a], inside :: a -> Bool, ghc, rattle :: a -> Seen, nears :: [a -> Seen] }

runRow :: Row -> IO ()
runRow (Row xs ok f g h) = runRow (Nears xs ok f g [h])
runRow (Nears xs ok f g hs) = do
  let see (Seen a) = a
      differ p q = concat <$> mapM (\x -> do { a <- see (p x); b <- see (q x); pure [(x, a, b) | a /= b] }) xs
      example ds = case ds of
        [] -> "-"
        _ -> let (x, a, b) = minimumBy (comparing \(x', _, _) -> length (show x')) ds in unwords [show x, "| GHC", a, "| Rattle", b]
  ds <- differ f g
  let (within, beyond) = (filter (\(x, _, _) -> ok x) ds, filter (\(x, _, _) -> not (ok x)) ds)
  ns <- if null within then mapM (`differ` g) hs else pure [[]]
  putStrLn (unlines ["tried " ++ show (length xs) ++ ", " ++ show (length (filter ok xs)) ++ " inside", "within " ++ show (length within), "example " ++ example within
    , "beyond " ++ show (length beyond), "beyondexample " ++ example beyond, "near " ++ show (minimum (map (length . filter (\(x, _, _) -> ok x)) ns))])

-- ---- values to try

values :: Int -> Tries a -> [a]
values n t = mapMaybe t [0 .. fromIntegral n - 1]

-- | Keys that can tie without being the same: `compare` uses only the number,
-- `==` and `show` use both parts.
data Tie = Tie Int Char deriving (Eq, Show)
instance Ord Tie where compare = compare `on` \(Tie n _) -> n

ties :: Tries Tie
ties k = (\(n, c) -> Tie (fromIntegral (n `mod` 6)) (if c then 'a' else 'b')) <$> T.pairs T.naturals T.truths k

-- | A finite or an infinite list, or one whose rest throws.
data Listed = Fin [Int] | Endless [Int] | Cut [Int] deriving Show

list :: Listed -> [Int]
list l = case l of
  Fin xs -> xs
  -- not `cycle xs`: a loop over it allocates nothing, so no time limit stops it
  Endless xs -> concat (repeat xs)
  Cut xs -> xs ++ error "cut"

finite :: Listed -> Bool
finite l = case l of Fin _ -> True; _ -> False

listed :: Tries Listed
listed k = (\(xs, n) -> case n of 7 | not (null xs) -> Endless xs; 11 -> Cut xs; _ -> Fin xs) <$> T.pairs (T.lists T.ints) T.naturals k

entries :: Tries [(Tie, Int)]
entries = T.lists (T.pairs ties T.ints)

characters :: [Char]
characters = map chr ([0 .. 0x33ff] ++ [0xd7ff, 0xe000, 0xfeff, 0xffff, 0x10000, 0x10ffff])

-- | An index as a number of AnTT. There is none for a negative index.
nat :: Int -> Natural
nat = fromIntegral

number :: Natural -> Int
number = fromIntegral

-- | What an iterator can yield, given a relation between its state, what it
-- yields and the next state: every complete list, with the last state. The
-- candidates for one step are computed from the state; the row has to make
-- sure that they include everything that the relation allows.
runsTo :: (s -> Maybe a -> s -> Say) -> (s -> [(a, s)]) -> (s -> [s]) -> s -> [([a], s)]
runsTo steps next end s = [([], t) | t <- end s, yes (steps s Nothing t)] ++ [(x : xs, u) | (x, t) <- next s, yes (steps s (Just x) t), (xs, u) <- runsTo steps next end t]
  where yes c = case c 400 of Yes -> True; _ -> False

runs :: (s -> Maybe a -> s -> Say) -> (s -> [(a, s)], s -> [s], s) -> [[a]]
runs steps (next, end, s) = map fst (runsTo steps next end s)

-- | For an iterator that yields parts of a text and has the rest as its state:
-- every part that starts at the front, with every possible rest after it.
parted :: [a] -> ([a] -> [([a], [a])], [a] -> [[a]], [a])
parted = (\s -> [(take i s, drop j s) | j <- [0 .. length s], j > 0, i <- [0 .. j]], \s -> [drop j s | j <- [0 .. length s]],)
