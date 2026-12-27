-- | The Haskell program that is used until the Rattle program exists. It keeps
-- the same promise: the exit status is FAILED if a read or a write fails.
-- test.sh replaces MODULE and FAILED.
module Main (main) where

import Control.Exception (IOException, try)
import qualified Data.ByteString as B
import MODULE (prototype)
import System.Exit
import System.IO (hFlush, stdout)

main :: IO ()
main = do
  -- the flush is a write too: without it a full disk is noticed only after
  -- `main`, and GHC's program then exits with 0
  done <- try $ prototype . B.unpack <$> B.getContents >>= \(out, status) -> B.putStr (B.pack out) >> hFlush stdout >> pure status
  case fromIntegral (either (\e -> const FAILED (e :: IOException)) id done) of
    0 -> exitSuccess
    n -> exitWith (ExitFailure n)
