{-# LANGUAGE GHC2024, MultiWayIf, TemplateHaskell #-}
-- | Tests properties, functions to a claim of `Say.hs`, with QuickCheck: GHC
-- runs their claims with increasing effort until there is an answer.
--
-- It prints one line for each property: `passed`; FAILED with the smallest
-- arguments; `idle` if the premise is rarely or never true; `silent` if an
-- answer is Unknown, since for a false claim with `some` no other answer is
-- possible; and `no answer` if a run reached a limit of time or of memory and
-- no other run refuted the claim. The last one says nothing about the property,
-- so it is neither passed nor FAILED. Every result but `passed` makes the
-- program end with an error.
--
-- The first line names all tests of the module, so that verdicts.py can tell
-- which of them a run that was cut off did not reach.
module Check (properties, checks, One (..), Case (..), Asks (..), answer, slow) where

import Control.Exception (AsyncException (..), SomeException, evaluate, fromException, tryJust)
import Data.Maybe (fromMaybe)
import Control.Monad (forM)
import Data.IORef
import Data.List (intercalate)
import Language.Haskell.TH
import Said
import Say (Say, Verdict (..))
import Some
import System.Environment (getArgs, lookupEnv)
import System.Exit (ExitCode (..), exitWith)
import System.IO (BufferMode (..), hPutStrLn, hSetBuffering, stderr, stdout)
import System.IO.Unsafe (unsafePerformIO)
import Test.QuickCheck hiding (Small (..), Some (..))
import GHC.Clock (getMonotonicTime)
import Test.QuickCheck.Gen (unGen)
import Test.QuickCheck.Random (mkQCGen)
import System.Timeout (timeout)
import Text.Read (readMaybe)

-- | SLOW, the factor for every time limit, by default 1.
{-# NOINLINE slow #-}
slow :: Double
slow = unsafePerformIO (maybe 1 (\s -> fromMaybe (error ("SLOW is no number: " ++ s)) (readMaybe s)) <$> lookupEnv "SLOW")

-- | Converts seconds, multiplied by `slow`, to microseconds.
seconds :: Double -> Int
seconds s = round (s * slow * 1000000)

-- | A property whose arguments are not supplied yet: how to draw them, to make
-- them smaller, and to show them.
class Asks p where asks :: Pool -> p -> Gen Case
data Case = Case { args :: [String], claim :: Say, smaller :: [Case] }
instance {-# OVERLAPPING #-} Asks Say where asks _ s = pure (Case [] s [])
instance (Some a, Asks p) => Asks (a -> p) where asks pool p = some_ pool >>= at pool p
-- | While an earlier argument is made smaller, the later ones stay as they were
-- drawn: they are drawn again from the same seed.
at :: (Some a, Asks p) => Pool -> (a -> p) -> a -> Gen Case
at pool p x = do
  k <- chooseInt (0, maxBound); s <- getSize
  let rest y = unGen (asks pool (p y)) (mkQCGen k) s
      go y = let c = rest y in Case (shown 11 y "" : args c) (claim c) (map go (less y) ++ [ Case (shown 11 y "" : args d) (claim d) (map (front y) (smaller d)) | d <- smaller c ])
      front y d = Case (shown 11 y "" : args d) (claim d) (map (front y) (smaller d))
  pure (go x)

-- | The arguments of a test, with a pool of values that they share.
drawn :: Asks p => p -> Gen Case
drawn p = chooseInt (0, maxBound - 2) >>= \seed -> asks (Pool seed) p

-- the second one with small values only
data One = One String String (Gen Case) (Gen Case)

-- | The names of these properties, each with its tests. A property with type
-- variables is tested at `Int`, and at `Rough` where the class allows it.
properties :: [Name] -> Q Exp
properties ns = listE . concat =<< forM ns (\n -> do
  t <- reify n >>= \case { VarI _ t _ -> pure t; _ -> fail (nameBase n ++ " is no function") }
  let (vs, ctx, _) = split t
  ways <- if null vs then pure [Nothing] else do
    ok <- and <$> mapM (\case { AppT (ConT c) _ -> isInstance c [ConT ''Rough]; _ -> pure False }) ctx
    pure (Just ''Int : [Just ''Rough | ok])
  pure [ [| One $(stringE (nameBase n)) $(stringE (maybe "" nameBase w)) (drawn $(at_ w)) (asks Small $(at_ w)) |] | w <- ways, let at_ = maybe (varE n) (\c -> foldl appTypeE (varE n) (map (const (conT c)) vs)) ])
  where split = \case { ForallT vs c t -> let (a, b, d) = split t in (vs ++ a, c ++ b, d); t -> ([], [], t) }

-- | The answer, at an effort of 64 at most. What is noted afterwards comes from
-- the effort that gave the answer.
answer :: Say -> IO Verdict
answer s = go [0, 4, 16, 64] where { go [] = pure Unknown; go (n : ns) = takeNoted >> evaluate (s n) >>= \case { Unknown | not (null ns) -> go ns; v -> pure v } }

-- | The result of a run of a claim: its answer, or the reason why it is refuted
-- without one. `Late` has the limit that it met; `NotRun` means that the
-- claim must not be tested there.
data Ran = NotRun | Said_ Verdict | Threw String | Late String

-- | One run, with a time limit in microseconds. The exception by which
-- `timeout` ends a run does not count as an exception of the claim, and
-- neither do those of the runtime for a lack of memory.
runCase :: Int -> Case -> IO (Ran, Noted)
runCase limit c = do
  r <- tryJust (\e -> let t = takeWhile (/= '\n') (show (e :: SomeException)) in if
    | t == "<<timeout>>" -> Nothing
    | Just a <- fromException e, a `elem` [HeapOverflow, StackOverflow] -> Just (Late "not within the memory")
    | otherwise -> Just (Threw t)) (timeout limit (answer (claim c)))
  w <- takeNoted
  pure (case r of { Left t -> t; Right Nothing -> Late ("not within " ++ show (limit `div` 1000000) ++ " s"); Right (Just Unknown) | skips w -> NotRun; Right (Just v) -> Said_ v }, w)

-- | Why this result refutes the claim, if it does.
wrong :: (Ran, Noted) -> Maybe String
wrong (r, w) = case r of { Said_ No -> Just (intercalate "; " ("No" : reasons w)); Threw t -> Just ("throws: " ++ t); _ -> Nothing }

-- | Goes from a refuted case to smaller refuted ones, for 5 s. A smaller one
-- that takes too long, or that holds, is skipped. The case that is returned
-- was run and refuted.
shrunk :: Case -> String -> IO (Case, String)
shrunk c0 why0 = getMonotonicTime >>= \began -> go (began + 5 * slow) c0 why0 (smaller c0)
  where
    go _ c why [] = pure (c, why)
    go end c why (d : ds) = do
      t <- getMonotonicTime
      if t > end then pure (c, why) else runCase (seconds 0.5) d >>= \r -> case wrong r of
        Just why' -> go end d why' (smaller d)
        Nothing -> go end c why ds

checks :: String -> [One] -> IO ()
checks m ones = do
  -- so that a run that is killed has already printed what it found
  hSetBuffering stdout LineBuffering
  as <- getArgs
  (seed, count, limit) <- case mapM readMaybe as of
    Just ns | [a, b, c] <- ns ++ drop (length ns) [72, 500, 5], b > 0, c > 0 -> pure (a, b, seconds (fromIntegral c))
    _ -> hPutStrLn stderr "usage: MODULE [SEED [TESTS [SECONDS]]], numbers above 0" >> exitWith (ExitFailure 2)
  putStrLn ("tests: " ++ intercalate ", " [n ++ at_ ty | One n ty _ _ <- ones])
  bad <- forM ones $ \(One n ty gen _) -> do
    unknown <- newIORef (0 :: Int); skipping <- newIORef (0 :: Int); working <- newIORef False; late <- newIORef []; met <- newIORef ([] :: [(Int, Int)]); found <- newIORef Nothing
    let add xs ps = zipWith (\(a, b) p -> (a + 1, if p then b + 1 else b)) (take (length ps) (xs ++ repeat (0, 0))) ps ++ drop (length ps) xs
        test c = ioProperty $ do
          -- a run that takes too long is repeated once with more time, since
          -- another process may have used the CPU
          before <- readIORef late
          r@(v, w) <- runCase limit c >>= \case { (Late _, _) | null before -> runCase (4 * limit) c; a -> pure a }
          -- if a test must not be run, the answers of its premises are not
          -- counted, since what comes after them was not evaluated
          case v of { NotRun -> modifyIORef' skipping (+ 1); _ -> modifyIORef' met (`add` premises w) }
          modifyIORef' working (|| works w)
          case (wrong r, v) of
            (Just why, _) -> writeIORef found (Just (c, why)) >> pure (property False)
            (_, Late why) -> writeIORef late ((c, why) : before) >> pure (if length before < 2 then property Discard else property False)
            (_, NotRun) -> pure (property Discard)
            (_, Said_ Yes) -> pure (if decided w then property True else property Discard)
            _ -> modifyIORef' unknown (+ 1) >> pure (property True)
    r <- timeout (seconds 60) (quickCheckWithResult stdArgs { replay = Just (mkQCGen seed, 0), maxSuccess = count, maxDiscardRatio = 20, maxSize = 30, chatty = False } (mapSize (const 30) (forAllBlind gen test)))
    u <- readIORef unknown; skipped_ <- readIORef skipping; worked <- readIORef working; ps <- readIORef met; case0 <- readIORef found; lates <- readIORef late
    (word, more) <- case (r, case0) of
      (_, Just (c, why)) -> do
        (d, why') <- shrunk c why
        again <- if why' == why && null (args c) then pure (Just why) else wrong <$> runCase (seconds 5) d
        pure ("FAILED", "after " ++ maybe "some" (show . numTests) r ++ " tests: " ++ intercalate " | " (args d) ++ ": " ++ why' ++ (if again == Nothing then ", BUT NOT WHEN RUN AGAIN" else ""))
      _ | (c, why) : _ <- reverse lates -> pure ("no answer", why ++ ": " ++ intercalate " | " (args c))
      (Nothing, _) -> pure ("no answer", "no end of the tests within " ++ show (seconds 60 `div` 1000000) ++ " s")
      (Just x, _) -> do
        -- a premise after another one is evaluated in only a part of the
        -- tests. If only a handful of them evaluate it, nothing is reported,
        -- since they may miss it by chance; but if 100 tests or more met none,
        -- no conclusion was ever evaluated. verdicts.py allows no more than one
        -- premise in the text of a property
        let never = [i | (i, (a, b)) <- zip [1 :: Int ..] ps, a >= max 10 (min 50 (count `div` 10)), b * 100 < a]
            premises' = (if null ps then "" else ", premise met in " ++ intercalate ", " [show b ++ " of " ++ show a | (a, b) <- ps])
              ++ (if skipped_ == 0 then "" else ", and " ++ show skipped_ ++ " more that are not to be `tested`")
        pure (if | numTests x < count -> ("idle", show (numTests x) ++ " tests met the premise, " ++ show (numDiscarded x) ++ " did not" ++ premises')
                 | not (null ps), all ((== 0) . snd) ps, count >= 100 -> ("idle", "no test met a premise" ++ premises')
                 | skipped_ > 0, not worked -> ("idle", "what is `tested` was worked out in no test" ++ premises')
                 | not (null never) -> ("idle", "premise " ++ show never ++ " is met in less than 1 of 100" ++ premises')
                 | u > 0 -> ("silent", show u ++ " of " ++ show (numTests x) ++ " answers are Unknown" ++ premises')
                 | otherwise -> ("passed", show (numTests x) ++ " tests" ++ premises'))
    putStrLn (m ++ "." ++ n ++ at_ ty ++ ": " ++ word ++ ", " ++ more)
    pure (word /= "passed")
  -- not 1, which is the status with which GHC's runtime ends a run that is out
  -- of memory
  if or bad then exitWith (ExitFailure 3) else pure ()
 where at_ ty = if null ty then "" else " at " ++ ty
