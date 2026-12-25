{-# LANGUAGE GHC2024 #-}
-- | Runs claims at an effort and prints the answer of each. A claim that throws
-- is reported separately.
module RunClaims (runClaims) where

import Control.Exception (SomeException, evaluate, try)
import Say

runClaims :: Integer -> [(String, Say)] -> IO ()
runClaims effort = mapM_ $ \(name, say) -> do
  r <- try (evaluate (first say 1))
  putStrLn $ name ++ ": " ++ case r of
    Left e -> "THROWS " ++ takeWhile (/= '\n') (show (e :: SomeException))
    Right s -> s
  where
    first say n
      | n > effort = "Unknown at " ++ show effort
      | otherwise = case say (fromInteger n) of
          No -> "No at " ++ show n
          Yes -> "Yes at " ++ show n
          Unknown -> first say (if n < 100 then n + 1 else n * 2)
