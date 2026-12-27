{-# LANGUAGE GHC2024, TemplateHaskell, UndecidableInstances #-}
-- | Looks for other functions that have the same properties, like FitSpec
-- (Braquehais, Runciman 2016). A function of the program is changed at one to
-- three small inputs, and the properties run on it with small arguments.
--
-- A changed function that no property refuses shows what the properties leave
-- open, or that there are too few of them. If a run is out of time under a
-- changed function, and no other run says No, there is no answer for it; after
-- the third such run no other is tried.
--
-- Each changed function is tried in a separate process. The reason is that a
-- property without arguments, or a constant beside it or in the program, is
-- evaluated once in a process and would keep the value that it has under the
-- first changed function.
--
-- If a property refuses a changed function, it is also tested at the same
-- arguments with the unchanged function. If it refuses that too, the property
-- or the program is wrong, and the line says FAILED.
module Others (changes, others, Changed (..), change) where

import Check
import Control.Exception (AsyncException (..), SomeException, evaluate, fromException, try)
import Data.Maybe (catMaybes, isNothing)
import Control.Monad (forM, forM_)
import Data.IORef
import Data.List (intercalate, nubBy, sortOn)
import Data.Map.Strict qualified as Map
import Data.Function (on)
import Language.Haskell.TH
import System.Environment (getArgs)
import Say (Verdict (..))
import Some
import System.Exit (ExitCode (..))
import System.IO (hClose, hFlush, hGetContents', hPutStr, stdout)
import System.IO.Unsafe (unsafePerformIO)
import System.Posix.IO (closeFd, createPipe, fdToHandle)
import System.Posix.Process (ProcessStatus (..), forkProcess, getProcessStatus)
import System.Posix.Signals (sigKILL)
import System.Timeout (timeout)
import Test.QuickCheck (chooseInt, elements, oneof, resize, sublistOf)
import Test.QuickCheck.Gen (Gen, unGen)
import Test.QuickCheck.Random (mkQCGen)
import GHC.Exts (Any)
import GHC.Clock (getMonotonicTime)
import Unsafe.Coerce (unsafeCoerce)

-- | The function that this run changes, given as an argument of the program.
{-# NOINLINE target #-}
target :: String
target = unsafePerformIO (concat . take 1 <$> getArgs)

-- | The function that is changed now, and its values at the changed inputs; an
-- input is the text of the arguments.
{-# NOINLINE now #-}
now :: IORef (String, [([String], Any)])
now = unsafePerformIO (newIORef ("", []))

-- | A change: the arguments, the new value, its text, and the text of the old
-- value.
data Entry = Entry [String] Any String String

class Changes t where
  change :: String -> [String] -> t -> t
  entry :: [String] -> t -> Gen Entry
instance {-# OVERLAPPING #-} (Some a, Changes b) => Changes (a -> b) where
  change f ks g x = change f (shown 11 x "" : ks) (g x)
  entry ks g = some_ Small >>= \x -> entry (shown 11 x "" : ks) (g x)
instance Some r => Changes r where
  change f ks r = unsafePerformIO $ do { (g, es) <- readIORef now; pure (if f == g then maybe r unsafeCoerce (lookup ks es) else r) }
  {-# NOINLINE change #-}
  entry ks r = do { x <- oneof [some_ Small, elements (r : less r)]; pure (Entry ks (unsafeCoerce x) (shown 0 x "") (shown 0 r "")) }

-- | A function of the program that can be changed: its name, the type at which
-- it is used if it has type variables, and how an input is drawn.
data Changed = Changed String String (Gen Entry)

-- | Defines each of these functions of the original module again under its
-- name, so that it can be changed. One with type variables is used at `Rough`
-- or `Int`, like a property, and only properties at that type are run on
-- it. The program changes one function in a run, so the others stay at the
-- types at which they are used.
changes :: [Name] -> Q [Dec]
changes fs = concat <$> forM fs (\f -> do
  t <- reify f >>= \case { VarI _ t _ -> pure t; _ -> fail (show f) }
  let split = \case { ForallT vs c u -> let (a, b) = split u in (vs ++ a, c ++ b); _ -> ([], []) }
      (vs, ctx) = split t; new = mkName (nameBase f); s = stringE (nameBase f)
  rough <- and <$> mapM (\case { AppT (ConT c) _ -> isInstance c [ConT ''Rough]; _ -> pure False }) ctx
  let at_ = if rough then ''Rough else ''Int; g = foldl (\e _ -> appTypeE e (conT at_)) (varE f) vs
  sequence [ sigD new (pure t), valD (varP new) (normalB (if null vs then [| change $s [] $g |] else [| if target == $s then unsafeCoerce (change $s [] $g) else $(varE f) |])) []
           , valD (varP (mkName ("changed_" ++ nameBase f))) (normalB [| Changed $s $(stringE (if null vs then "" else nameBase at_)) (entry [] $g) |]) [] ])

-- | What the properties say about a changed function: one refuses it, none
-- does, the runs were out of time or memory, or one refuses the unchanged
-- function too.
--
-- `Refused` has the test and a text. The test is the place of the property,
-- the seed, and whether its values are not only small ones. The text is the
-- property with its arguments and what it said.
data Heard = Refused (Int, Int, Bool) String | Open | Out | Wrong String deriving (Read, Show)

-- | Runs this in a separate process, in which nothing has been evaluated that
-- this process has not evaluated yet. If it is killed for its memory, or ends
-- for lack of it, there is no answer.
apart :: IO Heard -> IO Heard
apart act = do
  (from, to) <- createPipe; hFlush stdout
  child <- forkProcess (closeFd from >> fdToHandle to >>= \h -> act >>= hPutStr h . show >> hClose h)
  closeFd to; h <- fdToHandle from; said <- hGetContents' h
  getProcessStatus True False child >>= \case
    Just (Exited ExitSuccess) -> pure (read said)
    Just (Exited (ExitFailure 251)) -> pure Out
    Just (Terminated s _) | s == sigKILL -> pure Out
    s -> fail ("the run of a changed function ended otherwise: " ++ show s)

-- | Tries the changed versions of a function, and prints those that no property
-- refuses.
others :: String -> [Changed] -> [One] -> IO ()
others m fs ones = forM_ [c | c@(Changed f _ _) <- fs, f == target] $ \(Changed f at_ gen) -> do
 -- the properties that run on it
 let here ty = if null at_ then ty `elem` ["", "Int"] else ty == at_
 if null [() | One _ ty _ _ <- ones, here ty] then putStrLn (m ++ "." ++ f ++ (if null at_ then "" else " at " ++ at_) ++ ": NOT TRIED, no property " ++ (if null at_ then "of this module is run" else "has a type variable to be " ++ at_) ++ "; 0 changed functions, none that no property refuses") else do
  writeIORef now ("", [])
  start <- getMonotonicTime
  drawings <- forM [1 .. 3000] (\i -> getMonotonicTime >>= \t -> if t > start + 40 * slow then pure Nothing else Just <$> do
    let Entry ks v a b = unGen (resize 4 gen) (mkQCGen i) 4
    -- a value that is long, or that does not terminate, is left out
    r <- timeout (round (50000 * slow)) (try (evaluate (all (\t -> length (take 401 t) <= 400) (a : b : ks)))) :: IO (Maybe (Either SomeException Bool))
    pure [Entry ks v a b | Just (Right True) <- [r], a /= b, "<a function>" `notElem` ks])
  -- with more time, others would be the smallest ones
  let cut = any isNothing drawings
      small = sortOn (\(Entry ks _ a _) -> length (concat ks) + length a) (nubBy (\(Entry k _ a _) (Entry l _ b _) -> k == l && a == b) (concat (catMaybes drawings)))
      ones' = [[e] | e <- take 150 small]
      more = [es | i <- [1 .. 150], let es = take 3 (nubBy ((==) `on` (\(Entry k _ _ _) -> k)) (unGen (sublistOf (take 40 small) >>= \xs -> chooseInt (0, 40) >>= \n -> pure (drop n xs ++ take n xs)) (mkQCGen i) 30)), length es > 1]
      refused count es = apart (writeIORef now (f, [(ks, v) | Entry ks v _ _ <- es]) >> first (0 :: Int)
        [ no (k, i, w) | i <- [1 .. count], (k, One _ ty _ _) <- zip [0 ..] ones, w <- False : [True | count > 300], here ty ])
      no at'@(k, i, w) = do
        let One p ty wide g = ones !! k; c = if w then unGen wide (mkQCGen i) 30 else unGen g (mkQCGen i) 4
            refusal why = Refused at' (p ++ (if null ty then "" else " at " ++ ty) ++ ": " ++ intercalate " | " (args c) ++ ": " ++ why)
        r <- timeout (round (1000000 * slow)) (try (answer (claim c))) :: IO (Maybe (Either SomeException Verdict))
        pure (case r of
          Just (Right No) -> refusal "No"
          Just (Left e) | show e == "<<timeout>>" || (fromException e :: Maybe AsyncException) `elem` map Just [HeapOverflow, StackOverflow] -> Out
                        | otherwise -> refusal ("throws: " ++ takeWhile (/= '\n') (show e))
          Nothing -> Out
          _ -> Open)
      first late = \case
        [] -> pure (if late > 0 then Out else Open)
        t : ts -> t >>= \case { Out | late == 2 -> pure Out | otherwise -> first (late + 1) ts; Open -> first late ts; a -> pure a }
  -- what the tests that refused a changed function say about the unchanged
  -- program
  asIs <- newIORef Map.empty
  let heard es = refused 300 es >>= \case { Open -> refused 5000 es; a -> pure a } >>= \case
        a@(Refused at' _) -> do
          known <- Map.lookup at' <$> readIORef asIs
          own <- maybe (apart (writeIORef now ("", []) >> no at')) pure known
          modifyIORef' asIs (Map.insert at' own)
          pure (case own of { Open -> a; Refused _ why -> Wrong why; _ -> own })
        a -> pure a
  began <- getMonotonicTime
  -- for two minutes, times SLOW: those that are left then are not tried, and
  -- neither are those that were not drawn in time
  tried <- concat <$> forM (ones' ++ more) (\es -> getMonotonicTime >>= \t -> if t > began + 120 * slow then pure [] else
    heard es >>= \a -> pure [(a, es)])
  let pass = [es | (Open, es) <- tried]; out = length [() | (Out, _) <- tried]; wrong = [why | (Wrong why, _) <- tried]
      say (Entry ks _ a b) = unwords (f : reverse ks) ++ " = " ++ a ++ " and not " ++ b
      singles = [e | [e] <- pass]
  putStrLn (m ++ "." ++ f ++ (if null at_ then "" else " at " ++ at_) ++ ": " ++ if not (null wrong) then "FAILED, a property refuses the program as it is: " ++ concat (take 1 wrong) else (if null tried then "NOT TRIED, no small input gave a short value in time; " else "") ++ show (length tried) ++ " changed functions, " ++ (if length tried < length ones' + length more || cut then "of " ++ show (length ones' + length more) ++ (if cut then " or more" else "") ++ " in time, " else "") ++ (if null tried then "none" else show (length pass)) ++ " that no property refuses"
    ++ (if out == 0 then "" else ", " ++ show out ++ " without an answer in time")
    ++ (if null pass then "" else ": " ++ intercalate "; " (map say (take 4 singles)) ++ (if null singles then intercalate ", " (concatMap (map say) (take 1 pass)) else "")))
