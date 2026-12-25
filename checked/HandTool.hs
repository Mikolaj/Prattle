-- | Reads and writes files for `Hand` and `Compare`.
--
-- usage: hand put HAND PRINT OUT | hand take LINE FILE PRINT OUT [A=W..]
--        hand haskell F MODULES TYPES INPUTS OUT
--        hand antt EQNAME X EQFILE SHAPES INPUTS OUT
--        hand compare INPUTS GHCSAID ANTTSAID
-- `put` makes the file OUT from the handwritten text and a print. If something
-- has no place in the print, it names it and exits with 1. `take` recovers the
-- handwritten text of FILE. LINE becomes its first line, and W is the word for
-- the function A that is passed on. `compare.sh` uses the last three commands.
module Main (main) where

import Compare
import Control.Monad (unless)
import Hand
import System.Environment (getArgs)
import System.Exit (exitFailure)
import System.IO

main :: IO ()
main = do
  hSetEncoding stdout utf8
  args <- getArgs
  case args of
    ["put", hand, print_, out] -> do
      r <- put <$> get hand <*> get print_
      case r of
        Put s -> new out s
        NoPlace xs -> putStrLn ("STOP: " ++ hand ++ ": the printed file has no place for: " ++ unwords xs) >> exitFailure
    "take" : line : whole : print_ : out : given -> new out =<< (takeOut line [(a, drop 1 w) | (a, w) <- map (break (== '=')) given] <$> get whole <*> get print_)
    ["haskell", f, modules, shown, given, out] -> new out . haskell f (words modules) (words shown) =<< get given
    ["antt", eqName, x, eqFile, shapes, given, out] -> new out =<< (antt eqName x <$> get eqFile <*> get shapes <*> get given)
    ["compare", given, ghcSaid, anttSaid] -> do
      (ds, n, outside) <- differences <$> get given <*> get ghcSaid <*> get anttSaid
      mapM_ putStrLn ds
      putStrLn (show n ++ " inputs, " ++ show (length ds) ++ " different, " ++ show outside ++ " outside `ok`")
      -- if `ok` excludes all inputs, nothing was compared
      unless (null ds && outside < n) exitFailure
    _ -> putStrLn "see HandTool.hs" >> exitFailure
 where
  get p = do { h <- openFile p ReadMode; hSetEncoding h utf8; s <- hGetContents h; _ <- pure $! length s; pure s }
  new p s = do { h <- openFile p WriteMode; hSetEncoding h utf8; hPutStr h s; hClose h }
