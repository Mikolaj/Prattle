{-# LANGUAGE GHC2024 #-}
-- | `Said.hs` of the parent folder for the harness, with the same names. It
-- also records what it is given: the English text of the parts that said No;
-- whether a test outside of every premise was decided; which premises of a
-- run were true, in their order; whether a `tested` part was skipped, and
-- whether one was computed. The values are the same, except that of a part
-- that is skipped.
module Said (labelled, premise, skipped, told, Noted (..), takeNoted) where

import Control.Exception (evaluate)
import Data.IORef
import System.IO.Unsafe (unsafePerformIO)

data Noted = Noted { reasons :: [String], decided :: Bool, premises :: [Bool], skips :: Bool, works :: Bool }

{-# NOINLINE noted #-}
noted :: IORef Noted
noted = unsafePerformIO (newIORef nothing)

nothing :: Noted
nothing = Noted [] False [] False False

{-# NOINLINE labelled #-}
labelled :: (a -> Bool) -> String -> a -> a
labelled isNo english x = unsafePerformIO $ do
  before <- reasons <$> readIORef noted
  v <- evaluate x
  modifyIORef noted (\n -> n { reasons = if isNo v then english : reasons n else before })
  pure v

-- | A test inside a premise does not count as decided. A premise whose answer
-- is Unknown does not hold.
{-# NOINLINE premise #-}
premise :: (a -> Bool) -> a -> a
premise isYes x = unsafePerformIO $ do
  before <- decided <$> readIORef noted
  v <- evaluate x
  modifyIORef noted (\n -> n { decided = before, premises = premises n ++ [isYes v] })
  pure v

-- | Where the test does not hold, the first argument, an Unknown, stands for an
-- answer that is not evaluated. So a No from another part still counts; if
-- there is none, the harness draws other arguments.
{-# NOINLINE skipped #-}
skipped :: a -> Bool -> a -> a
skipped unknown ok x = unsafePerformIO (if ok then x <$ modifyIORef noted (\n -> n { works = True }) else unknown <$ modifyIORef noted (\n -> n { skips = True }))

{-# NOINLINE told #-}
told :: a -> a
told x = unsafePerformIO $ do
  v <- evaluate x
  modifyIORef noted (\n -> n { decided = True })
  pure v

-- | What was recorded since the last call.
takeNoted :: IO Noted
takeNoted = readIORef noted <* writeIORef noted nothing
