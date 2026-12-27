{-# LANGUAGE GHC2024, TemplateHaskell #-}
-- | Values for the arguments of properties, by type: how they are generated,
-- shrunk and shown. Small values and equal elements are frequent, and so
-- are the edges of numbers. `derive` makes an instance for a data type of a
-- program, so none is written by hand.
module Some (Some (..), Pool (..), Rough (..), derive, instancesFor, grown, fields, conName) where

import Data.Bits (shiftL)
import Data.Char (ord)
import Data.Int
import Data.List (nub)
import Data.Word
import Language.Haskell.TH
import Numeric.Natural (Natural)
import Test.QuickCheck hiding (Small (..), Some (..))
import Test.QuickCheck.Gen (unGen)
import Test.QuickCheck.Random (mkQCGen)

-- | The seed for the few values of each type that all arguments of one test
-- share.
-- `Small`: only the smallest values, for `Others.hs`.
data Pool = Pool Int | Small

class Some a where
  some_ :: Pool -> Gen a
  less :: a -> [a]
  shown :: Int -> a -> ShowS
  -- | How a list of such values is generated; strings have a different
  -- generator.
  several :: Pool -> Gen [a]
  several = few

few :: Some a => Pool -> Gen [a]
few Small = sized $ \s -> do { n <- chooseInt (0, min s 3); vectorOf n (resize (s `div` max 1 n) (some_ Small)) }
few p = sized $ \s -> do
  n <- min s <$> frequency [(1, pure 0), (2, pure 1), (6, chooseInt (2, 5)), (2, chooseInt (6, 12))]
  vectorOf n (resize (s `div` max 1 n) (some_ p))

-- | In @k@ of @k + 1@ cases one of the three values of this type that the seed
-- gives, otherwise a new one.
shared :: Int -> Pool -> Gen a -> Gen a
shared _ Small new = new
shared k (Pool seed) new = frequency [(k, do { i <- chooseInt (0, 2); s <- getSize; pure (unGen new (mkQCGen (seed + i)) s) }), (1, new)]

-- | An integer between bounds: near 0, in the middle, at the bounds and at the
-- powers of 2.
whole :: Pool -> Integer -> Integer -> Gen Integer
whole Small lo hi = chooseInteger (max lo (-1), min hi 2)
whole _ lo hi = clamp <$> frequency
  [ (12, chooseInteger (-3, 6)), (6, chooseInteger (-20, 40)), (2, chooseInteger (-1000, 1000)), (3, subtract <$> chooseInteger (0, 2) <*> pure hi), (2, (lo +) <$> chooseInteger (0, 2))
  , (2, do { k <- chooseInt (0, 70); d <- chooseInteger (-1, 1); s <- elements [1, -1]; pure (s * (1 `shiftL` k + d)) }), (1, chooseInteger (lo, hi)) ]
  where clamp x | x < lo = if negate x <= hi then negate x else lo
                | x > hi = hi
                | otherwise = x

lessWhole :: Integral a => Integer -> a -> [a]
lessWhole lo x = [fromInteger y | y <- shrink (toInteger x), y >= lo]

instance Some Integer where { some_ p = shared 3 p $ whole p (-(2 ^ (66 :: Int))) (2 ^ (66 :: Int)); less = lessWhole (-(2 ^ (70 :: Int))); shown = showsPrec }
instance Some Natural where { some_ p = shared 3 p $ fromInteger <$> whole p 0 (2 ^ (66 :: Int)); less = lessWhole 0; shown = showsPrec }

bounded :: forall a. (Integral a, Bounded a) => Pool -> Gen a
bounded p = fromInteger <$> whole p (toInteger (minBound :: a)) (toInteger (maxBound :: a))

$(concat <$> mapM (\t -> [d| instance Some $(conT t) where { some_ p = shared 3 p (bounded p); less = lessWhole (toInteger (minBound :: $(conT t))); shown = showsPrec } |])
  [''Int, ''Int8, ''Int16, ''Int32, ''Int64, ''Word, ''Word8, ''Word16, ''Word32, ''Word64])

-- integers and tenths near 0, some hundredths up to 1000, NaN and the
-- infinities; none so large that sums of squares overflow
instance Some Double where
  some_ _ = frequency [(6, fromInteger <$> chooseInteger (-3, 6)), (5, (/ 10) . fromInteger <$> chooseInteger (-30, 60)), (2, (/ 100) . fromInteger <$> chooseInteger (-100000, 100000)), (1, elements [0 / 0, 1 / 0, -1 / 0])]
  less d = [x | x <- [0, 1, 2], x /= d, isNaN d || isInfinite d || abs x < abs d]
  shown p d  -- as an expression, since `run` writes such texts into a program
    | isNaN d = showString "(0 / 0)"
    | isInfinite d = showString (if d > 0 then "(1 / 0)" else "(-1 / 0)")
    | otherwise = showsPrec p d

instance Some Char where
  some_ Small = elements "ab 1"
  some_ p = shared 3 p $ frequency [(8, elements "abc"), (4, elements "AZ z09_-"), (2, elements ".,.,:;/*'\"()+"), (2, elements "\0\n\t\x7f\xff\x377\x10ffff"), (1, arbitrary)]
  less c = [d | d <- "abA ", ord d < ord c || c > 'c', d /= c]
  shown = showsPrec
  -- a string may be longer than any other list, also inside one; occasionally
  -- it is one that a person could have typed, or one that looks like a number
  -- to `read`
  several Small = few Small
  several p = frequency [(9, few p), (2, chooseInt (13, 45) >>= \n -> vectorOf n (some_ p)), (1, chooseInt (2, 20) >>= \n -> concat <$> vectorOf n ((++) <$> word <*> gap)), (1, elements ["0x10", "0b11", "0o17", "1e3", "-5", "+5", " 7", "7 ", "007", "1_000", "1.5", "(5)", "-0"])]
    where word = chooseInt (1, 9) >>= \n -> vectorOf n (elements "aeinorst")
          gap = frequency [(8, pure " "), (3, elements [". ", ", ", ".  "]), (2, elements ["\n", "\n\n", "-", ""])]

instance Some a => Some [a] where
  some_ = several
  less = shrinkList less
  shown _ = showl
    where showl xs = showChar '[' . foldr (.) id (drop 1 (concat [[showString ", ", shown 0 x] | x <- xs])) . showChar ']'

-- | A function that returns an arbitrary value for each argument, and the same
-- value for the same argument. The value depends on how the argument is
-- shown.
instance (Some a, Some b) => Some (a -> b) where
  some_ p = do
    s <- getSize; seed <- chooseInt (0, 1000000)
    pure (\x -> let k = foldl (\h c -> (h * 131 + ord c) `mod` 1000003) seed (shown 0 x "") in unGen (some_ p) (mkQCGen k) s)
  less _ = []
  shown _ _ = showString "<a function>"

-- | An order that does not distinguish all values: it compares only the first
-- number.
data Rough = Rough Int Int
instance Eq Rough where Rough a _ == Rough b _ = a == b
instance Ord Rough where compare (Rough a _) (Rough b _) = compare a b

-- | The depth of the smallest value of each type, 1000 where there is none; a
-- type inside a list or `Maybe` may be missing.
depthOf :: [(Name, [Con])] -> Name -> Int
depthOf known = at (settled (map (const 1000) known))
  where
    at ds x = maybe 0 id (lookup x (zip (map fst known) ds))
    settled ds = let next = map (\(_, cs) -> 1 + minimum (999 : map (conDepth (at ds)) cs)) known in if next == ds then ds else settled next

conDepth :: (Name -> Int) -> Con -> Int
conDepth d c = maximum (0 : concatMap (map d . direct) (fields c))

direct :: Type -> [Name]
direct = \case { AppT ListT _ -> []; AppT (ConT m) _ | m == ''Maybe -> []; AppT f x -> direct f ++ direct x; ConT n -> [n]; _ -> [] }

fields :: Con -> [Type]
fields = \case { NormalC _ fs -> map snd fs; RecC _ fs -> [t | (_, _, t) <- fs]; InfixC a _ b -> [snd a, snd b]; ForallC _ _ c -> fields c; GadtC _ fs _ -> map snd fs; RecGadtC _ fs _ -> [t | (_, _, t) <- fs] }

conName :: Con -> Name
conName = \case { NormalC n _ -> n; RecC n _ -> n; InfixC _ n _ -> n; ForallC _ _ c -> conName c; GadtC ns _ _ -> firstOf ns; RecGadtC ns _ _ -> firstOf ns }
  where firstOf ns = case ns of n : _ -> n; [] -> error "conName"

-- | Instances for the data types that occur in these types and have none.
instancesFor :: [Type] -> Q [Dec]
instancesFor ts = grown ((== "Verdict") . nameBase) ts >>= \known -> concat <$> mapM (derive nameBase known) known

-- | The data types that occur in these types and have no instance, except those
-- that the first argument excludes: each with its variables and constructors.
grown :: (Name -> Bool) -> [Type] -> Q [(Name, [Name], [Con])]
grown out = grow [] . nub . concatMap names
  where
    names = \case { AppT f x -> names f ++ names x; ConT n -> [n]; ForallT _ _ t -> names t; _ -> [] }
    grow done [] = pure done
    grow done (n : ns)
      | n `elem` map fst (map (\(a, _, c) -> (a, c)) done) = grow done ns
      | otherwise = reify n >>= \case
          TyConI (DataD _ _ vs _ cs _) -> new vs cs
          TyConI (NewtypeD _ _ vs _ c _) -> new vs [c]
          TyConI (TySynD _ _ t) -> grow done (names t ++ ns)
          _ -> grow done ns
      where new vs cs = do
              there <- if null vs then isInstance ''Some [ConT n] else (not . null) <$> reifyInstances ''Some [foldl AppT (ConT n) (map (VarT . nameOf) vs)]
              if there || out n then grow done ns else grow ((n, map nameOf vs, cs) : done) (concatMap (concatMap names . fields) cs ++ ns)
    nameOf = \case { PlainTV v _ -> v; KindedTV v _ _ -> v }

-- | The arguments: how a constructor is written, all types that need an
-- instance, and the type that gets this one.
derive :: (Name -> String) -> [(Name, [Name], [Con])] -> (Name, [Name], [Con]) -> Q [Dec]
derive written known = let depth = depthOf [(a, c) | (a, _, c) <- known] in \(t, vs, cs) -> do
  let own c = conDepth depth c
      least = minimum (1000 : map own cs)
      make c = do
        let k = length (fields c)
        foldl (\f _ -> [| $f <*> some_ $(varE (mkName "p")) |]) [| pure $(conE (conName c)) |] (fields c) >>= \g -> if k == 0 then pure g else [| scale (\s -> max 0 ((s - 1) `div` k)) $(pure g) |]
      small = [make c | c <- cs, own c == least]
      showing c = do
        xs <- mapM (const (newName "x")) (fields c); p <- newName "p"
        clause [varP p, conP (conName c) (map varP xs)] (normalB [| showParen ($(varE p) > 10 && $(litE (integerL (toInteger (length xs)))) > (0 :: Int)) (showString $(stringE (written (conName c))) . $(foldr (\x r -> [| showChar ' ' . shown 11 $(varE x) . $r |]) [| id |] xs)) |]) []
      lessening c = do
        xs <- mapM (const (newName "x")) (fields c)
        let parts = [varE x | (x, ty) <- zip xs (fields c), ty == foldl AppT (ConT t) (map VarT vs)]
            each' = [ [| map $(do { y <- newName "y"; lamE [varP y] (foldl appE (conE (conName c)) [varE (if j == i then y else z) | (j, z) <- zip [0 :: Int ..] xs]) }) (less $(varE x)) |] | (i, x) <- zip [0 ..] xs]
            flat = [conE (conName c') | c' <- cs, null (fields c'), not (null xs)]
        clause [conP (conName c) (map varP xs)] (normalB [| $(listE flat) ++ $(listE parts) ++ concat $(listE each') |]) []
  (: []) <$> instanceD (mapM (\v -> [t| Some $(varT v) |]) vs) [t| Some $(pure (foldl AppT (ConT t) (map VarT vs))) |]
    [ funD 'some_ [clause [varP (mkName "p")] (normalB [| shared 1 $(varE (mkName "p")) $ sized (\s -> if s <= 0 then oneof $(listE small) else oneof $(listE (map make cs))) |]) []]
    , funD 'less (map lessening cs), funD 'shown (map showing cs) ]

instance Some Rough where
  some_ p = shared 1 p (Rough <$> some_ p <*> some_ p)
  less (Rough a b) = [Rough c b | c <- less a] ++ [Rough a c | c <- less b]
  shown p (Rough a b) = showParen (p > 10) (showString "Rough " . showsPrec 11 a . showChar ' ' . showsPrec 11 b)

tupled :: [ShowS] -> ShowS
tupled xs = showChar '(' . foldr (.) id (drop 1 (concat [[showString ", ", x] | x <- xs])) . showChar ')'

instance Some () where { some_ _ = pure (); less _ = []; shown = showsPrec }
instance (Some a, Some b) => Some (a, b) where
  some_ p = (,) <$> some_ p <*> some_ p
  less (a, b) = [(x, b) | x <- less a] ++ [(a, x) | x <- less b]
  shown _ (a, b) = tupled [shown 0 a, shown 0 b]
instance (Some a, Some b, Some c) => Some (a, b, c) where
  some_ p = (,,) <$> some_ p <*> some_ p <*> some_ p
  less (a, b, c) = [(x, b, c) | x <- less a] ++ [(a, x, c) | x <- less b] ++ [(a, b, x) | x <- less c]
  shown _ (a, b, c) = tupled [shown 0 a, shown 0 b, shown 0 c]
instance (Some a, Some b, Some c, Some d) => Some (a, b, c, d) where
  some_ p = (,,,) <$> some_ p <*> some_ p <*> some_ p <*> some_ p
  less (a, b, c, d) = [(x, b, c, d) | x <- less a] ++ [(a, x, c, d) | x <- less b] ++ [(a, b, x, d) | x <- less c] ++ [(a, b, c, x) | x <- less d]
  shown _ (a, b, c, d) = tupled [shown 0 a, shown 0 b, shown 0 c, shown 0 d]
