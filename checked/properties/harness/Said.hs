{-# LANGUAGE GHC2024 #-}
-- | A version of `../Said.hs` for the harness, with the same names. The values
-- are the same, except that of a part that is skipped. It also records:
--   - the English of the parts that said No
--   - whether a test outside of every premise was decided
--   - for the premises of a run, in order, whether each held
--   - whether a `tested` part was skipped, and whether one was evaluated
--
-- A module that has more to record than `Say.hs`, such as
-- `liquid/noting/Stops.hs`, records it with `note`, and throws `Skipped` where
-- a test should not be made.
module Said (labelled, premise, skipped, told, Noted (..), Skipped (..), note, takeNoted) where

import Control.Exception (Exception, evaluate)
import Data.IORef
import System.IO.Unsafe (unsafePerformIO)

-- | `premises`: for each premise, whether it held, and whether this is unknown
-- because a part of it stopped. `stopped`: whether such a part was met since
-- this field was last reset.
data Noted = Noted { reasons :: [String], decided :: Bool, premises :: [(Bool, Bool)], skips :: Bool, works :: Bool, stopped :: Bool }

{-# NOINLINE noted #-}
noted :: IORef Noted
noted = unsafePerformIO (newIORef nothing)

nothing :: Noted
nothing = Noted [] False [] False False False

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
  modifyIORef noted (\n -> n { decided = before, premises = premises n ++ [(isYes v, False)] })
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

-- | Thrown instead of a value that a test should not get: the harness then
-- draws other arguments.
data Skipped = Skipped deriving Show
instance Exception Skipped

note :: (Noted -> Noted) -> IO ()
note = modifyIORef noted

-- | What was recorded since the last call.
takeNoted :: IO Noted
takeNoted = readIORef noted <* writeIORef noted nothing
