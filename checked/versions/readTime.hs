-- | The first version of 'readTime', as the author of the payslip program wrote
-- it, beside the second one, in @programs/Payslip.hs@, which the theorems are
-- about.
--
-- The two are compared on all strings of five characters from the digits and
-- the colon, and on all strings that a time of day becomes if one character is
-- replaced by any printable ASCII character, a line feed, or a digit of another
-- script, or if its length is changed.
module Main (main) where

import Control.Monad (when)
import Data.Set qualified as Set
import Payslip (readTime, timesOfDay)
import System.Exit (exitFailure)

first :: String -> Maybe Integer
first time = lookup time (zip timesOfDay [0 ..])

texts :: [String]
texts =
  mapM (const "0123456789:") "hh:mm"
  ++ [a ++ [c] ++ drop 1 b | t <- timesOfDay, n <- [0 .. 4]
                           , let (a, b) = splitAt n t
                           , c <- [' ' .. '~'] ++ "\n\1632"]
  ++ concat [[' ' : t, t ++ " ", '0' : t, t ++ "0", drop 1 t, take 4 t]
            | t <- timesOfDay]
  ++ ["", ":"]

main :: IO ()
main = do
  let both = [(t, first t, readTime t) | t <- texts]
      wrong = [t | (t, a, b) <- both, a /= b]
  when (not (null wrong)) $ do
    putStrLn $ "DIFFERENT at " ++ show (length wrong) ++ " texts, such as "
               ++ show (head wrong)
    exitFailure
  putStrLn $ "the same on " ++ show (length texts) ++ " texts, with "
             ++ show (Set.size (Set.fromList [a | (_, a, _) <- both]))
             ++ " different answers"
