{-# LANGUAGE GHC2024, TemplateHaskell, UndecidableInstances #-}
-- | Makes the pool of the step `run`: calls of the functions of a module, as
-- Haskell text, with GHC's results in the form in which the machine prints
-- a value. The arguments depend on the types: small values, the edges of
-- numbers, and arguments that are undefined or partly so. Each name is
-- checked by its type before any code is generated for it, so a name whose
-- arguments cannot be drawn does not affect the others.
module Cases (Drawn (..), Arg (..), Value (..), Cell (..), drawn, instances, callOf, textOf, told, cases) where

import Control.Exception (AsyncException (..), NonTermination (..), evaluate, fromException, try)
import Control.Monad (unless, when)
import Data.Char (isAlpha, ord)
import Data.Int
import Data.List (isInfixOf, nub)
import Data.Maybe (fromMaybe)
import Data.Word
import Language.Haskell.TH
import Numeric.Natural (Natural)
import Some
import System.Environment (lookupEnv)
import System.IO (BufferMode (..), hSetBuffering, stdout)
import System.Timeout (timeout)
import Test.QuickCheck (frequency)
import Test.QuickCheck.Gen (Gen, resize, unGen)
import Test.QuickCheck.Random (mkQCGen)

-- | `cell`: a value as the machine prints it, constructor/fields and numbers
-- from the left; a newtype is printed as what is in it. `matches`: whether
-- the second value matches the first one, taken as a pattern.
class Cell a where { cell :: a -> [String]; matches :: a -> a -> Bool }

plain :: Integral a => a -> [String]
plain n = [show (toInteger n)]
instance Cell Natural where { cell = plain; matches = (==) }
instance Cell Integer where { cell = plain; matches = (==) }
$(concat <$> mapM (\t -> [d| instance Cell $(conT t) where { cell n = "0/1" : plain n; matches = (==) } |]) [''Int, ''Int8, ''Int16, ''Int32, ''Int64, ''Word, ''Word8, ''Word16, ''Word32, ''Word64])
instance Cell Char where { cell c = ["0/1", show (ord c)]; matches = (==) }
instance Cell Double where { cell d = [show d]; matches = (==) }
instance Cell a => Cell [a] where
  cell = \case { [] -> ["0/0"]; x : xs -> "1/2" : cell x ++ cell xs }
  matches (x : xs) ys = case ys of { y : ys' -> matches x y && matches xs ys'; [] -> False }
  matches [] ys = null ys
instance Cell (a -> b) where { cell f = f `seq` ["closure"]; matches _ _ = error "a function as a pattern" }
instance Cell () where { cell () = ["0/0"]; matches () () = True }
instance (Cell a, Cell b) => Cell (a, b) where { cell (a, b) = "0/2" : cell a ++ cell b; matches (a, b) (x, y) = matches a x && matches b y }
instance (Cell a, Cell b, Cell c) => Cell (a, b, c) where { cell (a, b, c) = "0/3" : cell a ++ cell b ++ cell c; matches (a, b, c) (x, y, z) = matches a x && matches b y && matches c z }
instance (Cell a, Cell b, Cell c, Cell d) => Cell (a, b, c, d) where
  cell (a, b, c, d) = "0/4" : cell a ++ cell b ++ cell c ++ cell d
  matches (a, b, c, d) (x, y, z, u) = matches a x && matches b y && matches c z && matches d u

-- larger tuples, which programs of nofib use
$(concat <$> mapM (\n -> do
    ts <- mapM (const (newName "t")) [1 .. n]; xs <- mapM (const (newName "x")) [1 .. n]; ys <- mapM (const (newName "y")) [1 .. n]
    let { t = pure (foldl AppT (TupleT n) (map VarT ts)); of' c = pure [AppT (ConT c) (VarT v) | v <- ts]; pat = tupP . map varP; each f g = foldr1 g (map f xs) }
    sequence
      [ instanceD (of' ''Cell) [t| Cell $t |]
          [ funD 'cell [clause [pat xs] (normalB [| $(stringE ("0/" ++ show n)) : $(each (\x -> [| cell $(varE x) |]) (\a b -> [| $a ++ $b |])) |]) []]
          , funD 'matches [clause [pat xs, pat ys] (normalB (foldr1 (\a b -> [| $a && $b |]) [ [| matches $(varE x) $(varE y) |] | (x, y) <- zip xs ys ])) []] ]
      , instanceD (of' ''Some) [t| Some $t |]
          [ funD 'some_ [clause [varP (mkName "p")] (normalB (foldl (\f _ -> [| $f <*> some_ $(varE (mkName "p")) |]) [| pure $(conE (tupleDataName n)) |] xs)) []]
          , funD 'less [clause [wildP] (normalB [| [] |]) []]
          , funD 'shown [clause [wildP, pat xs] (normalB [| showChar '(' . $(each (\x -> [| shown 0 $(varE x) |]) (\a b -> [| $a . showString ", " . $b |])) . showChar ')' |]) []] ] ]) [5 .. 8])

-- | An argument: its text and value, and alternatives that are undefined,
-- completely or from some point of a list on.
class Arg a where arg :: Pool -> Gen (String, a, [(String, a)])
type Undefined a = [(String, a)]
whole' :: Undefined a
whole' = [("Prelude.undefined", undefined)]

constant' :: Arg b => Pool -> Gen (String, a -> b, Undefined (a -> b))
constant' p = (\(t, y, _) -> ("(\\_ -> " ++ t ++ ")", const y, whole')) <$> arg p
-- | A function that returns one value for one argument, and another value for
-- all others.
told' :: (Some a, Cell a, Arg b) => Pool -> Gen (String, a -> b, Undefined (a -> b))
told' p = do
  v <- some_ p; (s, y, _) <- arg p; (t, z, _) <- arg p
  -- the plugin does not support a negative number in a pattern
  if '-' `elem` shown 11 v "" then constant' p else pure ("(\\x -> case x of { " ++ shown 11 v " -> " ++ s ++ "; _ -> " ++ t ++ " })", \x -> if matches v x then y else z, whole')
instance {-# OVERLAPPABLE #-} (Some a, Cell a, Arg b) => Arg (a -> b) where arg p = frequency [(1, constant' p), (2, told' p)]
instance {-# OVERLAPPING #-} (Some a, Cell a, Arg a) => Arg (a -> a) where arg p = frequency [(1, constant' p), (2, told' p), (1, pure ("(\\x -> x)", id, whole'))]
instance {-# OVERLAPPING #-} Some a => Arg [a] where
  arg p = (\xs -> (shown 11 xs "", xs, whole' ++ [("(" ++ concatMap (\x -> shown 6 x " : ") ys ++ "Prelude.undefined)", ys ++ undefined) | not (null xs), let ys = take (length xs `div` 2) xs])) <$> some_ p
instance {-# OVERLAPPABLE #-} Some a => Arg a where arg p = (\x -> (shown 11 x "", x, whole')) <$> some_ p

-- | The calls of a value: first the one that was drawn, and then those in which
-- one argument at a time is undefined; each with the texts of its arguments
-- and its result.
class Value p where value :: Pool -> p -> Gen [([String], [String])]
instance {-# OVERLAPPING #-} (Arg a, Value p) => Value (a -> p) where
  value pool p = do
    (t, x, others) <- arg pool; s <- value pool (p x); more <- mapM (\(u, y) -> map (\(ts, r) -> (u : ts, r)) . take 1 <$> value pool (p y)) others
    pure (map (\(ts, r) -> (t : ts, r)) s ++ concat more)
instance {-# OVERLAPPABLE #-} Cell r => Value r where value _ r = pure [([], cell r)]

-- | A name, with one of these: the text by which it is called and its calls,
-- which are all calls that exist if there are as many as the number says; the
-- elements of a list without arguments; the reason why there are no calls; or
-- calls that somebody has written, each with its result.
data Drawn = Drawn String String (Maybe Int) (Pool -> Gen [([String], [String])]) | Elements String String [[String]] | Not String String | Written String String [(String, [String])]

isSay, isVerdict :: Name -> Bool
isSay c = nameBase c == "Say" && nameModule c == Just "Say"
isVerdict c = nameBase c == "Verdict" && nameModule c == Just "Say"

-- | A name as an expression, with the module that defines it.
full :: Name -> String
full c = let { b = nameBase c; m = maybe "" (++ ".") (nameModule c) } in if any isAlpha (take 1 b) || take 1 b == "_" then m ++ b else "(" ++ m ++ b ++ ")"

-- | The instances for all types that the calls of these names need.
instances :: [String] -> Q [Dec]
instances = instancesOf . map mkName

instancesOf :: [Name] -> Q [Dec]
instancesOf ns = do
  ts <- concat <$> mapM (\n -> recover (pure []) (called n >>= either (const (pure [])) (\(_, _, ts) -> (\bad -> if null bad then ts else []) . concat <$> mapM lacking ts))) ns
  known <- grown (const False) ts
  concat <$> sequence [concat <$> mapM (derive full known) known, concat <$> mapM cellOf known, concat <$> mapM argOf [t | t@(_, _, cs) <- known, any withArrow (concatMap fields cs)]]
 where
  -- a type that contains a function: its constructor is applied to what `arg`
  -- gives for the type of the function
  withArrow = \case { AppT f x -> withArrow f || withArrow x; ArrowT -> True; _ -> False }
  argOf (t, vs, cs) = do
    let made c = do { xs <- mapM (const (newName "x")) (fields c); ts <- mapM (const (newName "t")) (fields c)
          ; doE ([bindS (tupP [varP s, varP x, wildP]) [| arg $(varE (mkName "p")) |] | (s, x) <- zip ts xs]
              ++ [noBindS [| pure ("(" ++ $(stringE (full (conName c))) ++ concatMap (' ' :) $(listE (map varE ts)) ++ ")", $(foldl appE (conE (conName c)) (map varE xs)), whole') |]]) }
    (: []) <$> instanceWithOverlapD (Just Overlapping) (pure (nub [AppT (ConT ''Arg) f | c <- cs, f <- fields c])) [t| Arg $(pure (foldl AppT (ConT t) (map VarT vs))) |]
      [funD 'arg [clause [varP (mkName "p")] (normalB [| frequency $(listE [ [| (1, $(made c)) |] | c <- cs ]) |]) []]]
  cellOf (t, vs, cs) = do
    new <- reify t >>= \case { TyConI NewtypeD {} -> pure True; _ -> pure False }
    -- in a type of a package a field can be stored without its constructor,
    -- such as the size in a map; the program is printed as GHC has it at -O0,
    -- where this is so for none of its fields
    let unpacked c = if namePackage t == Just "main" then pure (map (const False) (fields c)) else map (== DecidedUnpack) <$> reifyConStrictness (conName c)
    let { size c = length (fields c); pat c xs = conP (conName c) (map varP xs)
        ; printed (i, c) = do { xs <- mapM (const (newName "x")) (fields c); us <- unpacked c
            ; clause [pat c xs] (normalB (foldl (\e (x, u) -> [| $e ++ $(if u then [| drop 1 |] else [| id |]) (cell $(varE x)) |]) (if new then [| [] |] else [| [$(stringE (show i ++ "/" ++ show (size c)))] |]) (zip xs us))) [] }
        ; fits c = do { xs <- mapM (const (newName "x")) (fields c); ys <- mapM (const (newName "y")) (fields c)
            ; clause [pat c xs, pat c ys] (normalB (foldr (\(x, y) e -> [| matches $(varE x) $(varE y) && $e |]) [| True |] (zip xs ys))) [] } }
    (: []) <$> instanceD (mapM (\v -> [t| Cell $(varT v) |]) vs) [t| Cell $(pure (foldl AppT (ConT t) (map VarT vs))) |]
      [funD 'cell (map printed (zip [0 :: Int ..] cs)), funD 'matches (map fits cs ++ [clause [wildP, wildP] (normalB [| False |]) []])]

-- | The parts of a type that have no generator: 'Some' has none, and none can
-- be made. GHC does not report which instances of a class this module has, so
-- the structure of the type is examined, each type once.
lacking :: Type -> Q [String]
lacking = go [] . (: [])
 where
  go _ [] = pure []
  go seen (t : ts) = case t of
    AppT f x -> go seen (f : x : ts)
    ConT c | c `elem` seen -> go seen ts
           | otherwise -> recover (pure (Left [no c])) (reify c >>= \case
      TyConI (TySynD _ _ u) -> pure (Right [u])
      TyConI (DataD _ _ vs _ cs _) -> made c vs cs
      TyConI (NewtypeD _ _ vs _ con _) -> made c vs [con]
      _ -> isInstance ''Some [t] >>= \ok -> pure (if ok then Right [] else Left [no c])) >>= either pure (\us -> go (c : seen) (us ++ ts))
    TupleT k | k > 8 -> pure ["a tuple of " ++ show k]
    ForallT {} -> pure ["a type with a forall inside"]
    _ -> go seen ts
  no c = "no values of the type " ++ nameBase c
  made c vs cs = do
    there <- if null vs then isInstance ''Some [ConT c] else pure False
    pure (if there then Right [] else if null cs || any higher vs || any equalities cs then Left [no c] else Right (concatMap (\con -> case con of { ForallC {} -> [ForallT [] [] (ConT c)]; _ -> fields con }) cs))
  higher = \case KindedTV _ _ (AppT _ _) -> True; _ -> False
  equalities = \case GadtC {} -> True; RecGadtC {} -> True; _ -> False

-- | The number of values that the types of the arguments have together, if
-- there are few.
few :: [Type] -> Q (Maybe Int)
few ts = fmap product . sequence <$> mapM (one (4 :: Int)) ts
 where
  one k t = case t of
    TupleT 0 -> pure (Just 1)
    ConT c | k > 0 -> recover (pure Nothing) (reify c >>= \case
      TyConI (DataD _ _ [] _ cs@(_ : _) _) | all plainCon cs -> fmap sum . sequence <$> mapM (fmap (fmap product . sequence) . mapM (one (k - 1)) . fields) cs
      TyConI (NewtypeD _ _ [] _ con _) | plainCon con -> fmap product . sequence <$> mapM (one (k - 1)) (fields con)
      _ -> pure Nothing)
    _ -> pure Nothing
  plainCon = \case { NormalC _ _ -> True; RecC _ _ -> True; InfixC {} -> True; _ -> False }

-- | The calls of each name, which is identified by the text beside it.
drawn :: [(String, String)] -> Q Exp
drawn ns = listE (map (\(as, n) -> called (mkName n) >>= \case
  Left why -> [| Not $(stringE as) $(stringE why) |]
  Right (text, e, ts) -> do
    bad <- concat <$> mapM lacking ts; size <- few (drop 1 (reverse ts))
    case (bad, ts) of
      (w : _, _) -> [| Not $(stringE as) $(stringE w) |]
      (_, [AppT ListT _]) -> [| Elements $(stringE as) $(stringE text) (map cell $(pure e)) |]
      _ -> [| Drawn $(stringE as) $(stringE text) $(maybe [| Nothing |] (\k -> [| Just k |]) size) (\p -> value p $(pure e)) |]) ns)

-- | For calls that somebody has written: the name as a value, and its text.
callOf, textOf :: String -> Q Exp
callOf n = called (mkName n) >>= either fail (\(_, e, _) -> pure e)
textOf n = called (mkName n) >>= either fail (\(t, _, _) -> stringE t)

-- | How a name is called: its text, its expression, and the types of its
-- arguments and of its result. A type variable becomes 'Natural', or the
-- first type that has all instances required of it. For each newtype that
-- contains a function, the selector is applied to the value.
called :: Name -> Q (Either String (String, Exp, [Type]))
called n = reify n >>= \case
  VarI _ t _ -> do
    let { (vs, ctx, body) = opened t; name = full n }
    at' <- mapM (\v -> recover (pure Nothing) (chosen [c | AppT c (VarT w) <- ctx, w == v])) vs
    if any (\case { AppT _ (VarT _) -> False; AppT (ConT c) _ -> nameBase c /= "IP"; AppT (AppT (ConT c) _) _ -> nameBase c /= "IP"; ConT c -> nameBase c /= "HasCallStack"; _ -> True }) ctx then pure (Left "a class of more than one variable")
    else case sequence at' of
      Nothing -> pure (Left "no type with the instances that it asks for")
      Just ts -> let u = subst (zip vs ts) body in
        if null vs then walk (6 :: Int) name (VarE n) (0 :: Int) u else walk 6 ("(" ++ name ++ " :: " ++ unwords (words (pprint u)) ++ ")") (SigE (VarE n) u) 0 u
  _ -> pure (Left "no function")
 where
  opened = \case ForallT vs ctx t -> let (a, b, c) = opened t in (map nameOf vs ++ a, ctx ++ b, c); t -> ([], [], t)
  nameOf = \case PlainTV v _ -> v; KindedTV v _ _ -> v
  chosen cs = firstM (\u -> and <$> mapM (\c -> case c of ConT k -> recover (pure False) (isInstance k [u]); _ -> pure False) cs) . ([ConT ''Natural | True] ++) . ([ConT ''Int, ListT, ConT ''Maybe] ++) . concat =<< mapM heads cs
  heads = \case ConT k -> recover (pure []) (reify k >>= \case ClassI _ is -> pure [u | InstanceD _ _ (AppT _ u@(ConT _)) _ <- is]; _ -> pure []); _ -> pure []
  firstM p = \case [] -> pure Nothing; x : r -> p x >>= \ok -> if ok then pure (Just x) else firstM p r
  subst s = \case VarT v | Just u <- lookup v s -> u; AppT f x -> AppT (subst s f) (subst s x); ForallT vs c t -> ForallT vs c (subst s t); t -> t
  spread t = go t [] where go x as = case x of AppT f a -> go f (a : as); _ -> (x, as)
  bare t = case spread t of
    (ConT c, as) | not (isSay c) -> recover (pure t) (reify c >>= \case TyConI (TySynD _ vs u) -> bare (foldl AppT (subst (zip (map nameOf' vs) as) u) (drop (length vs) as)); _ -> pure t)
    _ -> pure t
  nameOf' = \case PlainTV v _ -> v; KindedTV v _ _ -> v
  -- the value applied to M arguments, with a function around it
  around m f shown' text e = do
    xs <- mapM (\i -> newName ("x" ++ show i)) [1 .. m]; let names = map (\i -> "x" ++ show i) [1 .. m]; inner = unwords (text : names)
    pure ("(" ++ concat ["\\" ++ unwords names ++ " -> " | m > 0] ++ shown' (if m > 0 then "(" ++ inner ++ ")" else inner) ++ ")", (if m > 0 then LamE (map VarP xs) else id) (f (foldl AppE e (map VarE xs))))
  walk k text e m t0 = bare t0 >>= \t -> case spread t of
    _ | k == 0 -> pure (Left "a newtype in a newtype without end")
    (ArrowT, [a, b]) -> (\a' -> fmap (\(x, y, z) -> (x, y, a' : z)) <$> walk k text e (m + 1) b) =<< bare a
    -- a property is called with the effort 64
    (ConT c, _) | isSay c -> lookupTypeName "Say.Verdict" >>= \v -> (\(text', e') -> Right (text', e', [ConT (fromMaybe (mkName "Say.Verdict") v)])) <$> around m (\f -> AppE f (LitE (IntegerL 64))) (++ " 64") text e
    (ConT c, as) -> recover (done t) (reify c >>= \case
      TyConI (NewtypeD _ _ vs _ con _) | Just (sel, f) <- field con -> do
        inner <- bare (subst (zip (map nameOf' vs) as) f)
        case inner of
          AppT (AppT ArrowT _) _ -> do
            g <- newName "g"
            (text', e') <- around m (AppE (maybe (LamE [ConP (conName con) [] [VarP g]] (VarE g)) VarE sel)) (\f' -> maybe ("(\\(" ++ full (conName con) ++ " g) -> g)") full sel ++ " " ++ (if m > 0 then f' else "(" ++ f' ++ ")")) text e
            walk (k - 1) text' e' m inner
          _ -> done t
      _ -> done t)
    _ -> done t
   where done t = pure (Right (text, e, [t]))
  field = \case RecC _ [(s, _, f)] -> Just (Just s, f); NormalC _ [(_, f)] -> Just (Nothing, f); _ -> Nothing

-- | GHC's result for a call whose value is also known from elsewhere, with a
-- message if the two differ.
told :: Cell r => r -> r -> [String]
told known r = if cell known == cell r then cell r else "otherwise than what is written after the call:" : cell r

-- | Prints for each name its calls, or why there are none, separated by tabs:
-- the name, where the call is from, how the name is called, the arguments,
-- GHC's value, @raise@ or @endless@.
--
-- A line with `begun` comes before the calls of each name, so that a run that
-- is cut off shows at which name that happened. SKIP has the names that get no
-- calls, and SMALL those that get no edges.
cases :: Int -> [Drawn] -> IO ()
cases count ds = do
  hSetBuffering stdout LineBuffering
  [skip, small] <- mapM (fmap (maybe [] words) . lookupEnv) ["SKIP", "SMALL"]; factor <- maybe 1 read <$> lookupEnv "SLOW" :: IO Double
  let { ms x = round (x * factor * 1000)
      ; within x r = try (timeout (ms x) (evaluate (length (concat r) `seq` r))) >>= \case { Right v -> pure (unwords <$> v); Left e | thrown e -> pure (Just "raise"); _ -> pure Nothing }
      -- a run that does not terminate can also use up the memory, or be
      -- detected by GHC
      ; thrown e = case (fromException e, fromException e) of { (Just StackOverflow, _) -> False; (Just HeapOverflow, _) -> False; (_, Just NonTermination) -> False; _ -> True }
      ; settled (i, (ts, r)) = within 20 ts >>= \case
          Just us | us /= "raise", length us < 300, not ("<a function>" `isInfixOf` us) -> maybe [] (\v -> [(i > 0, (us, v)) | length v < 4000]) <$> within 5 r
          _ -> pure []
      ; drawnAt pool size gen n = concat <$> mapM (\i -> concat <$> mapM settled (zip [0 :: Int ..] (unGen (resize size (gen (pool i))) (mkQCGen i) size))) [1 .. n]
      ; go d = let n = named d in unless (n `elem` skip) $ line [n, "begun", "", "", ""] >> case d of
          Not _ why -> line [n, "none", why, "", ""]
          Written _ text cs -> mapM_ (\(t, r) -> within 5000 r >>= \v -> line [n, "written", text, t, maybe "endless" id v]) cs
          Elements _ text vs -> elements n text (0 :: Int) vs
          Drawn _ text size gen -> do
            rs <- drawnAt (const Small) 5 gen (6 * count); es <- if n `elem` small || size /= Nothing then pure [] else drawnAt Pool 8 gen count
            let { of' u xs = nub [r | (v, r) <- xs, u == v]; good = take count (of' False rs); edges = take (count `div` 2) (filter (`notElem` good) (of' False es)) }
            when (null good) (line [n, "none", "no call has an end and a short text", "", ""])
            when (size == Just (length good)) (line [n, "all", "", "", ""])
            mapM_ (\(w, (ts, r)) -> line [n, w, text, ts, r]) (map ("drawn",) good ++ map ("edge",) edges ++ map ("undefined",) (take 5 (of' True rs)))
      ; elements n text i vs = try (timeout (ms (if i == 0 then 2000 else 20)) (evaluate vs)) >>= \case
          Right (Just []) -> line [n, "end", text, show i, ""]
          Right (Just (v : r)) | i < 200 -> within 20 v >>= \x -> line [n, "element", text, show i, maybe "endless" id x] >> elements n text (i + 1) r
          Left e | thrown e -> line [n, "end", text, show i, "raise"]
          _ -> line [n, "open", text, show i, ""] }
  mapM_ go ds; line ["", "done", "", "", ""]
 where
  line = putStrLn . foldr1 (\a b -> a ++ "\t" ++ b)
  named = \case { Drawn n _ _ _ -> n; Elements n _ _ -> n; Not n _ -> n; Written n _ _ -> n }
