-- | Reads the files for 'link' and writes the results; `link.sh` has the usage.
module Main (main) where

import Control.Monad (unless, when)
import Data.List (isPrefixOf, isSuffixOf, sort, sortOn)
import Link
import Linked
import System.Directory (createDirectoryIfMissing, listDirectory)
import System.Environment (getArgs)
import System.Exit (die, exitFailure)
import System.IO

main :: IO ()
main = do
  hSetEncoding stdout utf8
  hSetEncoding stderr utf8
  args <- getArgs
  case args of
    trusted : made : more
      | (options, dir : m : names) <- span ("--" `isPrefixOf`) more, all (`elem` ["--all", "--quiet", "--kit"]) options -> do
        ours <- modules (dir ++ "/build")
        theirs <- modules (made ++ "/library")
        operations <- text (made ++ "/primitives.core")
        byHand <- text (trusted ++ "/cuts.core")
        wired <- text (made ++ "/library/wired-in")
        rows <- text (trusted ++ "/moved.modules")
        let roots = map (nameIn m) names
            sources = Sources ours ((prim, operations) : theirs) byHand wired rows
            marks = mark sources m
            linked = link m sources (roots ++ [ Name "GHC.Internal.Base" "foldr" | "--kit" `elem` options ])
            errors = unlines (map (message marks (reached linked)) (sortOn (\(Stop n _ _) -> n) (stops linked)))
            out = dir ++ "/antt/src/Program.antt"
        unless (null errors || "--all" `elem` options) $ hPutStr stderr errors >> exitFailure
        putStr errors
        createDirectoryIfMissing True (dir ++ "/antt/src")
        when (null errors) $ write out (programText marks (reached linked))
        write (dir ++ "/build/linked.json") (json m marks (map fst ours) roots linked)
        unless ("--quiet" `elem` options) $ do
          putStrLn (counts sources (reached linked))
          when (null errors) $ withFile out ReadMode hFileSize >>= \n -> putStrLn (show n ++ " bytes")
        unless (null errors) exitFailure
    _ -> die "usage: see link.sh"

-- | The modules whose Core is in a folder, M.core for the module M. A file is
-- read when a name of its module is looked up.
modules :: FilePath -> IO [(String, String)]
modules folder = do
  files <- listDirectory folder
  sequence [ (,) (take (length f - 5) f) <$> text (folder ++ "/" ++ f) | f <- sort files, ".core" `isSuffixOf` f ]

text :: FilePath -> IO String
text path = do
  h <- openFile path ReadMode
  hSetEncoding h utf8
  hGetContents h

write :: FilePath -> String -> IO ()
write path s = withFile path WriteMode (\h -> hSetEncoding h utf8 >> hPutStr h s)
