{-# LANGUAGE GHC2024 #-}
-- | A version of `../Stops.hs` for the tests on GHC, with the same names. The
-- harness skips a run in which a part of a premise stopped, if the run does
-- not say No.
module Stops (passing, tried, (==>)) where

import Control.Concurrent (myThreadId, throwTo)
import Control.Exception (AsyncException, SomeAsyncException, SomeException, evaluate, fromException, throw, throwIO, try)
import Data.Maybe (isJust)
import Said
import Say (Say, Verdict (..))
import System.IO.Unsafe (unsafePerformIO)

passing :: Bool -> a -> a
passing ok x = if ok then x else throw Skipped

-- | Returns the first argument if evaluating the second one throws, except for
-- exceptions of the harness. The exception of a time or memory limit is sent
-- on as an asynchronous one: with `throwIO` it would stay in each value that
-- waits for this one, and a second run would meet it again.
{-# NOINLINE tried #-}
tried :: a -> a -> a
tried other x = unsafePerformIO go where
  go = try (evaluate x) >>= \case
    Right v -> pure v
    Left e | isJust (fromException e :: Maybe Skipped) -> throwIO (e :: SomeException)
           | isJust (fromException e :: Maybe SomeAsyncException) || isJust (fromException e :: Maybe AsyncException) -> do { me <- myThreadId; throwTo me e; go }
           | otherwise -> other <$ note (\n -> n { stopped = True })

infixr 1 ==>
-- | Like that of `Say.hs`, which can report of a premise only whether it is a
-- Yes.
(==>) :: Say -> Say -> Say
(s ==> t) n = case supposed (s n) of
  No -> Yes
  Yes -> t n
  Unknown -> case t n of Yes -> Yes; _ -> Unknown

-- | The answer of a premise. If a part of it stopped, the premise is unknown,
-- unless its answer is No.
{-# NOINLINE supposed #-}
supposed :: Verdict -> Verdict
supposed x = unsafePerformIO $ do
  before <- takeNoted
  note (const before { stopped = False })
  v <- evaluate x
  note (\n -> let { no = case v of { No -> True; _ -> False }; open = stopped n && not no } in n { decided = decided before, stopped = stopped before || stopped n, premises = premises n ++ [(not (no || open), open)] })
  pure v
