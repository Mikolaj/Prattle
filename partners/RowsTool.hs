{-# LANGUAGE GHC2024, OverloadedRecordDot #-}
-- | usage: RowsTool split TABLE OUT RATTLE
--     writes each row's Main.hs, `print`, `opts` and perhaps `refused` to
--     OUT/NAME, and the names to OUT/names
--   RowsTool report TABLE OUT HEADING
--     prints the table in Markdown, from OUT/NAME/result; writes only the
--     verdicts to OUT/verdicts
module Main where

import Rows
import System.Environment (getArgs)
import System.IO

main :: IO ()
main = do
  hSetEncoding stdout utf8
  args <- getArgs
  case args of
    ["split", table, out, rattle] -> do
      rs <- rowsOf <$> file table
      writeFile (out ++ "/names") (unlines (map (.name) rs))
      mapM_ (one out rattle) rs
    ["report", table, out, heading] -> do
      rs <- rowsOf <$> file table
      done <- mapM (\r -> (,) r <$> file (out ++ "/" ++ r.name ++ "/result")) rs
      write (out ++ "/verdicts") (unlines [r.name ++ ": " ++ fst (verdict o) | (r, o) <- done])
      putStr (reportOf heading done)
    _ -> hPutStrLn stderr "usage: RowsTool split TABLE OUT RATTLE | report TABLE OUT HEADING"

one :: String -> String -> Row -> IO ()
one out rattle r = do
  let to f = write (out ++ "/" ++ r.name ++ "/" ++ f)
      (path, fn) = break (== ' ') (field "rattle" r)
  text <- file (rattle ++ "/" ++ path)
  to "Main.hs" (moduleOf r)
  to "print" (unwords (words (field "print" r)))
  to "opts" (field "opts" r)
  mapM_ (to "Inline.antt") (inlineOf r)
  if says (drop 1 fn) (fieldsOf "quote" r) text then pure () else to "refused" "refused the contract in Rattle does not have the words that the table quotes\n"

file :: String -> IO String
file p = do { h <- openFile p ReadMode; hSetEncoding h utf8; s <- hGetContents h; length s `seq` hClose h; pure s }

write :: String -> String -> IO ()
write p s = withFile p WriteMode \h -> hSetEncoding h utf8 >> hPutStr h s
