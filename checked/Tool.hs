-- | Reads and writes files for `Primitives` and `Originals`; `make.sh` calls
-- it.
--
-- usage: tool primitives GHC KIT OUT | tool test GHC KIT OUT
--        tool check GHC KIT LIBRARY | tool accept|also GHC KIT LIBRARY LABEL..
-- GHC is GHC's tree, KIT the folder of the kit. `check` exits with 1 if an
-- original has changed, `accept` and `also` if no label is given, or one that
-- no item has.
module Main (main) where

import Control.Monad (filterM, unless)
import Data.List (isSuffixOf, sort)
import Originals
import PrimTest
import Primitives
import System.Directory (doesFileExist, listDirectory)
import System.Environment (getArgs)
import System.Exit (exitFailure)
import System.IO

main :: IO ()
main = do
  hSetEncoding stdout utf8
  args <- getArgs
  case args of
    ["primitives", ghc, kit, out] -> do
      table <- get (ghc ++ primops)
      rowText <- get (kit ++ rowFile)
      case generate table rowText of
        Made s -> writeFile out s
        Failed e -> putStrLn e >> exitFailure
    ["test", ghc, kit, out] -> writeFile out =<< (primTest <$> get (ghc ++ primops) <*> get (kit ++ rowFile))
    "check" : ghc : kit : library : [] -> do
      (rs, cs) <- items ghc kit library
      old <- get (kit ++ recordFile)
      let Report stops notices = report old (rs ++ cs)
      mapM_ putStrLn (map ("notice: " ++) notices ++ map ("STOP: " ++) stops)
      unless (null stops) exitFailure
    how : ghc : kit : library : labels@(_ : _) | Just mode <- lookup how [("accept", Instead), ("also", Also)] -> do
      (rs, cs) <- items ghc kit library
      let none = unknown labels (rs ++ cs)
      mapM_ (\l -> putStrLn ("STOP: " ++ l ++ ": no cut and no row has this label, so nothing is written; the label of a row is its whole scheme, in quotes")) none
      unless (null none) exitFailure
      new (kit ++ rowFile) . accept mode labels rs =<< get (kit ++ rowFile)
      new (kit ++ cutFile) . accept mode labels cs =<< get (kit ++ cutFile)
      new (kit ++ recordFile) . record mode labels (rs ++ cs) =<< get (kit ++ recordFile)
      mapM_ putStrLn (written labels (rs ++ cs))
    _ -> putStrLn "see Tool.hs" >> exitFailure
 where
  primops = "/compiler/GHC/Builtin/primops.txt.pp"
  rowFile = "/trusted/primitives.rows"
  cutFile = "/trusted/cuts.core"
  recordFile = "/checked/originals.record"
  items ghc kit library = do
    table <- get (ghc ++ primops)
    rowText <- get (kit ++ rowFile)
    files <- mapM (get . (ghc ++)) ["/compiler/GHC/Core/Opt/ConstantFold.hs", "/compiler/GHC/StgToCmm/Prim.hs"]
    cutText <- get (kit ++ cutFile)
    names <- sort . filter (".core" `isSuffixOf`) <$> listDirectory library
    texts <- mapM (\n -> readUtf8 (library ++ "/" ++ n)) names
    -- the first path is that in the newest versions
    builtIn <- mapM get =<< filterM doesFileExist (map (ghc ++) ["/compiler/GHC/Builtin/WiredIn/Ids.hs", "/compiler/GHC/Types/Id/Make.hs"])
    table' <- get (kit ++ "/trusted/moved.modules")
    pure (rowItems table rowText files, cutItems cutText (moved table' (zip (map (\n -> take (length n - 5) n) names) texts)) (concat (take 1 builtIn)))
  -- the library is read lazily
  readUtf8 p = do { h <- openFile p ReadMode; hSetEncoding h utf8; hGetContents h }
  get p = do { s <- readUtf8 p; _ <- pure $! length s; pure s }
  new p s = do { h <- openFile p WriteMode; hSetEncoding h utf8; hPutStr h s; hClose h }
