-- | Reads and writes the files for Reach.hs.
module Main (main) where

import Reach
import System.Environment (getArgs)
import Text.Read (readEither)

main :: IO ()
main = getArgs >>= \case
  ["mark", from, to] -> do
    (text, cases) <- marked <$> readFile from
    writeFile to text
    mapM_ (\(n, f, lhs) -> putStrLn (show n ++ "\t" ++ f ++ "\t" ++ lhs)) cases
  ["found", program] -> do
    text <- readFile program
    putStrLn (unwords (map show (markers text)))
    putStrLn (unwords (names text))
  ["without", what, from, to] -> readFile from >>= writeFile to . without (either (const (Right what)) Left (readEither what))
  ["rows", file] -> mapM_ (\(s, ns) -> putStrLn (s ++ "\t" ++ unwords ns)) . rows =<< readFile file
  ["cuts", file] -> mapM_ putStrLn . cuts =<< readFile file
  _ -> putStrLn "usage: mark PrintCore.hs OUT | found Program.antt | without N-or-NAME FROM TO | rows FILE | cuts FILE"
