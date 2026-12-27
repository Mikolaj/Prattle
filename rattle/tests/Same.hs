-- | usage: RATTLE_BINARY=PATH same TESTS SEED ; runs the prototype, compiled by
-- GHC, and the proved executable on the same inputs: those of `edges`, then
-- TESTS that QuickCheck generates.
--
-- Output and exit status have to be the same. If they differ, the exit status
-- is 1, and QuickCheck shrinks the input.
--
-- `same long N` writes an input of N bytes or slightly more, for
-- ends.py. `Inputs` is the module of the program in tests/PROGRAM/.
module Main (main) where

import Control.Monad (unless)
import qualified Data.ByteString as B
import Data.Word (Word8)
import Inputs (kinds, edges, input, long, smaller)
import MODULE (prototype)
import Rattle (binary, viaBinary)
import System.Environment (getArgs)
import System.Exit (exitFailure)
import Test.QuickCheck
import Test.QuickCheck.Random (mkQCGen)

main :: IO ()
main = getArgs >>= \args -> case args of
  ["long", n] -> B.putStr (B.pack (long (read n)))
  [tests, seed] -> do
    let other = [i | i <- edges, prototype i /= viaBinary binary i]
    putStrLn (show (length edges) ++ " inputs at the edges, " ++ show (length other) ++ " answered differently")
    unless (null other) (mapM_ (putStrLn . differ) (take 1 other) >> exitFailure)
    r <- quickCheckWithResult stdArgs { maxSuccess = read tests, replay = Just (mkQCGen (read seed), 0), maxSize = 100, maxShrinks = 300, chatty = False } $
      forAllShrink input smaller $ \i -> let right = prototype i in
        foldr (\(what, is) -> classify is what) (counterexample (differ i) (viaBinary binary i == right)) (("status " ++ show (snd right), True) : kinds i right)
    putStrLn (output r)
    unless (isSuccess r) exitFailure
  _ -> error "TESTS SEED, or long N"
  where
    differ i = short (i, 0) ++ "\n  GHC " ++ short (prototype i) ++ "\n  Rattle " ++ short (viaBinary binary i)
    short (out, status) = show (length out) ++ " bytes, " ++ take 300 (show (map (toEnum . fromIntegral) out :: String)) ++ ", status " ++ show (status :: Word8)
