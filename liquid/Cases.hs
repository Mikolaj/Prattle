{-# LANGUAGE GHC2024, TemplateHaskell, UndecidableInstances #-}
-- | Small inputs of properties and functions, written as Haskell, with the
-- results that GHC gives for them: for a run on the machine of Prattle. An
-- argument that is a function is always a constant one.
module Cases (Drawn (..), claims, values, cases) where

import Check (typeFor)
import Control.Exception (SomeException, evaluate, fromException, try)
import Data.List (isInfixOf, nub)
import Data.Maybe (isNothing)
import Language.Haskell.TH
import Said (Noted (..), Skipped, takeNoted)
import Say (Say, Verdict (..))
import Some
import System.Timeout (timeout)
import Test.QuickCheck.Gen (Gen, resize, unGen)
import Test.QuickCheck.Random (mkQCGen)

class Arg a where arg :: Gen (String, a)
instance {-# OVERLAPPING #-} Arg b => Arg (a -> b) where arg = (\(t, y) -> ("(\\_ -> " ++ t ++ ")", const y)) <$> arg
instance {-# OVERLAPPABLE #-} Some a => Arg a where arg = (\x -> (shown 11 x "", x)) <$> some_ Small

class Claim p where claim :: p -> Gen ([String], String)
instance {-# OVERLAPPING #-} Claim Say where claim s = pure ([], case s 64 of { No -> "0/0"; Unknown -> "1/0"; Yes -> "2/0" })
instance (Arg a, Claim p) => Claim (a -> p) where claim p = arg >>= \(t, x) -> (\(ts, r) -> (t : ts, r)) <$> claim (p x)

class Value p where value :: p -> Gen ([String], String)
instance {-# OVERLAPPING #-} (Arg a, Value p) => Value (a -> p) where value p = arg >>= \(t, x) -> (\(ts, r) -> (t : ts, r)) <$> value (p x)
instance Some r => Value r where value r = pure ([], shown 11 r "")

-- | Whether it is a claim or a value, its name, the types at which it is taken,
-- and a generated input with the result.
data Drawn = Drawn String String String (Gen ([String], String))

claims, values :: [Name] -> Q Exp
claims = listE . map (drawn "claim" [| claim |])
values = listE . map (drawn "value" [| value |])

drawn :: String -> Q Exp -> Name -> Q Exp
drawn what run n = reify n >>= \case
  VarI _ t _ -> typeFor t >>= \at -> let ts = maybe [] (uncurry replicate) at in
    [| Drawn $(stringE what) $(stringE (nameBase n)) $(stringE (concatMap (\k -> " @" ++ if k == ''() then "()" else nameBase k) ts)) ($run $(foldl appTypeE (varE n) (map conT ts))) |]
  _ -> fail (nameBase n ++ " is no function")

cases :: Int -> [Drawn] -> IO ()
cases count = mapM_ (\(Drawn what n at gen) -> do
  rs <- mapM (\i -> let (ts, r) = unGen (resize 5 gen) (mkQCGen i) 5 in timeout 300000 (try (evaluate (length (concat ts) `seq` ts))) >>= \case
    Just (Right us) | length (concat us) < 300 -> takeNoted >> timeout 300000 (try (evaluate (length r `seq` r))) >>= \t -> takeNoted >>= \w -> case t of
      -- `noting/Stops.hs` continues where a condition stops, but the machine,
      -- which runs the plain `Stops.hs`, does not
      Just (Right _) | what == "claim", stopped w -> pure [(us, "raise")]
      Just (Right v) | length v < 2000 -> pure [(us, v)]
      Just (Left e) -> pure [(us, "raise") | isNothing (fromException e :: Maybe Skipped), not (null (show (e :: SomeException)))]
      _ -> pure []
    Just (Left e) -> pure [([], "") | null (show (e :: SomeException))]
    _ -> pure []) [1 .. 6 * count]
  mapM_ (\(ts, r) -> putStrLn (unwords' [what, n, at, concatMap (++ "\1") ts, r])) (take count (nub [(ts, r) | (ts, r) <- concat rs, not (any ("<a function>" `isInfixOf`) (r : ts))])))
 where unwords' = foldr1 (\a b -> a ++ "\t" ++ b)
