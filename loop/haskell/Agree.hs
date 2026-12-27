{-# LANGUAGE GHC2024 #-}
-- | Compares two functions at the same values, where either may throw or not
-- terminate. Only for runs by GHC: no claim that Prattle reads uses it.
module Agree (Compared, compared, runCompared) where

import Control.Exception (SomeAsyncException, SomeException, evaluate, fromException, throwIO, try)
import Data.Data (Constr, Data, gmapQ, gmapQi, toConstr)
import Data.Foldable (for_)
import System.Environment (lookupEnv)
import System.IO.Unsafe (unsafePerformIO)
import System.Timeout (timeout)
import Tries (Tries)

-- | SLOW, the factor for every time limit, by default 1.
{-# NOINLINE slow #-}
slow :: Double
slow = unsafePerformIO (maybe 1 read <$> lookupEnv "SLOW")

-- | The result of an evaluation: an exception; a value of which every part
-- that `==` inspects can be evaluated; or a timeout, after a given number of
-- microseconds times SLOW.
data Seen a = Throws | Value a | Late

seen :: Eq a => Int -> a -> IO (Seen a)
seen most x = do
  r <- try (timeout (round (fromIntegral most * slow)) (evaluate (x `seq` (x == x))))
  pure $ case r of
    Left e -> const Throws (e :: SomeException)
    Right Nothing -> Late
    Right (Just _) -> Value x

-- | Whether some part of the second value can be evaluated while that part of
-- the first is different or throws. Used where the second one throws as a
-- whole.
--
-- It is not a difference if a part of the first has a value where the second
-- throws, such as the length in `(length s, head s)` at the empty string: a
-- function of AnTT either has a value as a whole or none. The printer follows
-- this rule, so for what it prints nothing is compared there, and `partly`
-- counts these tries.
--
-- The result is Nothing after a timeout of the given number of microseconds.
differ :: Data a => Int -> a -> a -> IO (Maybe Bool)
differ most his ours = either (const Nothing :: SomeException -> Maybe Bool) id <$> try (timeout (round (fromIntegral most * slow)) (go his ours))
  where
    go :: (Data a, Data b) => a -> b -> IO Bool
    go v w = opened w >>= \case
      Nothing -> pure False
      Just d -> opened v >>= \case
        Just c | c == d -> parts 0 (length (gmapQ (const ()) v)) v w
        _ -> pure True
    parts :: (Data a, Data b) => Int -> Int -> a -> b -> IO Bool
    parts i n v w
      | i == n = pure False
      | otherwise = gmapQi i (\p -> gmapQi i (go p) w) v >>= \found -> if found then pure True else parts (i + 1) n v w

-- | The constructor of a value, or the value if it is a number; Nothing if
-- it throws. An exception that ends a run from outside, such as that of
-- `timeout`, is passed on.
opened :: Data a => a -> IO (Maybe Constr)
opened x = try (evaluate (x `seq` toConstr x)) >>= \case
  Right c -> pure (Just c)
  Left e | Just stop <- fromException e -> throwIO (stop :: SomeAsyncException)
         | otherwise -> pure Nothing

data Count a = Count { tried, both, partly, late, beyond, longer :: !Int, differs, weaker :: !(Maybe Int), results :: [a] }

-- | From the number of tries to three lines.
--
-- `same`: whether the first function has the value of the second wherever the
-- second has one, and otherwise the first try where it does not.
--
-- `full`: whether the second has a value wherever the first has one.
--
-- `seen` has these numbers:
--   - at how many tries there was something to compare
--   - how many different results there were, counted up to 20
--   - at how many both throw, but the first only inside a constructor
--   - at how many nothing was compared because of a timeout: of the first,
--     for GHC after a tenth of a second, or of the second where the first
--     has no value
--   - at how many of these the second has a value: either GHC is only too
--     slow for it, or this is a fault of the second
--   - at how many the second timed out where the first has a value: it is
--     then weaker
--
-- Where the first has a value, the second gets a time limit of one second until
-- it has timed out there once, so that a pause of the machine does not count
-- against it. After 50 timeouts the first gets a twentieth of its time; after
-- 500, or 50 of the second where the first has a value, no more tries are made.
type Compared = Int -> IO [(String, String)]

compared :: (Eq b, Data b) => Tries a -> (a -> (b, b)) -> Compared
compared tries f most = go 0 (Count 0 0 0 0 0 0 Nothing Nothing [])
  where
    go k c
      | k == most || late c == 500 || longer c == 50 = pure (told c)
      | otherwise = case tries (fromIntegral k) of
          Nothing -> go (k + 1) c
          Just x -> do
            let (his, ours) = f x
                c1 = c { tried = tried c + 1 }
                first old = Just (maybe (k + 1) id old)
                parts c2 = maybe c2 { late = late c2 + 1 } (\found -> if found then c2 { differs = first (differs c2) } else c2) <$> differ time his ours
                time = if late c < 50 then 100000 else 5000
            a <- seen time his
            b <- seen (case a of { Value _ | longer c == 0 -> 1000000 | otherwise -> 100000; _ -> time }) ours
            go (k + 1) =<< case (a, b) of
              (Value _, Late) -> pure c1 { longer = longer c + 1, weaker = first (weaker c) }
              (_, Late) -> pure c1 { late = late c + 1 }
              (Late, Value _) -> pure c1 { late = late c + 1, beyond = beyond c + 1 }
              (Late, Throws) -> pure c1 { late = late c + 1 }
              (Value v, Value w)
                | v == w -> pure c1 { both = both c + 1, results = if length (results c) == 20 || w `elem` results c then results c else w : results c }
                | otherwise -> pure c1 { both = both c + 1, differs = first (differs c) }
              (Throws, Value _) -> pure c1 { differs = first (differs c) }
              (Value _, Throws) -> parts c1 { weaker = first (weaker c) }
              (Throws, Throws) -> opened his >>= \r -> parts c1 { partly = partly c + maybe 0 (const 1) r }
    told c =
      [ ("same", at (differs c)), ("full", at (weaker c))
      , ("seen", "a value at " ++ show (both c) ++ " of " ++ show (tried c) ++ ", " ++ (if length (results c) == 20 then "20 or more" else show (length (results c)))
          ++ " different" ++ some ", GHC has a part only at " (partly c) ++ some ", no end at " (late c) ++ some ", a value where GHC has no end at " (beyond c) ++ some ", no end but a value in GHC at " (longer c)) ]
      where
        at = maybe ("Unknown at " ++ show (tried c)) (\n -> "No at " ++ show n)
        some what n = if n > 0 then what ++ show n else ""

runCompared :: Int -> [(String, Compared)] -> IO ()
runCompared most cs = for_ cs $ \(name, c) -> do
  ls <- c most
  for_ ls $ \(what, says) -> putStrLn (what ++ "_" ++ name ++ ": " ++ says)
