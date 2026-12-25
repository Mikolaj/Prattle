-- | usage: machine [--shared] [--limit N] PROGRAM.antt < EXPRESSIONS
--          machine [--shared] [--limit N] PROGRAM.antt --bytes NAME FILE...
--
-- Runs expressions on the machine with a program that the linker wrote: each
-- line of the input, in the notation of that file, or NAME applied to the bytes
-- of each FILE.
--
-- For each it prints the steps, the CPU time in seconds and the value, from the
-- left: K/N for constructor K, before its N fields, the number for a number,
-- @closure@ for a function. @raise@ is an exception; @stuck@, with --shared
-- only, a run that ends in a state that GHC never reaches; and @beyond@ one
-- that N steps did not finish.
module Main (main) where

import Core
import Data.Char (ord)
import Machine (Env (Empty), Thunk (Delayed))
import Names
import ReadProgram
import Shared
import System.CPUTime (getCPUTime)
import System.Environment (getArgs)
import System.Exit (die)
import System.IO
import Whole

data Options = Options { shared :: Bool, limit :: Int }

main :: IO ()
main = do
  hSetEncoding stdout utf8
  hSetBuffering stdout LineBuffering
  options (Options False maxBound) =<< getArgs

options :: Options -> [String] -> IO ()
options o args = case args of
  "--shared" : rest -> options o { shared = True } rest
  "--limit" : n : rest -> options o { limit = read n } rest
  path : rest -> do
    h <- openFile path ReadMode
    hSetEncoding h utf8
    s <- hGetContents h
    program <- orDie (readProgram s >>= resolve)
    let runner = machine o program
    case rest of
      [] -> hSetEncoding stdin utf8 >> getContents
              >>= mapM_ (\l -> orDie (readExpr l >>= within program) >>= runner)
                  . lines
      "--bytes" : name : files -> mapM_ (\file -> do
        bytes <- withBinaryFile file ReadMode hGetContents'
        orDie (within program (App (Top name) (list bytes))) >>= runner) files
      _ -> die "usage: see the head of Main.hs"
  [] -> die "usage: see the head of Main.hs"

orDie :: Either String a -> IO a
orDie = either die pure

-- | A list of @Word8@.
list :: String -> Expr String
list = foldr (\c -> App (App (Con 1) (App (Con 0) (Lit (byte c))))) (Con 0)
 where byte = fromIntegral . ord

machine :: Options -> Program -> Expr Named -> IO ()
machine o program
  | shared o = \e -> do
      -- so that no cell keeps its value for the next expression
      code <- share program
      timed $ do
        (outcome, left) <- sharedWhole (limit o) (code e)
        pure (outcome, limit o - left)
  | otherwise = \e -> timed $ do
      let !(!outcome, !left) =
            whole meaning (fromIntegral (limit o)) (Delayed Empty e)
      pure (outcome, limit o - fromIntegral left)
 where
  timed act = do
    from <- getCPUTime
    (outcome, steps) <- act
    to <- getCPUTime
    let us = (to - from) `div` 1000000
    putStrLn $ show steps ++ " " ++ show (us `div` 1000000) ++ "."
      ++ drop 1 (show (1000000 + us `mod` 1000000)) ++ " "
      ++ showOutcome outcome
