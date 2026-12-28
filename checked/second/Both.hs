{-# LANGUAGE GHC2024, OverloadedStrings #-}
-- | Compares what two printers of Core wrote.
--
-- usage: both FIRST SECOND [MODULE..] , two folders with files MODULE.core; without a MODULE all that both have, and it says what only one has.
--
-- A definition is the same if its name and its text are, or if both refuse it: the reason does not count, and another text behind it is counted apart. For each other one it prints a line
--   DIFFERENT MODULE NAME KIND | FIRST'S PART | SECOND'S PART
-- with the first smallest part in which they differ. KIND says where a refusal stands on one side only. The last line has the sums, and the exit status is 1 if there
-- is a difference or a module that only one has.
module Main (main) where

import qualified Data.ByteString.Char8 as B
import Data.IORef
import Data.List (isSuffixOf, sort, (\\))
import Control.Monad (forM_, unless, when)
import System.Directory (doesFileExist, listDirectory)
import System.Environment (getArgs)
import System.Exit (exitWith, ExitCode (..), die)
import System.IO

-- | The text of an expression as a tree: a word, or a list in parentheses. A refusal is one word.
data Tree = Word B.ByteString | List [Tree] deriving Eq

main :: IO ()
main = getArgs >>= \case
  first : second : asked -> do
    hSetEncoding stdout utf8
    let modules d = map (\f -> take (length f - 5) f) . filter (".core" `isSuffixOf`) <$> listDirectory d
    a <- sort <$> modules first; b <- sort <$> modules second
    let ms = if null asked then filter (`elem` b) a else asked
        alone = if null asked then [("the first", m) | m <- a \\ b] ++ [("the second", m) | m <- b \\ a] else []
    forM_ alone $ \(who, m) -> putStrLn ("ONLY " ++ who ++ " has the module " ++ m)
    sums <- newIORef (0 :: Int, 0 :: Int, 0 :: Int); other <- newIORef (0 :: Int); lacking <- newIORef (length alone)
    forM_ ms $ \m -> do
      let file d = d ++ "/" ++ m ++ ".core"
      there <- (&&) <$> doesFileExist (file first) <*> doesFileExist (file second)
      if not there then putStrLn ("NOT PRINTED BY BOTH: " ++ m) >> modifyIORef' lacking (+ 1) else do
        xs <- B.lines <$> B.readFile (file first); ys <- B.lines <$> B.readFile (file second)
        when (length xs /= length ys) $ putStrLn ("DIFFERENT " ++ m ++ " has " ++ show (length xs) ++ " and " ++ show (length ys) ++ " definitions") >> modifyIORef' lacking (+ 1)
        forM_ (zip xs ys) $ \(x, y) -> do
          let (n, s) = definition x; (k, t) = definition y; refused = fst s && fst t
          if n == k && (B.unpack x == B.unpack y || fst s == fst t && snd s == snd t)
            then modifyIORef' sums (\(i, j, d) -> if refused then (i, j + 1, d) else (i + 1, j, d))
            else if n == k && refused then modifyIORef' sums (\(i, j, d) -> (i, j + 1, d)) >> modifyIORef' other (+ 1)
            else do
              modifyIORef' sums (\(i, j, d) -> (i, j, d + 1))
              let (p, q) = part (snd s) (snd t)
                  kind | n /= k = "NAME " ++ B.unpack n ++ " / " ++ B.unpack k
                       | fst s /= fst t = "REFUSED BY " ++ (if fst s then "THE FIRST " else "THE SECOND ") ++ B.unpack (B.take 200 (reason (if fst s then x else y)))
                       | otherwise = "TEXT"
              putStrLn ("DIFFERENT " ++ m ++ " " ++ B.unpack n ++ " " ++ kind ++ " | " ++ shown p ++ " | " ++ shown q)
    (i, j, d) <- readIORef sums; l <- readIORef lacking; o <- readIORef other
    putStrLn (show (length ms) ++ " modules, " ++ show (i + j + d) ++ " definitions: " ++ show i ++ " printed alike, " ++ show j ++ " refused by both, " ++ show o ++ " of them with another text behind, " ++ show d ++ " different; " ++ show l ++ " modules or lengths that do not match")
    when (i + j + d == 0) $ die "both: nothing was compared"
    unless (d == 0 && l == 0) $ exitWith (ExitFailure 1)
  _ -> die "usage: both FIRST SECOND [MODULE..]"
 where shown t = let s = B.unpack (text t) :: String in if length s > 300 then take 300 s ++ " .." else s

-- | A line as its name, whether it is refused, and its text.
definition :: B.ByteString -> (B.ByteString, (Bool, [Tree]))
definition l = let (n, r) = B.breakSubstring " = " l; e = B.drop 3 r
  in case trees e of
    Word w : Word s : rest | w == "refused", B.take 1 s == "\"" -> (n, (True, rest))
    ts -> (n, (False, ts))

reason :: B.ByteString -> B.ByteString
reason l = snd (B.breakSubstring "refused " l)

-- | The trees of a text. The reason of a refusal inside, `(refused "..")`, is left out; a comment is a word.
trees :: B.ByteString -> [Tree]
trees s0 = fst (go s0)
 where
  go s = case B.uncons (B.dropWhile (== ' ') s) of
    Nothing -> ([], B.empty)
    Just (')', r) -> ([], r)
    Just ('(', r) -> let (ts, r') = go r; (us, r'') = go r' in (List (noReason ts) : us, r'')
    Just ('"', r) -> let k = closing 0 r; (us, r') = go (B.drop (k + 1) r) in (Word (B.cons '"' (B.take (k + 1) r)) : us, r')
    Just ('{', _) | (c, r) <- B.breakSubstring "-}" (B.dropWhile (== ' ') s) -> let (us, r') = go (B.drop 2 r) in (Word (B.append c "-}") : us, r')
    Just ('`', _) -> word s
    Just _ -> word s
  -- a name goes to the next space, or to the parenthesis that closes what it stands in: an operator may have parentheses only as a tuple or a bracket
  word s = let t = B.dropWhile (== ' ') s; (w, r) = name t; (us, r') = go r in (Word w : us, r')
  name t = let w = B.takeWhile (/= ' ') t; open = B.count '(' w; close = B.count ')' w; extra = close - open
               n = B.length w - (if extra > 0 then trailing extra w else 0) in B.splitAt n t
  trailing k w = min k (B.length (B.takeWhileEnd (== ')') w))
  closing k r = case B.index r k of { '\\' -> closing (k + 2) r; '"' -> k; _ -> closing (k + 1) r } :: Int
  noReason = \case { [Word w, Word _] | w == "refused" -> [Word w]; ts -> ts }

-- | The first smallest part in which two differ.
part :: [Tree] -> [Tree] -> (Tree, Tree)
part xs ys | length xs == length ys, (p : _) <- [ (x, y) | (x, y) <- zip xs ys, x /= y ] = case p of
               (List as, List bs) | length as == length bs, take 1 as == take 1 bs -> part as bs
               _ -> p
           | otherwise = (List xs, List ys)

text :: Tree -> B.ByteString
text = \case { Word w -> w; List ts -> B.concat ["(", B.unwords (map text ts), ")"] }
