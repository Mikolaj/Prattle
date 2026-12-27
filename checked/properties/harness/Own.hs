{-# LANGUAGE GHC2024, MultiWayIf, TemplateHaskell, UndecidableInstances #-}
-- | Which programs have all the properties, besides the given one? This
-- answers two questions about the properties of one module, for
-- `scenarios/scenarios.sh own`.
--
-- Can each of them fail at all? As in `Others.hs`, the answer of a function is
-- replaced at one input. But the input is one that the properties reach, and
-- not one that is drawn from its type: a property that builds a text out of
-- numbers reaches texts that no generator of texts makes. So all runs at small
-- arguments are recorded with the inputs that they reach, and only the runs
-- that reached the changed input are repeated.
--
-- And which other functions have all the properties? The function is changed
-- everywhere, by the simple rules of `Bend` on one of its arguments or on its
-- answer.
module Own (changes, own) where

import Check (Case (..), One (..), answer, slow)
import Control.Exception (AsyncException (..), SomeException, evaluate, fromException, try)
import Control.Monad (forM, forM_, when)
import Data.Bits (xor)
import Data.Char (isAlpha, isDigit, isSpace, ord, toLower, toUpper)
import Data.IORef
import Data.Function (on)
import Data.List (dropWhileEnd, foldl', intercalate, isInfixOf, nub, nubBy, sort, sortOn)
import qualified Data.Map.Strict as M
import Language.Haskell.TH
import Numeric.Natural (Natural)
import Said (takeNoted)
import Say (Verdict (..))
import Some
import System.Environment (getArgs)
import System.IO (BufferMode (..), hSetBuffering, stdout)
import System.IO.Unsafe (unsafePerformIO)
import System.Timeout (timeout)
import Test.QuickCheck.Gen (unGen)
import Test.QuickCheck.Random (mkQCGen)
import GHC.Clock (getMonotonicTime)
import GHC.Exts (Any)
import Unsafe.Coerce (unsafeCoerce)

-- | A call: the function and its arguments, as a number and as text, and its
-- answer.
data Call = Call { key :: Int, text :: String, by :: String, value :: Any }

-- the fields of `Rule`: whether calls are recorded, a function, which of its
-- arguments is changed or, with 0, its answer, and the number of the rule
data Mode = Note | Replace [(Int, Any)] | Rule Bool String Int Int

{-# NOINLINE mode #-}
mode :: IORef Mode
mode = unsafePerformIO (newIORef (Replace []))

{-# NOINLINE calls #-}
calls :: IORef [Call]
calls = unsafePerformIO (newIORef [])

-- | Operations on the answers of a function: smaller and changed ones, and the
-- text of one.
data Answers = Answers { other :: Any -> [Any], written :: Any -> String }

class Changes t where
  change :: String -> [String] -> t -> t
  rules :: Int -> t -> [(Int, Int, String)]
  answers :: t -> Answers
instance {-# OVERLAPPING #-} (Some a, Bend a, Changes b) => Changes (a -> b) where
  change f ks g x = change f (shown 11 x "" : ks) (g (bent f (length ks + 1) x))
  rules k g = [(k, i, "argument " ++ show k ++ " " ++ e) | (i, (e, _)) <- zip [0 ..] (bends @a)] ++ rules (k + 1) (g undefined)
  answers g = answers (g undefined)
instance (Some r, Bend r) => Changes r where
  change f ks r = unsafePerformIO $ do
    let t = unwords (f : reverse ks); k = hashed t
    readIORef mode >>= \case
      Note -> modifyIORef calls (Call k t f (unsafeCoerce r) :) >> pure r
      Replace vs -> pure (maybe r unsafeCoerce (lookup k vs))
      Rule False _ _ _ -> pure (bent f 0 r)
      Rule True _ _ _ -> let b = bent f 0 r in modifyIORef calls (Call k t f (unsafeCoerce b) :) >> pure b
  {-# NOINLINE change #-}
  rules _ _ = [(0, i, "answer " ++ e) | (i, (e, _)) <- zip [0 ..] (bends @r)]
  answers (_ :: r) = Answers (\x -> map unsafeCoerce (less (unsafeCoerce x :: r))) (\x -> shown 0 (unsafeCoerce x :: r) "")

-- | The hash of a text, so that a map of many long texts does not have to keep
-- them.
hashed :: String -> Int
hashed = foldl' (\h c -> (h `xor` ord c) * 1099511628211) 14695981039346656

-- | Applies the rule of this run to a value, if the rule is for this place.
bent :: Bend a => String -> Int -> a -> a
bent f k x = unsafePerformIO (readIORef mode >>= \case { Rule _ g j i | f == g, k == j -> pure (snd (bends !! i) x); _ -> pure x })
{-# NOINLINE bent #-}

data Changed = Changed String Answers [(Int, Int, String)]

-- | Defines each of these functions of the original module again, so that its
-- calls can be recorded and changed.
changes :: [Name] -> Q [Dec]
changes fs = concat <$> forM fs (\f -> do
  t <- reify f >>= \case { VarI _ t@(ForallT _ _ _) _ -> fail (pprint t ++ ": `own` takes no function with type variables"); VarI _ t _ -> pure t; _ -> fail (show f) }
  let new = mkName (nameBase f); s = stringE (nameBase f)
  sequence [ sigD new (pure t), valD (varP new) (normalB [| change $s [] $(varE f) |]) []
           , valD (varP (mkName ("changed_" ++ nameBase f))) (normalB [| Changed $s (answers $(varE f)) (rules 1 $(varE f)) |]) [] ])

-- | A run of a property: which one, the seed of its arguments, and whether
-- these are small. The arguments are made again each time, since a value that
-- was evaluated once would stay evaluated.
type Run = (Int, Int, Bool)

-- | Prints lines for @scenarios.py@, separated by tabs: @program P AT@ if a
-- property refuses the program itself; @property P passed|failed|none WHY@,
-- whether it refuses some other answer; @second F RULE WHERE@ for a rule that
-- gives another function with all the properties; and @function F TRIED ALL
-- WHY@ with the number of rules that were tried, the number of all rules, and
-- what was found.
own :: [Changed] -> [One] -> IO ()
own fs ones = do
  (count, budget) <- (\case { a : b : _ -> (read a, read b); _ -> (4000, 100) }) <$> getArgs :: IO (Int, Double)
  -- so that a run that is killed has already printed what it found
  hSetBuffering stdout LineBuffering
  began <- newIORef =<< getMonotonicTime
  let names = [n | One n _ _ _ <- ones]
      drawn (p, i, small) = case ones !! p of One _ _ wide g -> if small then unGen g (mkQCGen i) 5 else unGen wide (mkQCGen i) 30
      ran r = do
        x <- timeout (round (1000000 * slow)) (try (answer (claim (drawn r)))) :: IO (Maybe (Either SomeException Verdict))
        _ <- takeNoted
        pure (case x of
          Just (Right Yes) -> Just True
          Just (Right No) -> Just False
          Just (Left e) | show e == "<<timeout>>" || (fromException e :: Maybe AsyncException) `elem` map Just [HeapOverflow, StackOverflow] -> Nothing
                        | otherwise -> Just False
          -- this includes a part that is not evaluated: the answer is Unknown
          _ -> Nothing)
      within t = (\start now -> now < start + t * budget) <$> readIORef began <*> getMonotonicTime
  -- the runs, each with the calls that it makes
  noted <- concat <$> forM (zip [0 ..] names) (\(p, n) -> do
    -- for the characters of the calls that are kept, so that the memory use
    -- does not grow with the time
    room <- newIORef (12000000 `div` length names)
    let seeds = [(p, i, True) | i <- [1 .. count]] ++ [(p, i, False) | i <- [1 .. count `div` 8]]
        -- once the time of this property is over, no seed is drawn any more:
        -- drawing alone can take longer than everything else
        go _ [] = pure []
        go seen (r : rest) = ((&&) <$> within (0.3 * fromIntegral (p + 1) / fromIntegral (length names)) <*> ((> 0) <$> readIORef room)) >>= \ok -> let { as = args (drawn r); a = hashed (intercalate "|" as) } in if
          | not ok || null as -> pure []
          | M.member a seen -> go seen rest
          | otherwise -> do
              writeIORef mode Note; writeIORef calls []
              said <- ran r
              -- functions are left out, since any two have the same text
              cs <- filter (not . isInfixOf "<a function>" . text) . nubBy ((==) `on` key) <$> readIORef calls
              when (said == Just False) (row ["program", n, cut (intercalate " | " (args (drawn r)))])
              when (said == Just True) (modifyIORef' room (subtract (sum (map (length . text) cs))))
              ([(r, cs) | said == Just True, not (null cs)] ++) <$> go (M.insert a () seen) rest
    go M.empty seeds)
  let visits = M.fromListWith (\(a, b) (c, d) -> (a ++ c, b ++ d)) [(key c, ([c], [r])) | (r, cs) <- noted, c <- cs] :: M.Map Int ([Call], [Run])
      places = sortOn (\(cs, _) -> length (concatMap text (take 1 cs))) (M.elems visits)
      answersOf f = head [a | Changed g a _ <- fs, g == f]
      results f = nubBy ((==) `on` fst) (take 200 [(written (answersOf f) (value c), value c) | (c : _, _) <- spread 200 places, by c == f])
      pools = [(f, results f) | Changed f _ _ <- fs]
      others k c = let a = answersOf (by c); t = written a (value c)
                 in take k (nubBy ((==) `on` fst) [(u, v) | (u, v) <- spread (k `div` 2 + 1) [(written a v, v) | v <- other a (value c)] ++ spread (k `div` 2 + 1) (concat [p | (f, p) <- pools, f == by c]), u /= t])
  -- the time for what follows begins only when the inputs are sorted
  _ <- evaluate (length places); getMonotonicTime >>= \t -> modifyIORef' began (max (t - 0.3 * budget))
  said <- newIORef (M.empty :: M.Map Int (Int, Int)); tried <- newIORef (0 :: Int); refused <- newIORef (M.empty :: M.Map String (Int, Int))
  let count_ ref k x = modifyIORef' ref (M.insertWith (\(a, b) (c, d) -> (a + c, b + d)) k (if x then 1 else 0, 1))
      replaced vs r = writeIORef mode (Replace vs) >> ran r
  forM_ (take 250 places ++ spread 250 (drop 250 places)) $ \(cs, rs) -> forM_ (take 1 cs) $ \c -> within 0.55 >>= \ok -> when ok $ do
    modifyIORef' tried (+ 1)
    let runs = concat [take 25 [r | r@(q, _, _) <- rs, q == p] | p <- [0 .. length names - 1]]
    forM_ (others 14 c) (\(_, v) -> do
      heard <- forM (nub [q | (q, _, _) <- runs]) (\p -> do { no <- anyNo [replaced [(key c, v)] r | r@(q, _, _) <- runs, q == p]; count_ said p no; pure no })
      count_ refused (by c) (or heard))
  -- a property that has not refused anything yet gets more changes, also at the
  -- longest inputs, until it refuses one
  s0 <- readIORef said
  late <- concat <$> forM (zip [0 ..] names) (\(p, _) -> if maybe False ((> 0) . fst) (M.lookup p s0) then pure [] else do
    no <- anyNo [within 0.6 >>= \ok -> if ok then replaced [(key c, v)] r else pure Nothing | (r, cs) <- spread 300 [x | x@((q, _, _), _) <- noted, q == p], c <- cs, (_, v) <- others 60 c]
    pure [p | no])
  -- all answers that a run uses are replaced by the same one
  same <- forM (zip [0 ..] names) (\(p, _) -> do
    let mine = spread 100 [(r, cs) | (r@(q, _, _), cs) <- noted, q == p, length (nub (map by cs)) == 1]
    hs <- concat <$> forM mine (\(r, cs) -> forM (spread 5 (others 14 (head cs))) (\(_, v) -> within 0.7 >>= \ok -> if not ok then pure [] else (\x -> [x == Just False]) <$> replaced [(key c, v) | c <- cs] r))
    pure (length (filter id (concat hs)), length (concat hs)))
  s1 <- readIORef said; n <- readIORef tried; byFunction <- readIORef refused
  forM_ (zip3 [0 ..] names same) $ \(p, name, (a, b)) -> do
    let (no, all_) = M.findWithDefault (0, 0) p s1
        words' = "refuses " ++ share no all_ ++ " of the other answers at its inputs, " ++ share a b ++ " if all answers of a run are replaced by one"
    row (if | no > 0 || a > 0 -> ["property", name, "passed", words']
            | p `elem` late -> ["property", name, "passed", words' ++ ", some at longer inputs"]
            | null (args (drawn (p, 1, True))) -> ["property", name, "none", "not tried: it has no arguments, so it is worked out once and for all"]
            | all_ == 0 -> ["property", name, "none", "not tried: it came to no input of these functions"]
            | all_ < enough -> ["property", name, "none", "too few to say: " ++ words']
            | otherwise -> ["property", name, "failed", "CANNOT FAIL HERE: " ++ words'])
  -- the rules
  let runsOf p = [r | (r@(q, _, _), _) <- noted, q == p]
      few = concat (transposed [spread 150 (runsOf p) | p <- [0 .. length names - 1]]); more = [(p, i, False) | p <- [0 .. length names - 1], i <- [1001 .. 2000]] ++ map fst noted
  forM_ fs $ \(Changed f a rs) -> do
    count' <- newIORef (0 :: Int)
    passed <- concat <$> forM rs (\(k, i, e) -> do
      ok <- within 1.6
      when ok (modifyIORef' count' (+ 1))
      writeIORef mode (Rule False f k i)
      let inTime x = within 1.7 >>= \t -> if t then ran x else pure Nothing
      no <- if ok then anyNo (map inTime few) else pure True
      no' <- if no then pure True else anyNo (map inTime (spread 6000 more))
      late' <- not <$> within 1.7
      when (ok && late' && not no') (modifyIORef' count' (subtract 1))
      if no' || late' then pure [] else do
        -- a property may reach many long inputs, and there may be many such
        -- rules, so each gets at most a tenth of the time
        writeIORef mode (Rule True f k i); now <- getMonotonicTime; found <- newIORef M.empty
        forM_ (spread 4000 (map fst noted)) (\r -> getMonotonicTime >>= \t -> when (t < now + 0.1 * budget) (do
          -- of the calls of each run, only those that now have a different
          -- answer are kept
          writeIORef calls []; _ <- ran r; cs <- readIORef calls
          forM_ [(o, c) | c <- cs, by c == f, Just (o : _, _) <- [M.lookup (key c) visits], written a (value o) /= written a (value c)] (\(o, c) -> modifyIORef' found (M.insert (key c) (o, c)))))
        differ <- sortOn (length . text . fst) . M.elems <$> readIORef found
        pure [(e, differ, ())])
    writeIORef mode (Replace []); tried' <- readIORef count'
    forM_ [(e, d) | (e, d@(_ : _), _) <- passed] $ \(e, differ) -> forM_ (take 1 differ) $ \(x, c) ->
      row ["second", f, e, "it differs at " ++ show (length differ) ++ " inputs of the properties, as at " ++ cut (text x) ++ ": ours " ++ cut (written a (value x)) ++ ", the other " ++ cut (written a (value c))
        ++ ", looked at by " ++ unwords (nub [names !! p | (p, _, _) <- maybe [] snd (M.lookup (key x) visits)])]
    row ["function", f, show tried', show (length rs), show (length noted) ++ " runs came to " ++ show (length places) ++ " inputs, " ++ show n ++ " of them tried; some property refuses "
      ++ uncurry share (M.findWithDefault (0, 0) f byFunction) ++ " of the other answers there; " ++ show (length [() | (_, [], _) <- passed]) ++ " rules change nothing at an input that a property visits"]
  where
    row = putStrLn . intercalate "\t"
    -- if none of fewer answers was refused, that says nothing
    enough = 20 :: Int
    share a b = if b == 0 then "none of 0" else show (100 * a `div` b) ++ "% (" ++ show a ++ " of " ++ show b ++ ")"
    cut t = let u = tidy t in if length u > 200 then take 200 u ++ " .." else u
    anyNo [] = pure False
    anyNo (a : as) = a >>= \case { Just False -> pure True; _ -> anyNo as }
    transposed xss = case filter (not . null) xss of { [] -> []; yss -> map head yss : transposed (map tail yss) }

-- | Shows a list of characters as a text.
tidy :: String -> String
tidy s = case s of
  '[' : r@('\'' : _) | Just (t, rest) <- chars r -> show t ++ tidy rest
  c : r -> c : tidy r
  "" -> ""
  where
    chars :: String -> Maybe (String, String)
    chars r = case reads r of
      [(c, ',' : ' ' : rest)] -> (\(t, u) -> (c : t, u)) <$> chars rest
      [(c, ']' : rest)] -> Just ([c], rest)
      _ -> Nothing

-- | So many members of a list, at even distances.
spread :: Int -> [a] -> [a]
spread n xs = let l = length xs in if l <= n then xs else [x | (i, x) <- zip [0 ..] xs, (i * n) `mod` l < n]

-- ---- the rules

-- | Simple rules that change a value of a type, each with its English. A
-- function whose argument or answer goes through such a rule is another
-- function, everywhere and not only at one input. If the properties accept
-- it, a customer can say whether that matters to them.
class Bend a where
  bends :: [(String, a -> a)]

instance {-# OVERLAPPABLE #-} Bend a where bends = []

instance Bend Bool where bends = [("the opposite", not), ("always True", const True), ("always False", const False)]
instance Bend Integer where bends = number negate
instance Bend Int where bends = number negate
instance Bend Natural where bends = number id
instance Bend Double where bends = [("one more", (+ 1)), ("without its sign", abs), ("cut to a whole number", fromInteger . truncate . \x -> if isNaN x || isInfinite x then 0 else x)]
instance Bend Char where bends = [("a small letter", toLower), ("a capital letter", toUpper)]

number :: Integral a => (a -> a) -> [(String, a -> a)]
number minus = [("one more", (+ 1)), ("without its sign", abs), ("0 if negative", max 0), ("at most 100", min 100), ("with the other sign", minus), ("rounded down to tens", \n -> n - n `mod` 10)]

instance {-# OVERLAPPING #-} Bend [Char] where
  bends =
    [ ("in small letters", map toLower), ("in capital letters", map toUpper), ("without blanks at its ends", dropWhileEnd isSpace . dropWhile isSpace), ("with single blanks", \s -> if any isSpace s then unwords (words s) else s)
    , ("without any blank", filter (not . isSpace)), ("with a tab read as a blank", map (\c -> if c == '\t' then ' ' else c)), ("without zeros in front of its numbers", noZeros), ("with a comma for a point", map (\c -> if c == '.' then ',' else c))
    , ("without its first character", drop 1), ("without its last character", \s -> take (length s - 1) s), ("cut to ten characters", take 10), ("without its letters", filter (not . isAlpha)), ("without its digits", filter (not . isDigit))
    , ("without its last line", unlines . (\ls -> take (length ls - 1) ls) . lines), ("without its first line", unlines . drop 1 . lines), ("empty", const "") ]

noZeros :: String -> String
noZeros s = case break isDigit s of
  (a, "") -> a
  (a, b) -> let (n, rest) = span isDigit b; m = dropWhile (== '0') n in a ++ (if null m then "0" else m) ++ noZeros rest

instance {-# OVERLAPPABLE #-} (Bend a, Tell a) => Bend [a] where
  bends =
    [ ("turned round", reverse), ("without its first", drop 1), ("without its last", \xs -> take (length xs - 1) xs), ("only the first three", take 3), ("only the first ten", take 10), ("each member once", once), ("the first member twice", \xs -> take 1 xs ++ xs)
    , ("the last member twice", \xs -> xs ++ take 1 (reverse xs)), ("the first two exchanged", \case { x : y : r -> y : x : r; xs -> xs }), ("empty", const []), ("in order", sorted) ]
    ++ [("each " ++ e, map b) | (e, b) <- bends @a]
    ++ [("its first " ++ e, \case { x : r -> b x : r; [] -> [] }) | (e, b) <- bends @a]
    ++ [("its last " ++ e, \xs -> if null xs then [] else take (length xs - 1) xs ++ [b (last xs)]) | (e, b) <- bends @a]

-- | Members are compared by their text, so that no class of the program is
-- required.
class Tell a where tell :: a -> String
instance {-# OVERLAPPABLE #-} Tell a where tell _ = ""
instance Tell Integer where tell = padded
instance Tell Int where tell = padded . toInteger
instance Tell Natural where tell = padded . toInteger
instance {-# OVERLAPPING #-} Tell [Char] where tell = id
instance {-# OVERLAPPABLE #-} Tell a => Tell [a] where tell = concatMap (\x -> tell x ++ "\1")
instance (Tell a, Tell b) => Tell (a, b) where tell (a, b) = tell a ++ "\0" ++ tell b

padded :: Integer -> String
padded n = if n < 0 then '-' : padded (negate n) else let s = show n in replicate (30 - length s) '0' ++ s

once, sorted :: Tell a => [a] -> [a]
once xs = [x | (i, x) <- zip [0 :: Int ..] xs, tell x == "" || tell x `notElem` map tell (take i xs)]
sorted xs = if any (null . tell) xs then xs else map snd (foldr (\(t, x) ys -> let (a, b) = span ((< t) . fst) ys in a ++ (t, x) : b) [] [(tell x, x) | x <- xs])

instance (Bend a, Bend b) => Bend (a, b) where bends = [("first part " ++ e, \(a, b) -> (f a, b)) | (e, f) <- bends @a] ++ [("second part " ++ e, \(a, b) -> (a, f b)) | (e, f) <- bends @b]
instance (Bend a, Bend b, Bend c) => Bend (a, b, c) where
  bends = [("first part " ++ e, \(a, b, c) -> (f a, b, c)) | (e, f) <- bends @a] ++ [("second part " ++ e, \(a, b, c) -> (a, f b, c)) | (e, f) <- bends @b] ++ [("third part " ++ e, \(a, b, c) -> (a, b, f c)) | (e, f) <- bends @c]
instance Bend a => Bend (Maybe a) where bends = ("nothing", const Nothing) : [(e, fmap f) | (e, f) <- bends @a]
instance (Bend a, Bend b) => Bend (Either a b) where bends = [("a Left " ++ e, either (Left . f) Right) | (e, f) <- bends @a] ++ [("a Right " ++ e, fmap f) | (e, f) <- bends @b]
