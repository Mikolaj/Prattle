{-# LANGUAGE GHC2024, MultiWayIf, TemplateHaskell #-}
-- | Tests properties, which are functions to a claim of `Say.hs`, by
-- QuickCheck. GHC runs their claims at rising effort until one gives an
-- answer. The program prints one line for each property:
--
--   passed
--   FAILED     with the smallest arguments
--   idle       the premise is rarely or never met
--   silent     an answer is Unknown: a false claim with `some` says
--              no more than that
--   no answer  a run met a limit of time or of memory, and no other
--              run refuted the claim: that says nothing about it, so it
--              is neither passed nor FAILED
--
-- If any property is not `passed`, the program ends with an error. The first
-- line names all tests of the module, so that verdicts.py can tell which of
-- them a run that was cut off did not reach.
--
-- Words in the variable CHECKING, see `Some.hs`, make the tests require less or
-- more. `waive:WHAT` names something that is not claimed about the properties
-- of a run:
--
--   end        that they terminate; then a test gets 0.3 s and no
--              second try
--   cases      that they have a case for each argument
--   undefined  that they do not stop at `undefined`
--   unknown    that each test has an answer
--
-- A test that fails only for this reason is skipped, and the line of the
-- property says how many were. If there are more than ten tests without an
-- answer for one with an answer, the property is `silent`.
--
-- `ratio:N` allows N skipped tests for each one that counts, instead of 20.
--
-- With `shapes`, the line says in how many tests an argument had no fields or
-- was an empty list, if that is more than half, and how many parts the largest
-- arguments had. If an argument has fields in fewer than one test in a hundred,
-- the property is idle, since a tree without a node meets each invariant.
module Check (properties, checks, typeFor, One (..), Case (..), Asks (..), answer, slow) where

import Control.Exception (AsyncException (..), SomeAsyncException (..), SomeException, evaluate, fromException, tryJust)
import Control.Monad (filterM, forM)
import Data.IORef
import Data.List (intercalate, isInfixOf, stripPrefix)
import Data.Maybe (fromMaybe, isJust, listToMaybe)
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

-- | The type at which something with a type of this form is tested, with the
-- number of its type variables. It is the first type in the list below that
-- has an instance of each class required of a variable. If there is none, it
-- is `Int`, and GHC then reports what is missing. The result is `Nothing` if
-- there is no type variable.
typeFor :: Type -> Q (Maybe (Int, Name))
typeFor t = case split t of
  ([], _, _) -> pure Nothing
  (vs, ctx, _) -> do
    let fits k = and <$> mapM (\case { AppT (ConT c) (VarT _) -> isInstance c [ConT k]; _ -> pure True }) ctx
    Just . (,) (length vs) . fromMaybe ''Int . listToMaybe <$> filterM fits [''Int, ''Double, ''Bool, ''Char, ''()]

split :: Type -> ([TyVarBndr Specificity], Cxt, Type)
split = \case { ForallT vs c t -> let (a, b, d) = split t in (vs ++ a, c ++ b, d); t -> ([], [], t) }

-- | The name and the tests of each of these properties. One with type variables
-- is tested at `Int`, or else at the type that `typeFor` returns, and also at
-- `Rough` if the class allows it.
properties :: [Name] -> Q Exp
properties ns = listE . concat =<< forM ns (\n -> do
  t <- reify n >>= \case { VarI _ t _ -> pure t; _ -> fail (nameBase n ++ " is no function") }
  let (vs, ctx, _) = split t
  ways <- typeFor t >>= \case
    Nothing -> pure [Nothing]
    Just (_, k) -> do
      ok <- and <$> mapM (\case { AppT (ConT c) _ -> isInstance c [ConT ''Rough]; _ -> pure False }) ctx
      pure (Just k : [Just ''Rough | ok, k == ''Int])
  pure [ [| One $(stringE (nameBase n)) $(stringE (maybe "" nameBase w)) (drawn $(at_ w)) (asks Small $(at_ w)) |] | w <- ways, let at_ = maybe (varE n) (\c -> foldl appTypeE (varE n) (map (const (conT c)) vs)) ])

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
    | t == "<<loop>>", waived "end" -> Just (Late "it waits for itself")
    | isJust (fromException e :: Maybe Skipped) -> Just NotRun
    | Just a <- fromException e, a `elem` [HeapOverflow, StackOverflow] -> Just (Late "not within the memory")
    | otherwise -> Just (Threw t)) (timeout limit (answer (claim c)))
  w <- takeNoted
  pure (case r of { Left t -> t; Right Nothing -> Late ("not within " ++ show (limit `div` 1000000) ++ " s"); Right (Just Unknown) | skips w -> NotRun; Right (Just v) -> Said_ v }, w)

-- | Whether a premise of this run is not known because a part of it
-- stopped. Such a run says nothing, unless it says No.
open :: Noted -> Bool
open w = any snd (premises w) && all (uncurry (||)) (premises w)

-- | Why this result refutes the claim, if it does.
wrong :: (Ran, Noted) -> Maybe String
wrong (r, w) = case r of { Said_ No -> Just (intercalate "; " ("No" : reasons w)); Threw t | not (open w), not (waived "cases" && "Non-exhaustive" `isInfixOf` t || waived "undefined" && "Prelude.undefined" `isInfixOf` t) -> Just ("throws: " ++ t); _ -> Nothing }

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
    seen <- newIORef ([] :: [(Int, Int, Int, Bool)]); ended <- newIORef (0 :: Int); aside <- newIORef (0 :: Int); cased <- newIORef (0 :: Int); unknown <- newIORef (0 :: Int); skipping <- newIORef (0 :: Int); working <- newIORef False; late <- newIORef []; met <- newIORef ([] :: [(Int, Int, Int)]); found <- newIORef Nothing
    let add xs ps = zipWith (\(a, b, o) (p, q) -> (a + 1, if p then b + 1 else b, if q then o + 1 else o)) (take (length ps) (xs ++ repeat (0, 0, 0))) ps ++ drop (length ps) xs
        passed_ which = modifyIORef' which (+ 1) >> pure (property Discard)
        -- for each argument: how many of the tests that count had one without
        -- fields, or an empty list; how many such tests there were; the most
        -- constructors in one; and whether any was drawn with fields
        look counts c = sized_ c >>= mapM_ (\ks -> modifyIORef' seen (\old -> [(if counts && k < 1 then e + 1 else e, if counts then n' + 1 else n', if counts then max k l else l, some || k >= 1) | (k, (e, n', l, some)) <- zip ks (old ++ repeat (0, 0, 0, False))]))
        -- computing the text of an argument can fail, such as that of a
        -- fraction of the least number: then nothing is recorded
        sized_ c = either (const Nothing) Just <$> tryJust (\e -> case fromException e of { Just (SomeAsyncException _) -> Nothing; _ -> Just () }) (let ks = map constructors (args c) in ks <$ evaluate (sum ks))
        constructors a = if a `elem` ["[]", "<a function>"] then 0 else if take 1 a == "[" then length (filter (`elem` ",") a) + 1 else if ' ' `elem` a then length [w | w@(h : _) <- words (map (\x -> if x `elem` "()[]," then ' ' else x) a), h `elem` ['A' .. 'Z'] || h == ':'] else 0 :: Int
        test c = ioProperty $ do
          -- a run that takes too long is repeated once with more time, since
          -- another process may have used the CPU
          before <- readIORef late
          r@(v, w) <- if waived "end" then runCase (seconds 0.3) c else runCase limit c >>= \case { (Late _, _) | null before -> runCase (4 * limit) c; a -> pure a }
          -- if a test must not be run, the answers of its premises are not
          -- counted, since what comes after them was not evaluated
          case v of { NotRun -> if skips w then modifyIORef' skipping (+ 1) else pure (); _ -> modifyIORef' met (`add` premises w) }
          modifyIORef' working (|| works w)
          if asked "shapes" then look (case (wrong r, v) of { (Nothing, Said_ Yes) -> decided w && not (open w); _ -> False }) c else pure ()
          case (wrong r, v) of
            (Nothing, Said_ _) | open w -> passed_ aside
            (_, Late _) | open w -> passed_ aside
            (_, Late _) | waived "end" -> passed_ ended
            (Nothing, Threw _) -> passed_ (if open w then aside else cased)
            (Just why, _) -> writeIORef found (Just (c, why)) >> pure (property False)
            (_, Late why) -> writeIORef late ((c, why) : before) >> pure (if length before < 2 then property Discard else property False)
            (_, NotRun) -> pure (property Discard)
            (_, Said_ Yes) -> pure (if decided w then property True else property Discard)
            (_, Said_ Unknown) | waived "unknown" -> passed_ aside
            _ -> modifyIORef' unknown (+ 1) >> pure (property True)
    r <- timeout (seconds 60) (quickCheckWithResult stdArgs { replay = Just (mkQCGen seed, 0), maxSuccess = count, maxDiscardRatio = fromMaybe 20 ratio, maxSize = 30, chatty = False } (mapSize (const 30) (forAllBlind gen test)))
    u <- readIORef unknown; asides <- readIORef aside; ends <- readIORef ended; stops <- readIORef cased; skipped_ <- readIORef skipping; worked <- readIORef working; ps <- readIORef met; case0 <- readIORef found; lates <- readIORef late
    (word, more) <- case (r, case0) of
      (_, Just (c, why)) -> do
        (d, why') <- shrunk c why
        again <- if why' == why && null (args c) then pure (Just why) else wrong <$> runCase (seconds 5) d
        pure ("FAILED", "after " ++ maybe "some" (show . numTests) r ++ " tests: " ++ intercalate " | " (args d) ++ ": " ++ why' ++ (if again == Nothing then ", BUT NOT WHEN RUN AGAIN" else ""))
      _ | (c, why) : _ <- reverse lates -> pure ("no answer", why ++ ": " ++ intercalate " | " (args c))
      (Nothing, _) -> pure ("no answer", "no end of the tests within " ++ show (seconds 60 `div` 1000000) ++ " s")
      (Just x, _) -> do
        sizes <- if asked "shapes" then readIORef seen else pure []
        let empty = [(i, e, k) | (i, (e, k, _, True)) <- zip [1 :: Int ..] sizes, 2 * e > k]; alone = [i | (i, e, k) <- empty, (k - e) * 100 < k]; most = [show l | (_, _, l, True) <- sizes]
            shape = concat [", argument " ++ show i ++ " without fields in " ++ show e | (i, e, _) <- empty] ++ (if null most then "" else ", parts in the largest: " ++ unwords most)
        -- a premise after another one is evaluated in only a part of the
        -- tests. If only a handful of them evaluate it, nothing is reported,
        -- since they may miss it by chance; but if 100 tests or more met none,
        -- no conclusion was ever evaluated. verdicts.py allows no more than one
        -- premise in the text of a property
        let never = [i | (i, (a, b, _)) <- zip [1 :: Int ..] ps, a >= max 10 (min 50 (count `div` 10)), b * 100 < a]
            premises' = (if null ps then "" else ", premise met in " ++ intercalate ", " [show b ++ " of " ++ show a ++ (if o > 0 then ", unknown in " ++ show o else "") | (a, b, o) <- ps])
              ++ (if skipped_ == 0 then "" else ", and " ++ show skipped_ ++ " more that are not to be `tested`")
        pure (if | waived "unknown", asides > 10 * numTests x -> ("silent", show (numTests x) ++ " tests with an answer" ++ premises')
                 | numTests x < count -> ("idle", show (numTests x) ++ " tests met the premise, " ++ show (numDiscarded x - asides - ends - stops) ++ " did not" ++ premises')
                 | not (null ps), all (\(_, b, _) -> b == 0) ps, count >= 100 -> ("idle", "no test met a premise" ++ premises')
                 | skipped_ > 0, not worked -> ("idle", "what is `tested` was worked out in no test" ++ premises')
                 | not (null alone) -> ("idle", "argument " ++ unwords (map show alone) ++ " has no fields in nearly all tests" ++ premises' ++ shape)
                 | not (null never) -> ("idle", "premise " ++ show never ++ " is met in less than 1 of 100" ++ premises')
                 | o <- if waived "unknown" then 0 else u + asides, o > 0 -> ("silent", show o ++ " of " ++ show (numTests x) ++ " answers are Unknown" ++ premises')
                 | otherwise -> ("passed", show (numTests x) ++ " tests" ++ premises' ++ shape))
    putStrLn (m ++ "." ++ n ++ at_ ty ++ ": " ++ word ++ ", " ++ more ++ concat [", " ++ show k ++ " tests " ++ t | (k, t) <- [(if waived "unknown" then asides else 0, "without an answer"), (ends, "had no end within " ++ show (0.3 * slow) ++ " s"), (stops, "stopped where nothing claims a value")], k > 0, word /= "FAILED"])
    pure (word /= "passed")
  -- not 1, which is the status with which GHC's runtime ends a run that is out
  -- of memory
  if or bad then exitWith (ExitFailure 3) else pure ()
 where at_ ty = if null ty then "" else " at " ++ ty

waived :: String -> Bool
waived what = asked ("waive:" ++ what)

ratio :: Maybe Int
ratio = listToMaybe [n | Just s <- map (stripPrefix "ratio:") wishes, Just n <- [readMaybe s]]
