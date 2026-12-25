{-# LANGUAGE GHC2024, TemplateHaskell, UndecidableInstances #-}
-- | Looks for other functions that have the same properties, like FitSpec
-- (Braquehais, Runciman 2016): a function of the program is changed at
-- one to three small inputs, and the properties are run on it with small
-- arguments. A changed function that no property refuses shows what the
-- properties leave open, or that there are too few of them. If three runs on
-- a changed function exceed the time limit, and none says No, there is no
-- answer for it.
module Others (changes, others, Changed (..), change) where

import Check
import Control.Exception (AsyncException (..), SomeException, evaluate, fromException, try)
import Data.Maybe (isJust)
import Control.Monad (forM, forM_)
import Data.IORef
import Data.List (intercalate, nubBy, sortOn)
import Data.Function (on)
import Language.Haskell.TH
import System.Environment (getArgs)
import Said (Skipped (..), takeNoted)
import Say (Verdict (..))
import Some
import System.IO.Unsafe (unsafePerformIO)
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

-- | What the properties say about a changed function: one of them refuses it,
-- none does, or the runs exceeded the limit of time or memory.
data Heard = Refused | Open | Out

-- | Tries the changed versions of a function, and prints those that no property
-- refuses.
others :: String -> [Changed] -> [One] -> IO ()
others m fs ones = forM_ [c | c@(Changed f _ _) <- fs, f == target] $ \(Changed f at_ gen) -> do
  writeIORef now ("", [])
  start <- getMonotonicTime
  drawn <- concat <$> forM [1 .. 3000] (\i -> getMonotonicTime >>= \t -> if t > start + 40 * slow then pure [] else do
    let Entry ks v a b = unGen (resize 4 gen) (mkQCGen i) 4
    -- a value that is long, or that does not terminate, is left out
    r <- timeout (round (50000 * slow)) (try (evaluate (all (\t -> length (take 401 t) <= 400) (a : b : ks)))) :: IO (Maybe (Either SomeException Bool))
    pure [Entry ks v a b | Just (Right True) <- [r], a /= b, "<a function>" `notElem` ks])
  cut <- (> start + 40 * slow) <$> getMonotonicTime
  let small = sortOn (\(Entry ks _ a _) -> length (concat ks) + length a) (nubBy (\(Entry k _ a _) (Entry l _ b _) -> k == l && a == b) drawn)
      ones' = [[e] | e <- take 150 small]
      more = [es | i <- [1 .. 150], let es = take 3 (nubBy ((==) `on` (\(Entry k _ _ _) -> k)) (unGen (sublistOf (take 40 small) >>= \xs -> chooseInt (0, 40) >>= \n -> pure (drop n xs ++ take n xs)) (mkQCGen i) 30)), length es > 1]
      refused count es = do
        writeIORef now (f, [(ks, v) | Entry ks v _ _ <- es])
        first (0 :: Int) [ no c | i <- [1 .. count], One _ ty wide g <- ones, c <- unGen g (mkQCGen i) 4 : [unGen wide (mkQCGen i) 30 | count > 300], if null at_ then ty `elem` ["", "Int"] else ty == at_ ]
      no c = do
        r <- timeout (round (1000000 * slow)) (try (evaluate (answer (claim c)))) :: IO (Maybe (Either SomeException Verdict))
        _ <- takeNoted
        pure (case r of
          Just (Right No) -> Refused
          Just (Left e) | isJust (fromException e :: Maybe Skipped) -> Open
                        | show e == "<<timeout>>" || (fromException e :: Maybe AsyncException) `elem` map Just [HeapOverflow, StackOverflow] -> Out
                        | otherwise -> Refused
          Nothing -> Out
          _ -> Open)
      first late = \case
        [] -> pure (if late > 0 then Out else Open)
        t : ts -> t >>= \case { Refused -> pure Refused; Out | late == 2 -> pure Out | otherwise -> first (late + 1) ts; Open -> first late ts }
  began <- getMonotonicTime
  -- for two minutes, times SLOW. Those that are left then are not tried; nor
  -- are those that were not drawn in time, if fewer were drawn than are taken.
  tried <- concat <$> forM (ones' ++ more) (\es -> getMonotonicTime >>= \t -> if t > began + 120 * slow then pure [] else
    refused 300 es >>= \case { Open -> refused 5000 es; a -> pure a } >>= \a -> pure [(a, es)])
  let pass = [es | (Open, es) <- tried]; out = length [() | (Out, _) <- tried]
      say (Entry ks _ a b) = unwords (f : reverse ks) ++ " = " ++ a ++ " and not " ++ b
      singles = [e | [e] <- pass]; few = cut && length small < 150
  putStrLn (m ++ "." ++ f ++ (if null at_ then "" else " at " ++ at_) ++ ": " ++ (if null tried then "NOT TRIED, no small input gave a short value in time; " else "") ++ show (length tried) ++ " changed functions, " ++ (if length tried < length ones' + length more || few then "of " ++ show (length ones' + length more) ++ (if few then " or more" else "") ++ " in time, " else "") ++ (if null tried then "none" else show (length pass)) ++ " that no property refuses"
    ++ (if out == 0 then "" else ", " ++ show out ++ " without an answer in time")
    ++ (if null pass then "" else ": " ++ intercalate "; " (map say (take 4 singles)) ++ (if null singles then intercalate ", " (concatMap (map say) (take 1 pass)) else "")))
