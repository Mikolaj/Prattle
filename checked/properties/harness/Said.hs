{-# LANGUAGE GHC2024 #-}
-- | `Said.hs` of the parent folder for the harness, with the same names and
-- values. It also records what it is given: the English text of the parts
-- that said No; whether a test outside of every premise was decided; and
-- which premises of a run were true, in their order.
module Said (labelled, premise, skipped, told, Skipped (..), Noted (..), takeNoted) where

import Control.Exception (Exception, evaluate, throw)
import Data.IORef
import System.IO.Unsafe (unsafePerformIO)

data Noted = Noted { reasons :: [String], decided :: Bool, premises :: [Bool] }

{-# NOINLINE noted #-}
noted :: IORef Noted
noted = unsafePerformIO (newIORef (Noted [] False []))

{-# NOINLINE labelled #-}
labelled :: (a -> Bool) -> String -> a -> a
labelled isNo english x = unsafePerformIO $ do
  before <- reasons <$> readIORef noted
  v <- evaluate x
  modifyIORef noted (\n -> n { reasons = if isNo v then english : reasons n else before })
  pure v

-- | A test inside of a premise does not count as decided.
{-# NOINLINE premise #-}
premise :: (a -> Bool) -> a -> a
premise isNo x = unsafePerformIO $ do
  before <- decided <$> readIORef noted
  v <- evaluate x
  modifyIORef noted (\n -> n { decided = before, premises = premises n ++ [not (isNo v)] })
  pure v

-- | Thrown instead of an answer that is not to be computed; the harness then
-- draws other arguments.
data Skipped = Skipped deriving Show
instance Exception Skipped

skipped :: Bool -> a -> a
skipped ok x = if ok then x else throw Skipped

{-# NOINLINE told #-}
told :: a -> a
told x = unsafePerformIO $ do
  v <- evaluate x
  modifyIORef noted (\n -> n { decided = True })
  pure v

-- | What was recorded since the last call.
takeNoted :: IO Noted
takeNoted = readIORef noted <* writeIORef noted (Noted [] False [])
