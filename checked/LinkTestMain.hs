-- | Runs 'LinkTest'. With a folder as argument it writes each input there as
-- files, in the layout that `link.sh` reads.
module Main (main) where

import Control.Monad (forM_)
import Link
import LinkTest
import System.Directory (createDirectoryIfMissing)
import System.Environment (getArgs)
import System.Exit (exitFailure)
import System.IO

main :: IO ()
main = do
  mapM_ (`hSetEncoding` utf8) [stdout, stderr]
  args <- getArgs
  case args of
    [] -> if null wrong then putStrLn (show (length cases + 1) ++ " tests, all as expected") else putStr (unlines wrong) >> exitFailure
    folder : _ -> forM_ (zip [10 :: Int ..] cases) $ \(i, c) -> do
      let d = folder ++ "/" ++ show i; s = sources c; put f t = writeFile (d ++ "/" ++ f) (t ++ "\n")
      mapM_ (createDirectoryIfMissing True . (d ++)) ["/build", "/made/library", "/trusted"]
      forM_ (program s) $ \(m, t) -> put ("build/" ++ m ++ ".core") t
      forM_ (library s) $ \(m, t) -> put (if m == prim then "made/primitives.core" else "made/library/" ++ m ++ ".core") t
      put "trusted/cuts.core" (cuts s) >> put "trusted/moved.modules" (moved s) >> put "made/library/wired-in" (builtIn s) >> put "roots" (unwords (roots c)) >> put "label" (label c)
      if prim `elem` map fst (library s) then pure () else put "made/primitives.core" ""
