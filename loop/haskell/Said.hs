{-# LANGUAGE GHC2024 #-}
-- | What the runner prints with a No. Only `Say.hs` imports this, for `.:`,
-- which AnTT drops.
module Said (labelled, takeReasons) where

import Control.Exception (evaluate)
import Data.IORef
import System.IO.Unsafe (unsafePerformIO)

{-# NOINLINE reasons #-}
reasons :: IORef [String]
reasons = unsafePerformIO (newIORef [])

-- | Returns the value unchanged. The text is kept if the value is a No;
-- otherwise everything that was kept while the value was computed is dropped.
{-# NOINLINE labelled #-}
labelled :: (a -> Bool) -> String -> a -> a
labelled isNo english x = unsafePerformIO $ do
  before <- readIORef reasons
  v <- evaluate x
  if isNo v then modifyIORef reasons (english :) else writeIORef reasons before
  pure v

-- | The outermost part first.
takeReasons :: IO [String]
takeReasons = readIORef reasons <* writeIORef reasons []
