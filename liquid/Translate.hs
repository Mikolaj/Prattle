{-# LANGUAGE GHC2024, MultiWayIf #-}
-- | From a signature of Liquid Haskell to a property in our form: its refined
-- arguments are premises, its refined result is the claim, and what an
-- abstract refinement stands for is an argument of the property.
--
-- No condition of a signature is dropped silently: each one gets a mark, and a
-- signature is refused if one is missing in the end.
--
-- Reads records from standard input, one on each line with its fields separated
-- by tabs, and prints one for each signature and for each helper.
module Main (main) where

import Control.Category ((>>>))
import Control.Monad
import Control.Monad.State.Strict
import Data.Functor.Identity
import Data.Char
import Data.List
import Data.Map.Lazy qualified as Lazy
import Data.Map.Strict (Map)
import Data.Map.Strict qualified as Map
import Data.Maybe
import Data.Set qualified as Set
import Refinement

-- | A claim; `Fits` is a call of a helper that checks whether a value fits a
-- refined data type.
data S = Is E | Both S S | If_ S S | Each E String S | Pairs E String String S | Fits String [Arg] E | Comes E | Open E String S deriving Show
data Arg = Pred_ P Int | Check String S | Anything deriving Show

-- | A data type: its variables, its abstract refinements, and its constructors
-- with their fields.
data Decl = Decl [String] [(String, T)] [(String, [(String, T)])]

-- | How comparisons of numbers are evaluated: in the number types of GHC; over
-- `Integer` where they contain a sum; or all of them over `Integer`.
data Mode = Plain | Exact | Wide deriving Eq

data Env = Env { insts :: Map String [T], conAt :: String -> String -> String, ownEq :: Bool, sums :: Mode, topName :: String, open_ :: String -> Bool, invariants :: [(T, String)], scope :: Scope, decls :: Map String (Either String Decl), types :: Map String T, have :: [String], unwritten :: [String], renamed :: Sub, spelled :: Map String String }
-- | What a translation collects: arguments that it adds to the property,
-- helpers, type variables that are instantiated at `Ordering`, functions made
-- to meet a condition (a name, its type and its text), names in use, and the
-- marks of these functions.
data St = St { extra :: [(String, String)], helpers :: Map String String, threes :: [String], made :: [(String, String, String)], used :: [String], same :: Map String String, kept :: [Int], loose_ :: [String] }
type M = StateT St (Either String)

bad :: String -> M a
bad = lift . Left

unit :: T -> Bool
unit = \case { TV "\7" _ -> True; TC c _ _ -> lastPart c `elem` ["()", "Proof"]; Ref _ t _ -> unit t; _ -> False }

both :: Maybe S -> Maybe S -> Maybe S
both a b = case (a, b) of { (Just x, Just y) -> Just (Both x y); (Nothing, y) -> y; (x, _) -> x }

says :: E -> Maybe S
says = \case { V "true" -> Nothing; V "_" -> Nothing; V "True" -> Nothing; O "&&" a b -> both (says a) (says b); O o a b | o `elem` ["=>", "==>"] -> maybe (says b) (\p -> If_ p <$> says b) (says a); Mark i e -> marked i <$> says e; e -> Just (Is e) }

-- | Gives the mark to each part of a condition.
marked :: Int -> S -> S
marked i = \case { Is e -> Is (Mark i e); Both a b -> Both (marked i a) (marked i b); If_ a b -> If_ (marked i a) (marked i b); s -> s }

-- | A condition in a premise, in a declaration, or in a statement whose proof
-- is not run: where evaluating it stops, it is unknown. `say` prints the mark
-- for this.
mild :: S -> S
mild = \case { s@(Is (A (V "\8") _)) -> s; Is e -> Is (A (V "\8") [e]); Both a b -> Both (mild a) (mild b); If_ a b -> If_ (mild a) (mild b); Each e x s -> Each e x (mild s); Pairs e x y s -> Pairs e x y (mild s); Open e q s -> Open e q (mild s)
             ; Fits f as e -> Fits f (map (\case { Check y s -> Check y (mild s); a -> a }) as) e; Comes e -> Comes e }

marksE :: E -> [Int]
marksE = \case { Mark i e -> i : marksE e; A f as -> concatMap marksE (f : as); O _ a b -> marksE a ++ marksE b; N a -> marksE a; If a b c -> concatMap marksE [a, b, c]; Lam _ e -> marksE e; TupE es -> concatMap marksE es; ListE es -> concatMap marksE es; _ -> [] }

marksS :: S -> [Int]
marksS = \case { Is e -> marksE e; Comes e -> marksE e; Both a b -> marksS a ++ marksS b; If_ a b -> marksS a ++ marksS b; Each e _ s -> marksE e ++ marksS s; Pairs e _ _ s -> marksE e ++ marksS s; Open e _ s -> marksE e ++ marksS s
                ; Fits _ as e -> marksE e ++ concatMap (\case { Check _ s -> marksS s; Pred_ (PE q) _ -> marksE q; Pred_ (PL _ q) _ -> marksE q; _ -> [] }) as }

conditions :: Applicative f => (E -> f E) -> T -> f T
conditions one = go where
  go = \case
    TV a ps -> TV a <$> traverse p ps
    TC c as ps -> TC c <$> traverse go as <*> traverse p ps
    List t ps -> List <$> go t <*> traverse p ps
    Tup xs ps -> Tup <$> traverse (\(n, t) -> (,) n <$> go t) xs <*> traverse p ps
    Fun n a b -> Fun n <$> go a <*> go b
    Ref v t e -> Ref v <$> go t <*> one e
    Exists bs t -> Exists <$> traverse (\(n, b) -> (,) n <$> go b) bs <*> go t
    TA t as -> TA <$> go t <*> traverse go as
  p = \case { PL xs e -> PL xs <$> one e; PE e -> PE <$> one e; PT xs t -> PT xs <$> go t }

-- | Gives a mark to each condition of a type that says something, counting from
-- a number.
marks :: T -> State (Int, [(Int, E)]) T
marks = conditions one where
  one e = if isNothing (says e) then pure e else state (\(i, es) -> (Mark i e, (i + 1, (i, e) : es)))

-- | Expresses the equations of the logic by the class `Same`, for a program
-- with a handwritten `==`, which may distinguish less.
structural :: E -> E
structural = go where
  go = \case { O o a b | o `elem` ["/=", "!="], not (any number [a, b]) -> A (V "not") [O "`same`" (go a) (go b)]; O o a b -> O (if o `elem` ["=", "=="] && not (any number [a, b]) then "`same`" else o) (go a) (go b); A f as -> A (go f) (map go as); N a -> N (go a); If a b c -> If (go a) (go b) (go c); Lam xs e -> Lam xs (go e); TupE es -> TupE (map go es); ListE es -> ListE (map go es); Mark i e -> Mark i (go e); e -> e }
  number = \case { L (c : _) -> isDigit c; A (V "exact_") _ -> True; _ -> False }

-- | The conditions of a signature or a declaration in the form in which they
-- are tested.
tested :: Bool -> Mode -> E -> E
tested own ex = (if own then structural else id) . (if ex == Plain then id else exactly (ex == Wide))

lost :: [(Int, E)] -> [Int] -> Maybe String
lost es there = listToMaybe ["a condition would be lost: " ++ haskell 0 e | (i, e) <- reverse es, i `notElem` there]

newName :: String -> M String
newName x = state (\s -> let n = fresh (used s) x in (n, s { used = n : used s }))

-- | What a signature claims of a value: that it has a value with all of its
-- parts, and its conditions. The class of `comes` has no instance for a
-- function: a function that is a part of the value is applied to arguments
-- that are added to the property. Of a theorem only its statement is claimed:
-- its program is the proof, and is not run.
claimed :: Env -> E -> T -> M S
claimed env x t0 = case t0 of
  Fun n a b -> do
    s <- get
    (y, p) <- argument env Nothing (if null n then "x" else n) a
    s' <- get
    let mine = [(z ++ "0", t) | (z, t, _) <- drop (length (made s)) (made s'), z == y]
    put s' { extra = extra s ++ [fromMaybe (y, erasedAs env s' a) (listToMaybe mine)] ++ drop (length (extra s)) (extra s') }
    q <- claimed env (applied x [V y]) (if null n then b else substE (Map.singleton n (V y)) b)
    pure (maybe q ((`If_` q) . mild) p)
  Tup ts ps | any (applies . snd) ts -> do
    (pat, xs, fits_) <- opened env x ts ps
    ss <- zipWithM (claimed env) xs [substE (Map.fromList [(n, V m) | ((n, _), V m) <- zip ts xs, not (null n)]) t | (_, t) <- ts]
    c <- fits_ (Just <$> ss)
    maybe (bad "no claim") (pure . Open x pat) c
  List t ps | applies t, null ps -> newName "y" >>= \y -> Each x y <$> claimed env (V y) t
  _ -> check env Map.empty x t0 >>= \c -> pure (case c of { Just s | unit t0 || forced s -> s; _ -> maybe (Comes x) (Both (Comes x)) c })
 where
  -- whether these conditions evaluate all of the value: a comparison of a
  -- number, or an equation
  forced = \case { Both a b -> forced a || forced b; Is e -> relation (unmarked e); _ -> False }
  relation = \case { O o a b | x `elem` map unmarked [a, b] -> o `elem` ["=", "==", "`same`"] || flat t0 && o `elem` relations || o == "<=>"; e -> e == x }
  flat = \case { TC c _ _ -> lastPart c `elem` words "Int Integer Natural Bool Char Double Float Word Word8"; Ref _ t _ -> flat t; _ -> False }
  applies = \case { Fun {} -> True; Tup ts _ -> any (applies . snd) ts; List t _ -> applies t; _ -> False }

unmarked :: E -> E
unmarked = \case { Mark _ e -> unmarked e; A (V "exact_") [e] -> unmarked e; e -> e }

-- | The parts of a tuple: a pattern, its variables, and a function that joins
-- the conditions of the parts with those between them. The n-th abstract
-- refinement of a tuple is about the first n + 1 parts. Its parameters are
-- all of these but the last, in reverse order, and then the last: `<{\x1 x2
-- -> p}, {\x2 x1 x3 -> q}>`.
opened :: Env -> E -> [(String, T)] -> [P] -> M (String, [E], [Maybe S] -> M (Maybe S))
opened env _ ts ps = do
  ns <- mapM (\(n, _) -> newName (if null n then "a" else n)) ts
  let before i = map V (reverse (take (i + 1) ns)); known = Map.fromList [(n, V n') | ((n, _), n') <- zip ts ns, not (null n)]
      between (i, p) = case p of
        _ | i + 1 >= length ns -> bad "more abstract refinements than a tuple has"
        PT ys t | length ys == i + 1 -> check env Map.empty (V (ns !! (i + 1))) (substE (Map.fromList (zip ys (before i))) t)
                | otherwise -> bad "a type inside of an abstract refinement"
        _ -> pure (says (sub known (predicate p (before i ++ [V (ns !! (i + 1))]))))
  pure ("(" ++ intercalate ", " ns ++ ")", map V ns, \ss -> (\qs -> foldl both Nothing (ss ++ qs)) <$> mapM between (zip [0 ..] ps))

-- | What has to hold for a value to fit a type, or nothing if every value of
-- the plain type fits. The map has the checks for the type variables of a
-- declaration.
check :: Env -> Map String String -> E -> T -> M (Maybe S)
check env vars x t0 = case t0 of
  _ | any typed (outer t0) -> bad "a type inside of an abstract refinement"
  TV a ps -> pure (foldl both ((\f -> Fits f [] x) <$> Map.lookup a vars) [says (predicate p [x]) | p <- ps])
  Ref v t e -> do { a <- check env vars x (substE (Map.singleton v x) t); pure (both a (says (sub (Map.singleton v x) e))) }
  List t ps -> do
    y <- newName "y"; z <- newName "z"; a <- check env vars (V y) t
    pure (both (Each x y <$> a) (foldl both Nothing [Pairs x y z <$> says (predicate p [V y, V z]) | p <- ps]))
  Tup ts ps -> do
    (pat, xs, fits_) <- opened env x ts ps
    ss <- zipWithM (check env vars) xs [substE (Map.fromList [(n, y) | ((n, _), y) <- zip ts xs, not (null n)]) t | (_, t) <- ts]
    fmap (Open x pat) <$> fits_ ss
  TC c as ps
    | unit t0 -> if null ps then pure Nothing else bad "a condition on the unit type"
    | Just (Left m) <- declared -> bad m
    | Nothing <- declared, not (null as), any (asks env) as || not (null ps) -> bad ("no declaration of the type " ++ c)
    -- a type such as `Int`
    | Nothing <- declared -> pure (foldl both Nothing [says (predicate p [x]) | p <- ps])
    | Just (Right d@(Decl _ qs _)) <- declared -> do
        args <- forM as (\a -> do { y <- newName "y"; maybe Anything (Check y) <$> check env vars (V y) a })
        when (or [True | (i, Check _ _) <- zip [0 ..] args, i `elem` hidden env [] c]) (bad "a condition on something inside a value of a function type or of a type of a library")
        if all (\case { Anything -> True; _ -> False }) args && null ps && not (refined env [] c) then pure Nothing else if length ps > length qs then bad "more abstract refinements than the type has" else do
          helper env c d
          pure (Just (Fits (helperName env c) (zipWith (\i (_, q) -> Pred_ (maybe (PL ["_" | _ <- [1 .. arity q]] (V "true")) id (listToMaybe (drop i ps))) (arity q)) [0 ..] qs ++ args) x))
   where declared = Map.lookup c (decls env)
  Fun {}
    | asks env t0 -> bad "a function with a condition inside of a value"
    | otherwise -> pure Nothing
  Exists _ _ -> bad "a condition of a form without a rule"
  TA _ _ -> if asks env t0 then bad "a condition inside of a type variable that is applied" else pure Nothing
 where { typed = \case { PT {} -> True; _ -> False }; outer = \case { TV _ ps -> ps; TC _ _ ps -> ps; List _ ps -> ps; _ -> [] } }

-- | The positions of those variables of a declared type that occur in a
-- function or in a type without a declaration, which `check` cannot inspect.
hidden :: Env -> [String] -> String -> [Int]
hidden env seen c = if c `elem` seen then [] else case Map.lookup c (decls env) of { Just (Right (Decl vs _ cs)) -> [i | (i, v) <- zip [0 ..] vs, any (any (under_ v . snd) . snd) cs]; _ -> [] } where
  under_ v = \case { List a _ -> under_ v a; Tup xs _ -> any (under_ v . snd) xs; Ref _ a _ -> under_ v a; TV _ _ -> False
                   ; TC d as _ | Map.member d (decls env) -> let hs = hidden env (c : seen) d in or [i `elem` hs && v `elem` variables a || under_ v a | (i, a) <- zip [0 ..] as]; t -> v `elem` variables t }

-- | An argument of a signature: its name, and what has to hold for it. If the
-- argument is a function with a condition on its results, it is made from one
-- that gives values to choose from. If it has a condition on its arguments,
-- it stops the test when it is called where the condition does not hold. If
-- it returns a proof, it is a condition for all small arguments.
argument :: Env -> Maybe T -> String -> T -> M (String, Maybe S)
argument env hs n a = newName n >>= \x -> case arguments a of
  (doms@(_ : _), cod) -> do
    ys <- forM doms (\(m, d) -> do { y <- newName (if null m then "x" else m); pure (m, y, d) })
    let ren = Map.fromList [(m, V y) | (m, y, _) <- ys, not (null m)]
        when_ qs c = foldr (\q r -> maybe r (`If_` r) q) c qs
    ds <- forM ys (\(_, y, d) -> check env Map.empty (V y) (substE ren d))
    let proof c = do
         rs <- if isNothing c then pure [] else forM [(y, substE ren d, q) | ((_, y, d), q) <- zip ys ds, not (unit d)] (\(y, d, q) -> (,,) y q <$> domain d)
         let us = [q | ((_, _, d), q) <- zip ys ds, unit d]
         pure (x, fmap (\c' -> foldr (\(y, q, d) r -> Each d y (when_ [q] r)) (when_ us c') rs) c)
    v <- newName "v"
    c <- check env Map.empty (V v) (substE ren cod)
    -- a condition that is not about the result is a premise, whatever type the
    -- program gives to the result
    if unit cod || maybe False ((v `notElem`) . freeS) c then proof c else do
      let outside = foldl both Nothing ds; call = unwords ((x ++ "0") : [y | (_, y, _) <- ys])
      if isNothing c && isNothing outside then pure (x, Nothing) else do
        st <- get
        let (h, e) = case hs of { Just q@Fun {} -> (q, erased (atThree env st) 1); _ -> (a, erasedAs env st) }; (hd, hc) = arguments h; (more, rest) = splitAt (length ys) hd
            typ = "(" ++ intercalate " -> " (map (e . snd) more ++ ["Natural" | isJust c] ++ [e (foldr (\(m, t) r -> Fun m t r) hc rest)]) ++ ")"
            inner = maybe call (\c' -> "fitting (\\" ++ v ++ " -> " ++ say 0 (mild c') ++ ") (" ++ call ++ ")") c
            text = "\\" ++ unwords [y | (_, y, _) <- ys] ++ " -> " ++ maybe inner (\o -> "called " ++ say 10 (mild o) ++ " (" ++ inner ++ ")") outside
        put st { made = made st ++ [(x, typ, text)], kept = kept st ++ concatMap marksS (catMaybes [c, outside]) }
        pure (x, Nothing)
  _ -> (,) x <$> check env Map.empty (V x) a
 where
  -- a type variable is instantiated at a type with three values: at one with
  -- two, some wrong functions satisfy every law
  domain = \case { TV "_" _ -> bad "a hole in the type of a function argument"; TV b _ -> do { modify (\s -> s { threes = nub (b : threes s) }); pure (ListE [V "LT", V "EQ", V "GT"]) }; TC "Ordering" _ _ -> pure (ListE [V "LT", V "EQ", V "GT"]); TC "Bool" _ _ -> pure (ListE [V "False", V "True"])
                  ; TC "()" _ _ -> pure (ListE [TupE []]); Ref _ d _ -> domain d; d -> bad ("a premise for all values of " ++ erased Map.empty 0 d) }

erasedAs :: Env -> St -> T -> String
erasedAs env s = erased (Map.unions [Map.fromList [(b, "Ordering") | b <- threes s], same s, spelled env]) 10

-- | The same for a type as GHC writes it, whose variables have other names.
atThree :: Env -> St -> Map String String
atThree env s = Map.union (Map.fromList [(Map.findWithDefault b b (same s), "Ordering") | b <- threes s]) (spelled env)

arity :: T -> Int
arity = \case { Fun _ _ b -> 1 + arity b; _ -> 0 }

predicate :: P -> [E] -> E
predicate p xs = case p of { PT {} -> V "a type as an abstract refinement"; PE e -> applied e xs; PL ys e | length ys <= length xs -> applied (sub (Map.fromList (zip ys xs)) e) (drop (length ys) xs) | otherwise -> applied (Lam ys e) xs }

-- | Whether a type contains any condition.
asks :: Env -> T -> Bool
asks env = asksIn (\c ps -> any speaks ps || refined env [] c)

speaks :: P -> Bool
speaks = \case { PE e -> isJust (says e); PL _ e -> isJust (says e); PT {} -> True }

asksIn :: (String -> [P] -> Bool) -> T -> Bool
asksIn con = go where
  go = \case
    TV _ ps -> any speaks ps; Ref _ t e -> isJust (says e) || go t; List a ps -> any speaks ps || go a; Tup xs ps -> any speaks ps || any (go . snd) xs
    Fun _ a b -> go a || go b; Exists {} -> True; TA a as -> any go (a : as); TC d as ps -> con d ps || any go as

-- | Whether the declaration of a type has a condition on its values. A
-- refinement that is only passed on, as in `List <p> a`, does not count.
refined :: Env -> [String] -> String -> Bool
refined env seen c = c `notElem` seen && case Map.lookup c (decls env) of { Just (Right (Decl _ _ cs)) -> any (any (asksIn con . snd) . snd) cs; _ -> False } where
  con d ps = any (\case { PE (V _) -> False; p -> speaks p }) ps || refined env (c : seen) d

-- | The name of the test for a type; two types with the same name have two
-- different tests.
helperName :: Env -> String -> String
helperName env c = if name `elem` have env then name ++ "_" else name where
  name = "ok" ++ lastPart c ++ (if length [() | d <- Map.keys (decls env), lastPart d == lastPart c] > 1 then "_" ++ map (\x -> if isAlphaNum x then x else '_') (takeWhile (/= '\5') (drop 1 c)) else "")

helper :: Env -> String -> Decl -> M ()
helper env c (Decl vs qs cs) = do
  let name = helperName env c
  there <- gets (Map.member name . helpers)
  unless there $ do
    modify (\s -> s { helpers = Map.insert name "" (helpers s) })
    alts <- forM cs $ \(k, fs0) -> do
      before <- gets used
      let (fs1, (_, es)) = runState (mapM (\(f, t) -> (,) f <$> marks t) fs0) (0, [])
      fs <- lift (mapM (\(f, t) -> (,) f <$> settled env (map fst fs0 ++ map fst qs) (substE (Map.withoutKeys (renamed env) (Set.fromList (map fst fs0))) t)) fs1)
      ns <- forM (zip [1 :: Int ..] fs) (\(i, (f, _)) -> newName (if null f then "x" ++ show i else f))
      let known = Map.fromList [(f, V n) | ((f, _), n) <- zip fs ns, not (null f)]
      ss <- zipWithM (\n (_, t) -> check env (Map.fromList [(v, "ok_" ++ v) | v <- vs]) (V n) (substE known t)) ns fs
      modify (\s -> s { used = before })
      let body = foldl both Nothing ss; pat = unwords (conAt env c k : ns)
      mapM_ bad (lost es (maybe [] marksS body))
      pure ("  " ++ pat ++ " -> " ++ maybe "is True" (say 0 . mild) body)
    modify (\s -> s { helpers = Map.insert name (intercalate "\1" ((unwords ((name : map fst qs) ++ ["ok_" ++ v | v <- vs] ++ ["t"]) ++ " = case t of") : alts)) (helpers s) })

-- | A name that comes from an alias loses its prefix, unless a variable of the
-- signature has the same name.
settled :: Env -> [String] -> T -> Either String T
settled env vars t = case [n | '\6' : n <- names t, n `elem` vars ++ binders t] of
  n : _ -> Left ("`" ++ n ++ "` is a variable here and something else in an alias")
  [] -> Right (substE (Map.fromList [('\6' : n, Map.findWithDefault (V n) n (renamed env)) | '\6' : n <- names t]) t)

-- ---- printing a claim

say :: Int -> S -> String
say p = \case
  Is (A (V "\8") [e]) -> paren (p > 9) ("met_ " ++ haskell 10 e)
  Is e -> paren (p > 9) ("is " ++ haskell 10 e)
  Both a b -> paren (p > 3) (say 4 a ++ " /\\ " ++ say 3 b)
  If_ a b -> paren (p > 1) (say 2 a ++ " ==> " ++ say 1 b)
  Each e x s -> paren (p > 9) ("each " ++ haskell 10 e ++ " (\\" ++ x ++ " -> " ++ say 0 s ++ ")")
  Pairs e x y s -> paren (p > 9) ("pairwise " ++ haskell 10 e ++ " (\\" ++ x ++ " " ++ y ++ " -> " ++ say 0 s ++ ")")
  Fits f as e -> paren (p > 9) (unwords (f : map arg as ++ [haskell 10 e]))
  Comes e -> paren (p > 9) ("comes " ++ haskell 10 e)
  Open e pat s -> paren (p > 0) ("case " ++ haskell 0 e ++ " of { " ++ pat ++ " -> " ++ say 0 s ++ " }")
 where arg = \case { Anything -> "anything"; Check y (Fits f [] (V y')) | y == y' -> f; Check y s -> "(\\" ++ y ++ " -> " ++ say 0 s ++ ")"; Pred_ (PE e) _ -> haskell 10 e; Pred_ (PL xs e) _ -> haskell 10 (Lam xs e); Pred_ (PT {}) _ -> "a type inside of an abstract refinement" }

freeS :: S -> [String]
freeS = \case
  Is e -> freeE e; Comes e -> freeE e; Both a b -> freeS a ++ freeS b; If_ a b -> freeS a ++ freeS b; Each e x s -> freeE e ++ filter (/= x) (freeS s); Pairs e x y s -> freeE e ++ filter (`notElem` [x, y]) (freeS s)
  Fits _ as e -> freeE e ++ concatMap (\case { Check y s -> filter (/= y) (freeS s); Pred_ (PE q) _ -> freeE q; Pred_ (PL xs q) _ -> freeE (Lam xs q); _ -> [] }) as; Open e _ s -> freeE e ++ freeS s

-- | Substitutes the value of the program for its name in a claim.
place :: Sub -> S -> S
place m = go where
  go = \case { Is e -> Is (sub m e); Comes e -> Comes (sub m e); Both a b -> Both (go a) (go b); If_ a b -> If_ (go a) (go b); Each e x s -> Each (sub m e) x (go s); Pairs e x y s -> Pairs (sub m e) x y (go s)
             ; Fits f as e -> Fits f (map (\case { Check y s -> Check y (go s); a -> a }) as) (sub m e); Open e q s -> Open (sub m e) q (go s) }

-- ---- a property

arguments :: T -> ([(String, T)], T)
arguments = \case { Fun n a b -> let (xs, r) = arguments b in ((n, a) : xs, r); t -> ([], t) }

-- | The text of a property, the helpers that it needs, the names of types that
-- come from elsewhere, notes on where it differs from the signature, and how
-- the arguments are drawn if a premise determines one.
property :: Env -> Int -> String -> String -> [Tok] -> Either String (String, Map String String, [String], [String], Maybe String)
property env eta f p ts = do
  (abstract, classes, read0) <- run signature (within (scope env)) ts >>= \(x, r) -> if null r || take 2 r == [Op "/", Sym '['] then Right x else Left ("no end" ++ at r)
  let hs0 = Map.lookup f (types env); hs = fmap (substT higher) hs0; read_ = substT higher read0; (hsArgs, _) = maybe ([], TV "_" []) arguments hs
      -- a type constructor variable with a class constraint is instantiated at
      -- an instance of the program, or at `Maybe` or lists
      higher = Map.fromList [ (v, at_) | v <- nub (concatMap headed (read0 : maybeToList hs0)), let cs = [lastPart c | TC c [TV w _] _ <- maybe classes hsClasses (Map.lookup (f ++ "\3") (types env)), v == w], not (null cs)
                                       , at_ : _ <- [concat [is | c <- cs, Just is <- [Map.lookup c (insts env)]] ++ [if "Foldable" `elem` cs then TC "[]" [] [] else TC "Maybe" [] []]] ]
      headed = \case { TA (TV v _) as -> v : concatMap headed as; TA a as -> concatMap headed (a : as); TC _ as _ -> concatMap headed as; List a _ -> headed a; Tup xs _ -> concatMap (headed . snd) xs; Fun _ a b -> headed a ++ headed b; Ref _ a _ -> headed a; _ -> [] }
      function = \case { Fun {} -> True; Ref _ t _ -> function t; _ -> False }
      holes = any (elem "_" . variables)
  when (or [holes [a] && (function a || maybe False (function . snd) h) | ((_, a), h) <- zip (fst (arguments read_)) (map Just hsArgs ++ repeat Nothing)]) (Left "a hole in the type of a function argument")
  -- a hole says nothing: it stands for the type that the program gives
  let t0 = runIdentity . conditions (Identity . tested (ownEq env) (sums env)) $ (case hs of { Just h | any (any (`elem` ["_", "\7"]) . variables) [read_] -> filled (substT (Map.fromList [(x, TV y []) | (x, y) <- align read_ h]) read_) h; _ -> read_ })
      (t1, (_, es)) = runState (marks t0) (0, [])
  -- a variable gets a new name if its name is one that properties are written
  -- with, or that of an earlier variable
  t <- apart [f] . substE (Map.insert "\4" (TupE (map V vocabulary)) (renamed env)) <$> settled env (map fst abstract) t1
  let (as, result0) = arguments t; k = length as; (io, result) = case result0 of { TC c [r] [] | lastPart c == "IO" -> (True, r); r -> (False, r) }
      blanks = any (\e -> not (null (blank e))) . (`execState` []) . conditions (\e -> e <$ modify (e :)); blank = \case { V "_" -> [()]; O "&&" a b -> blank a ++ blank b; Mark _ e -> blank e; _ -> [] }
      -- what the module assumes of each value of a type
      granted a = [(e, v, text) | (Ref v t' e, text) <- invariants env, isJust (says e), of_ t' a]
      -- whether a type is one of those that an invariant is about, where a
      -- variable stands for any type
      of_ i a = case (i, a) of { (Ref _ x _, _) -> of_ x a; (_, Ref _ y _) -> of_ i y; (TC c xs _, TC d ys _) -> c == d && and (zipWith within_ xs ys); (List x _, List y _) -> within_ x y; _ -> False }
      within_ i a = case i of { TV _ _ -> True; Ref _ x _ -> within_ x a; _ -> of_ i a }
      pairs = Map.fromList (concat (zipWith (\(_, a) (_, h) -> align a h) as hsArgs))
      start = St [] Map.empty [] [] (map fst abstract ++ map fst as ++ concatMap (names . snd) as ++ names result ++ [f]) pairs [] []
      program = V (if f `elem` ["is", "each", "==>", "/\\"] then topName env ++ "." ++ f else f); val = "\2"
      act = do
        xs <- forM (zip [0 ..] as) (\(i, (n, a)) -> do { modify (\s -> s { used = filter (/= n) (used s) }); (x, q) <- argument env (hsAt i a) (if null n then "x" else n) a
                                                  ; let { ok = [g | g@(e, _, _) <- granted a, all (`notElem` unwritten env) (freeE e)] }; modify (\s -> s { loose_ = loose_ s ++ ["a premise, since the module takes it for granted: " ++ text | (_, _, text) <- ok] })
                                                  ; pure (x, foldl both q [says (sub (Map.singleton v (V x)) e) | (e, v, _) <- ok], i, a) })
        s <- claimed env (V val) result
        -- uses the type in the program and not the one in the signature: if no
        -- part of the claim said that the result has a value, no test would
        -- show this fault
        let cod = maybe (TV "\7" []) (foldr (.) id (replicate k (\case { Fun _ _ b -> b; b -> b })) >>> \case { TC c [r] _ | io, lastPart c == "IO" -> r; r -> r }) hs
            evaluated = \case { Comes e -> val `elem` freeE e; Is e -> val `elem` freeE e; Both a b -> evaluated a || evaluated b; If_ _ b -> evaluated b; Open _ _ q -> evaluated q; Each _ _ q -> evaluated q; _ -> False }
            comes_ = \case { Comes e -> val `elem` freeE e; Both a b -> comes_ a || comes_ b; If_ _ b -> comes_ b; Open e _ q -> val `elem` freeE e && comes_ q || comes_ q; Each _ _ q -> comes_ q; Is e | O o a b <- unmarked e -> (V val `elem` map (root . unmarked) [a, b]) && o `elem` relations ++ ["<=>", "`same`"]; Is e -> root (unmarked e) == V val; _ -> False }
            root = \case { A f' _ -> root (unmarked f'); e -> e }
        when (isNothing hs && (case result of { Ref _ (TV "\7" _) _ -> True; _ -> False })) (bad "the program gives no type for a result that is only a condition")
        unless (final_ cod || comes_ s) (bad ("the claim that there is a value would be lost" ++ (if evaluated s then "" else ", and all of the result")))
        eqs <- replicateM eta (newName "z")
        let s' = if eta > 0 then along eqs s else s; call0 = (if io then A (V "ran_") . pure else id) (applied program [V x | (x, _, _, _) <- xs])
            -- a result whose type is not determined by an argument is taken at
            -- `Int`
            free_ = [a | a <- nub (variables result), a `notElem` ["_", "\7"]]; loose = eta == 0 && not (null free_) && all (`notElem` concatMap (variables . snd) as) free_ && null abstract
            call = if loose then V ("(" ++ haskell 0 call0 ++ " :: " ++ erased (Map.union (Map.fromList [(a, if a `elem` headed result then "Maybe" else "Int") | a <- free_]) (spelled env)) 0 result ++ ")") else call0
        v <- newName "r"
        when loose (modify (\s_ -> s_ { loose_ = loose_ s_ ++ ["the type " ++ unwords free_ ++ " of the result, which no argument fixes, is taken at one type"] }))
        modify (\s -> if null (threes s) then s else s { threes = nub (threes s ++ filter (`notElem` ["_", "\7"]) (variables t)) })
        st <- get
        let times = length (filter (== val) (freeS s')); final = place (Map.singleton val (if times > 1 then V v else call)) (if times == 0 then mild s' else s')
            claims = foldr (\(_, q, _, _) r -> maybe r ((`If_` r) . mild) q) final xs
            own = Map.fromList [(x, t') | (x, t', _) <- made st]
            argTypes = [erasedAs env st { same = Map.empty } q | (_, q) <- abstract]
              ++ [fromMaybe (maybe (erasedAs env st a) (erased (atThree env st) 1) (hsAt i a)) (Map.lookup x own) | (x, _, i, a) <- xs]
              ++ map snd (extra st) ++ ["_" | _ <- eqs]
            ctx = [erased (atThree env st) 0 c | not loose, c <- filter (\case { TC _ [TV w _] _ -> Map.notMember w higher; _ -> True }) $ maybe classes hsClasses (Map.lookup (f ++ "\3") (types env))]
            wheres = [x ++ " = " ++ y | (x, _, y) <- made st] ++ [v ++ " = " ++ haskell 0 call | times > 1]
            missing = nub [m | m <- freeS claims ++ concatMap textWords (Map.elems (helpers st) ++ [y | (_, _, y) <- made st]), m `elem` unwritten env]
            ps = map fst abstract ++ [if Map.member x own then x ++ "0" else x | (x, _, _, _) <- xs] ++ map fst (extra st) ++ eqs
            -- an argument that a premise determines, by an equation with what
            -- comes before it: random values seldom satisfy the equation, so
            -- the tests give the argument this value. The premise is still
            -- tested
            fixed = Map.fromList [ (x, e) | (j, (x, Just q, _, _)) <- zip [0 :: Int ..] xs, Map.notMember x own, e : _ <- [concatMap (equation x) (conjuncts q)]
                                          , all (`notElem` drop j [y | (y, _, _, _) <- xs] ++ Map.keys own ++ map fst (extra st) ++ eqs) (freeE e)]
            leaves = \case { Both a b -> leaves a ++ leaves b; If_ _ b -> leaves b; s_ -> [s_] }
            ands = \case { O "&&" a b -> ands a ++ ands b; e -> [e] }
            bare_ = \case { Mark _ e -> bare_ e; A (V "\8") [e] -> bare_ e; A (V "exact_") [e] -> bare_ e; O o a b -> O o (bare_ a) (bare_ b); A g es -> A (bare_ g) (map bare_ es); N e -> N (bare_ e); e -> e }
            conjuncts = \case { Both a b -> conjuncts a ++ conjuncts b; Is e -> [e]; _ -> [] }
            equation x e = case bare e of { O o a b | o `elem` ["=", "==", "`same`"] -> concat [side x (bare a) (bare b), side x (bare b) (bare a)]; _ -> [] }
            side x a b = case (a, b) of { (V y, _) | y == x -> [b]; (A (V "exact_") [c], A (V "exact_") [d]) | bare c == V x -> [d]; _ -> [] }
            bare = \case { Mark _ e -> bare e; e -> e }
            context_ = " :: (" ++ intercalate ", " (ctx ++ ["_"]) ++ ") => "
            givenType = foldr (\(a, q) r -> if Map.member a fixed then "Given_ (" ++ q ++ ") (" ++ r ++ ")" else "(" ++ q ++ ") -> " ++ r) "Say" (zip ps argTypes)
            givenBody = foldr (\a r -> maybe ("\\" ++ a ++ " -> " ++ r) (\e -> "Given_ " ++ haskell 10 e ++ " (\\" ++ a ++ " -> " ++ r ++ ")") (Map.lookup a fixed)) (unwords (p : ps)) ps
        unless (null missing) (bad ("a measure without a program: " ++ unwords missing))
        mapM_ bad (lost es (marksS claims ++ kept st))
        -- a function made to meet its condition, but never called: the
        -- condition is lost
        sequence_ [bad ("a condition on what the function " ++ x ++ " gives would be lost") | (x, _, _) <- made st, x `notElem` concatMap textWords ([say 0 claims] ++ [haskell 0 call | times > 0] ++ [y | (z, _, y) <- made st, z /= x])]
        -- the parts of the claim that the module already assumes
        let taken = [bare_ (sub (Map.singleton v (V x)) e) | ((x, _, _, _), (_, a)) <- zip xs as, (e, v, _) <- granted a]; parts = [bare_ (sub (Map.singleton v (unmarked call0)) e) | Is e <- leaves final]; same_ = any (`elem` concatMap ands taken) (concatMap ands parts)
        when (not (null parts) && all (\case { Is _ -> True; Comes _ -> True; _ -> False }) (leaves final) && all (`elem` concatMap ands taken) (concatMap ands parts)) (bad "the claim is what the module takes for granted, an `invariant`: nothing is left to test")
        when (same_ || any ((f `elem`) . freeE) taken) (modify (\s_ -> s_ { loose_ = loose_ s_ ++ ["a part of the claim is what the module takes for granted, an `invariant`, and is not tested"] }))
        pure (intercalate "\1" ((p ++ context_ ++ intercalate " -> " (argTypes ++ ["Say"])) : (unwords (p : ps) ++ " = " ++ say 0 claims) : [(if i == (0 :: Int) then "  where " else "        ") ++ w | (i, w) <- zip [0 ..] wheres])
             , if Map.null fixed then Nothing else Just ("given_" ++ p ++ context_ ++ givenType ++ "\1given_" ++ p ++ " = " ++ givenBody))
      hsAt i a = if k <= length hsArgs || i < length hsArgs then case (a, snd (hsArgs !! i)) of { (Fun {}, h@Fun {}) -> Just h; (Fun {}, _) -> Nothing; (_, h) -> Just h } else Nothing
  when (io && unit result) (Left "an action whose value says nothing")
  when (io && any (`elem` ["FilePath", "String", "Handle"]) (concatMap (map lastPart . typesOf . snd) (as ++ hsArgs))) (Left "an action on files")
  when (any (`elem` ["Ptr", "Addr#", "CString", "CStringLen"]) (map lastPart (concatMap (typesOf . snd) (as ++ hsArgs) >>= \c -> reached env [c]))) (Left "a raw pointer as an argument: no test generates one")
  when (any (blanks . snd) as && not (open_ env f)) (Left "a hole as a premise")
  ((s, given), st) <- runStateT act start
  let there = reached env (typesOf t ++ maybe [] typesOf hs)
      classes_ = [lastPart c | TC c _ _ <- maybe classes hsClasses (Map.lookup (f ++ "\3") (types env))]
      -- a sum that is passed to a function or a constructor has a type of the
      -- program, and wraps around if that type does
      sums_ = or [inner False e | e <- conditionsOf t ++ concat [conditionsOf q | c <- there, Just (Right (Decl _ _ cs)) <- [Map.lookup c (decls env)], (_, fs) <- cs, (_, q) <- fs]]
      conditionsOf q = (`execState` []) (conditions (\e -> e <$ modify (e :)) q)
      inner ok = \case { Mark _ e -> inner ok e; A (V "exact_") [e] -> inner True e; A g es -> any (inner False) (g : es); N e -> inner ok e; If a b c -> inner False a || inner ok b || inner ok c; TupE xs -> any (inner False) xs; ListE xs -> any (inner False) xs; Lam _ e -> inner False e
                       ; O o a b | o `elem` ["+", "-", "*"] -> not ok && not (literal a && literal b) || inner ok a || inner ok b | otherwise -> inner (ok && o `elem` words_) a || inner (ok && o `elem` words_) b; _ -> False }
      literal = \case { L _ -> True; N e -> literal e; Mark _ e -> literal e; _ -> False }
      openType = \case { TV "_" _ -> True; TC _ as' _ -> any openType as'; List a _ -> openType a; Tup xs' _ -> any (openType . snd) xs'; Ref _ a _ -> openType a; _ -> False }
      notes = ["the numbers of the logic are real, and those of GHC are not" | any (`elem` there) ["Double", "Float"] || any (`elem` ["Fractional", "Floating", "RealFrac", "RealFloat"]) classes_]
        ++ ["sums, differences and products are computed with the numbers of GHC" | sums_, any ((`elem` words "Int Int8 Int16 Int32 Int64 Word Word8 Word16 Word32 Word64") . lastPart) there]
        ++ ["the condition of an argument that is left open, `_`, is inferred by Liquid Haskell, and here the claim is for any value" | not (open_ env f), any (openType . snd) (fst (arguments read_))] ++ ["a value of " ++ lastPart c ++ " is infinite: " ++ steps ++ " steps of it are checked" | c <- endless (declared_ env), c `elem` there]
        ++ ["the type constructor " ++ v ++ " is taken at " ++ erased (spelled env) 0 at_ | (v, at_) <- Map.toList higher, v `elem` headed read0 || v `elem` concatMap headed hs0] ++ nub (loose_ st)
        ++ ["a condition that is left open, `_`, says nothing" | any blanks (result0 : map snd as)] ++ ["the claim is about the value that the action returns when it is run" | io]
  pure (s, helpers st, nub [c | c <- typesOf t, take 1 c /= "\5", isUpper (firstOf (lastPart c))], notes, given)
 where
  final_ = \case { Fun _ _ b -> final_ b; Tup ts _ -> any (final_ . snd) ts; c -> unit c }
  along zs = \case { Comes e -> Comes (applied e (map V zs)); Is (Mark i e) -> marked i (along zs (Is e)); Is (O o a b) | o `elem` ["=", "==", "`same`"] -> Is (O o (applied a (map V zs)) (applied b (map V zs))); If_ a b -> If_ a (along zs b); Both a b -> Both (along zs a) (along zs b); s -> s }
  hsClasses = \case { Tup cs _ -> map snd cs; c -> [c] }

-- | The type variables of a type.
variables :: T -> [String]
variables = \case { TV a _ -> [a]; TC _ as _ -> concatMap variables as; List a _ -> variables a; Tup xs _ -> concatMap (variables . snd) xs; Fun _ a b -> variables a ++ variables b; Ref _ a _ -> variables a; Exists bs a -> concatMap (variables . snd) bs ++ variables a; TA a as -> concatMap variables (a : as) }

-- | A type of a signature, with each hole replaced by the type that the program
-- gives there.
filled :: T -> T -> T
filled t h = case (t, h) of
  (TV x [], _) | x `elem` ["_", "\7"] -> h
  (Ref v a e, _) -> Ref v (filled a h) e
  (Fun n a b, Fun _ a' b') -> Fun n (filled a a') (filled b b')
  (List a ps, List a' _) -> List (filled a a') ps
  (Tup as ps, Tup bs _) | length as == length bs -> Tup (zipWith (\(n, a) (_, b) -> (n, filled a b)) as bs) ps
  (TC c as ps, TC c' bs _) | lastPart c == lastPart c', length as == length bs -> TC c (zipWith filled as bs) ps
  _ -> t

-- | A wrapper for a program, NEW, that stops where a call does not meet the
-- conditions of the signature; nothing if the signature has none. An argument
-- that is a function stops when it is called with an argument that does not
-- meet its condition, and when it returns a result that does not.
guard_ :: Env -> String -> String -> [Tok] -> Either String (Maybe (String, Map String String))
guard_ env f new ts = do
  (abstract, _, read_) <- run signature (within (scope env)) ts >>= \(x, r) -> if null r || take 2 r == [Op "/", Sym '['] then Right x else Left ("no end" ++ at r)
  unless (null abstract) (Left "abstract refinements")
  let (t1, _) = runState (marks (runIdentity (conditions (Identity . tested (ownEq env) (sums env)) read_))) (0, [])
  t <- apart [f] . substE (Map.insert "\4" (TupE (map V vocabulary)) (renamed env)) <$> settled env [] t1
  let (as, _) = arguments t; stop c = "needed " ++ show (if all isAscii f then f else "a function") ++ " " ++ say 10 (mild c)
      one (n, a) = do
        modify (\s -> s { used = filter (/= n) (used s) }); x <- newName (if null n then "x" else n)
        case arguments a of
          (doms@(_ : _), cod) -> do
            ys <- forM doms (\(m, d) -> do { y <- newName (if null m then "x" else m); pure (m, y, d) }); v <- newName "v"
            let ren = Map.fromList [(m, V y) | (m, y, _) <- ys, not (null m)]
            ds <- forM ys (\(_, y, d) -> if function d then pure Nothing else check env Map.empty (V y) (substE ren d))
            c <- if unit cod then pure Nothing else check env Map.empty (V v) (substE ren cod)
            let call = unwords (x : [y | (_, y, _) <- ys]); out = maybe call (\q -> "(\\" ++ v ++ " -> " ++ stop q ++ " " ++ v ++ ") (" ++ call ++ ")") c; whole_ = maybe out (\q -> stop q ++ " (" ++ out ++ ")") (foldl both Nothing ds)
            pure (x, Nothing, if isNothing c && all isNothing ds then x else "(\\" ++ unwords [y | (_, y, _) <- ys] ++ " -> " ++ whole_ ++ ")")
          _ -> check env Map.empty (V x) a >>= \q -> pure (x, q, x)
  (xs, st) <- runStateT (mapM one as) (St [] Map.empty [] [] (map fst as ++ concatMap (names . snd) as ++ [f, new]) Map.empty [] [])
  let conds = foldl both Nothing [q | (_, q, _) <- xs]; call = unwords (new : [w | (_, _, w) <- xs]); missing = [m | m <- concatMap textWords (maybe "" (say 0) conds : call : Map.elems (helpers st)), m `elem` unwritten env]
  unless (null missing) (Left ("a measure without a program: " ++ unwords (nub missing)))
  pure (if isNothing conds && and [x == w | (x, _, w) <- xs] then Nothing else Just (unwords ((if isAlpha (firstOf f) || firstOf f == '_' then f else "(" ++ f ++ ")") : [x | (x, _, _) <- xs]) ++ " = " ++ maybe call (\c -> stop c ++ " (" ++ call ++ ")") conds, helpers st))
 where function = \case { Fun {} -> True; Ref _ a _ -> function a; _ -> False }

-- | Gives a new name to each variable whose name is one that properties are
-- written with, or that of an earlier variable.
apart :: [String] -> T -> T
apart before = \case
  Fun n a b | null n || n `elem` ["v", "VV", "_"] && n `notElem` names b -> Fun "" a (apart before b)
            | n `elem` before -> let n' = fresh (before ++ names b) n in Fun n' a (apart (n' : before) (substE (Map.singleton n (V n')) b))
            | otherwise -> Fun n a (apart (n : before) b)
  t -> t

-- | The names that a property is written with: a variable of the signature with
-- such a name gets another one.
vocabulary :: [String]
vocabulary = words "met_ ran_ is each comes same exact_ len pairwise implies_ over anything fitting called needed not"

textWords :: String -> [String]
textWords = words . map (\c -> if isAlphaNum c || c `elem` "_'$" then c else ' ')

-- | Which type variables of the signature correspond to which in GHC's type.
align :: T -> T -> [(String, String)]
align a b = case (a, b) of
  (TV x _, TV y _) | x `notElem` ["_", "\7"] -> [(x, y)]
  (Ref _ x _, _) -> align x b
  (List x _, List y _) -> align x y
  (TC _ xs _, TC _ ys _) -> concat (zipWith align xs ys)
  (Tup xs _, Tup ys _) -> concat (zipWith (\(_, x) (_, y) -> align x y) xs ys)
  (Fun _ x y, Fun _ x' y') -> align x x' ++ align y y'
  (TA x xs, TA y ys) -> align x y ++ concat (zipWith align xs ys)
  _ -> []

-- | The fields that only a refined declaration names, and the tests for a
-- constructor that the logic has built in, if the text mentions them.
selectors :: Env -> [String] -> Map String String
selectors env ws = Map.fromList (concat [ [(f, intercalate "\1" [f ++ " (" ++ conAt env c k ++ concat [if g == f then " x" else " _" | (g, _) <- fs] ++ ") = x" | (k, fs) <- cs, f `elem` map fst fs]) | (_, fs0) <- cs, (f, _) <- fs0, not (null f), wanted f]
                                     ++ [(t, t ++ " t = case t of { " ++ conAt env c k ++ " {} -> True; _ -> False }") | (k, _) <- cs, let t = "is" ++ k, wanted t, t `notElem` words "isJust isNothing isLeft isRight"] | (c, Right (Decl _ _ cs)) <- Map.toList (decls env)])
 where wanted f = f `elem` ws && f `notElem` have env

-- | The data types of the program, and those that these types contain.
declared_ :: Env -> [(String, Decl)]
declared_ env = [(c, d) | (c, Right d) <- Map.toList (decls env), take 1 c == "\5"]

reached :: Env -> [String] -> [String]
reached env = go [] where go done = \case { [] -> done; c : cs | c `elem` done -> go done cs | otherwise -> go (c : done) ([x | Just (Right (Decl _ _ ks)) <- [Map.lookup c (decls env)], (_, fs) <- ks, (_, t) <- fs, x <- typesOf t] ++ cs) }

-- | The data types without a finite value, such as streams: each of their
-- constructors has a field of such a type again, so `==` of two values never
-- evaluates to `True`.
endless :: [(String, Decl)] -> [String]
endless known = go (map fst known) where
  go es = let es' = [c | (c, Decl _ _ cs) <- known, c `elem` es, not (null cs), all (any (direct es . snd) . snd) cs] in if length es' == length es then es else go es'
  direct es = \case { TC c _ _ -> c `elem` es; Tup xs _ -> any (direct es . snd) xs; Ref _ a _ -> direct es a; _ -> False }

-- | How many steps into such a value are inspected.
steps :: String
steps = "20"

-- | The instances of `Comes`, and of `Same` where they are needed, for the data
-- types of the program: something has a value if each of its parts has one. A
-- type that contains a function has no instance.
instances :: Env -> [(String, String, String)]
instances env = [(name c, cl, text) | (c, Decl vs _ cs) <- fine, (cl, text) <- if c `elem` without then [("Comes", inSteps "Comes" c vs cs), ("Same", inSteps "Same" c vs cs)] else comesFor c vs cs : [sameFor c vs cs | ownEq env]] where
  known = declared_ env; without = endless known
  fine = go known where go ds = let ds' = [x | x@(_, Decl _ _ cs) <- ds, all (all (whole_ (map fst ds) . snd) . snd) cs] in if length ds' == length ds then ds else go ds'
  whole_ ok = \case { Fun {} -> False; TC c as _ -> (take 1 c /= "\5" || c `elem` ok) && all (whole_ ok) as; List a _ -> whole_ ok a; Tup xs _ -> all (whole_ ok . snd) xs; Ref _ a _ -> whole_ ok a; TA a as -> all (whole_ ok) (a : as); _ -> True }
  name c = Map.findWithDefault (lastPart c) c (spelled env)
  heading cl c vs cs = "instance " ++ (if null ctx then "" else "(" ++ intercalate ", " ctx ++ ") => ") ++ cl ++ " " ++ paren (not (null vs)) (unwords (name c : vs)) ++ " where"
    where { fs = concatMap (map snd . snd) cs; ctx = nub [cl ++ " " ++ v | v <- concatMap plain_ fs, v `elem` vs] ++ nub [cl ++ " " ++ erased (spelled env) 10 a | a <- concatMap headed fs, all (`elem` vs) (variables a)] }
  -- the variables that stand for types, and those of a higher kind with their
  -- arguments
  plain_ = \case { TA _ as -> concatMap plain_ as; TV a _ -> [a]; TC _ as _ -> concatMap plain_ as; List a _ -> plain_ a; Tup xs _ -> concatMap (plain_ . snd) xs; Ref _ a _ -> plain_ a; _ -> [] }
  headed = \case { t@(TA _ as) -> t : concatMap headed as; TC _ as _ -> concatMap headed as; List a _ -> headed a; Tup xs _ -> concatMap (headed . snd) xs; Ref _ a _ -> headed a; _ -> [] }
  comesFor c vs cs = ("Comes", intercalate "\1" (heading "Comes" c vs cs : if null cs then ["  comes t = is (t `seq` True)"] else "  comes t = case t of" : [ "    " ++ unwords (conAt env c k : xs) ++ " -> " ++ (if null xs then "is True" else intercalate " /\\ " ["comes " ++ x | x <- xs])
                                                                                                                                   | (k, fs) <- cs, let xs = ["x" ++ show i | i <- [1 .. length fs]]]))
  sameFor c vs cs = ("Same", intercalate "\1" (heading "Same" c vs cs : [ "  same " ++ paren (not (null fs)) (unwords (conAt env c k : v "x")) ++ " " ++ paren (not (null fs)) (unwords (conAt env c k : v "y")) ++ " = " ++ (if null fs then "True" else intercalate " && " (zipWith (\a b -> "same " ++ a ++ " " ++ b) (v "x") (v "y")))
                                                                         | (k, fs) <- cs, let v z = [z ++ show i | i <- [1 .. length fs]]] ++ ["  same _ _ = False" | length cs /= 1]))

  inSteps cl c vs cs = intercalate "\1" (heading cl c vs cs : if cl == "Comes" then ("  comes = go (" ++ steps ++ " :: Int) where") : "    go k t = if k == 0 then is True else case t of" : ["      " ++ unwords (conAt env c k : v "x" fs) ++ " -> " ++ intercalate " /\\ " (zipWith (\x t -> (if again t then "go (k - 1) " else "comes ") ++ x) (v "x" fs) (map snd fs)) | (k, fs) <- cs]
    else ("  same = go (" ++ steps ++ " :: Int) where") : "    go k s t = k == 0 || case (s, t) of" : ["      (" ++ unwords (conAt env c k : v "x" fs) ++ ", " ++ unwords (conAt env c k : v "y" fs) ++ ") -> " ++ intercalate " && " (zipWith3 (\x y t -> (if again t then "go (k - 1) " else "same ") ++ x ++ " " ++ y) (v "x" fs) (v "y" fs) (map snd fs)) | (k, fs) <- cs] ++ ["      _ -> False" | length cs /= 1])
   where { v x fs = [x ++ show i | i <- [1 .. length fs]]; again = \case { TC d as _ -> d == c && as == [TV a [] | a <- vs]; Ref _ a _ -> again a; _ -> False } }

-- ---- reading the records

declaration :: Scope -> [Tok] -> Either String (String, Decl)
declaration sc ts0 = run decl (within sc) ts0 >>= \(d, r) -> if null r || take 1 r == [Id "deriving"] then Right d else Left ("no end" ++ at r) where
  decl = do
    ts <- toks; when_ (contextFirst ts) (bty >> want (Op "=>"))
    c <- toks >>= \case { Id c : r -> c <$ leave r; _ -> no "no name of a type" }
    (vs, qs) <- header
    more <- toks
    cs <- case more of { Op "=" : r -> leave r >> constructors; Id "where" : r -> leave r >> gadt; Op "::" : r -> leave (drop 1 (dropWhile (/= Id "where") r)) >> gadt; _ -> pure [] }
    pure (c, Decl vs qs cs)
  when_ b p = if b then () <$ p else pure ()
  contextFirst = \case { Op "=>" : _ -> True; Op "=" : _ -> False; _ : r -> contextFirst r; [] -> False }
  header = toks >>= \case
    Id "where" : _ -> pure ([], [])
    Id a : r -> leave r >> (\(vs, qs) -> (a : vs, qs)) <$> header
    Sym '(' : Id a : Op "::" : r -> leave r >> ty >> want (Sym ')') >> (\(vs, qs) -> (a : vs, qs)) <$> header
    Sym '[' : r -> leave (drop 1 (dropWhile (/= Sym ']') r)) >> header
    Op ('<' : _) : _ -> angle '<' >> binds >>= \qs -> (\(vs, qs') -> (vs, qs ++ qs')) <$> header
    _ -> pure ([], [])
  binds = do { n <- lower; want (Op "::"); t <- ty; more <- next (Sym ','); if more then ((n, t) :) <$> binds else [(n, t)] <$ angle '>' }
  constructors = do { c <- constructor; more <- next (Op "|"); if more then (c :) <$> constructors else pure [c] }
  constructor = toks >>= \case
    Id "forall" : r -> leave (drop 1 (dropWhile (/= Op ".") r)) >> constructor
    Sym '(' : Op o : Sym ')' : r -> leave r >> (,) o <$> fields
    Id c : r | isUpper (firstOf (lastPart c)) -> do { leave r; fs <- fields; toks >>= \case { Op o@(':' : _) : s -> do { leave s; b <- operand; pure (o, [("", TC c (map snd fs) []), b]) }; _ -> pure (c, fs) } }
    _ -> do { a <- field; toks >>= \case { Op o : r -> do { leave r; b <- operand; pure (o, [a, b]) }; _ -> no "no constructor" } }
  operand = toks >>= \case { Op "!" : r -> leave r >> operand; _ -> (,) "" <$> bty }
  fields = toks >>= \case { Sym '{' : r | record r -> leave r >> concat <$> sepBy recordField (Sym ',') (Sym '}'); ts | startsField ts -> (:) <$> field <*> fields; _ -> pure [] }
  record = \case { Id _ : Op "::" : _ -> True; Id _ : Op ":" : _ -> True; Id _ : Sym ',' : r -> record r; Sym '(' : Op _ : Sym ')' : _ -> True; Sym '}' : _ -> True; _ -> False }
  startsField = \case { Id n : _ -> n /= "deriving"; Sym c : _ -> c `elem` "([{"; Op "!" : _ -> True; _ -> False }
  field = toks >>= \case { Op "!" : r -> leave r >> field; Sym '(' : Id n : Op "::" : r -> do { leave r; t <- ty; want (Sym ')'); pure (n, named n t) }; Sym '(' : Id n : Op ":" : r -> do { leave r; t <- ty; want (Sym ')'); pure (n, named n t) }; _ -> (,) "" <$> aty }
  recordField = do { ns <- some'; _ <- next (Op "::") >>= \b -> if b then pure True else next (Op ":"); _ <- next (Op "!"); t <- ty; pure [(n, named n t) | n <- ns] }
  some' = do { n <- lower; more <- next (Sym ','); if more then (n :) <$> some' else pure [n] }
  gadt = toks >>= \case
    Id c : Op "::" : r -> do { leave r; (_, _, t) <- signature; let { (fs, res) = arguments t }; if asksIn (\_ ps -> any speaks ps) res then no "a condition in the type of a constructor" else ((c, fs) :) <$> gadt }
    Sym c : r | c `elem` "{};" -> leave r >> gadt
    _ -> pure []

-- | A measure that is written in an annotation, as a Haskell function of this
-- name.
measure :: (E -> E) -> Scope -> (String -> String) -> Sub -> String -> String -> [String] -> Either String String
measure own sc at_ names_ f new eqs = intercalate "\1" <$> mapM one eqs where
  one l = case break (== Op "=") (map there (lexer l)) of
    (Id g : pats, _ : rhs) | g == f -> do
      e <- case rhs of { Sym '{' : Id v : r | (_, Op "|" : q) <- break (== Op "|") r -> whole (expression <* want (Sym '}')) (within sc) q >>= value v; _ -> whole expression (within sc) rhs }
      let bound = [x | Id x <- pats]
      pure (new ++ concatMap spaced pats ++ " = " ++ haskell 0 (own $ plain (sub (Map.insert f (V new) (Map.withoutKeys names_ (Set.fromList bound))) e)))
    _ -> Left "no equation"
  there = \case { Id c | isUpper (firstOf c), '.' `notElem` c -> Id (at_ c); t -> t }
  plain e = sub (Map.fromList [('\6' : n, Map.findWithDefault (V n) n names_) | '\6' : n <- freeE e]) e
  value v = \case { O o (V w) e | o `elem` ["=", "==", "<=>"], v == w -> Right e; A (V "Set_emp") [V w] | v == w -> Right (A (V "Set_empty") [L "0"]); _ -> Left "a measure by a relation" }
  spaced t = case t of { Sym c | c `elem` ")],`" -> [c]; Id g | g `elem` ["_"] -> " _"; _ -> ' ' : word t }

-- | A measure for the types of a class, with its instances: a Haskell class
-- with this one method.
classMeasure :: (E -> E) -> Scope -> (String -> String) -> Sub -> String -> String -> String -> [String] -> Either String String
classMeasure own sc at_ names_ f new t is = do
  (_, _, s) <- whole signature (within sc) (lexer t)
  (var, applied_) <- case arguments s of { ([(_, TV a _)], _) -> Right (a, False); ([(_, TA (TV g _) [_])], _) -> Right (g, True); _ -> Left "a measure of a class for an argument of another form" }
  let class_ = "Measured_" ++ filter isAlphaNum new
      one i = case cut '\1' i of
        [] -> Left "no instance"
        h : eqs -> do
          (_, _, a) <- whole signature (within sc) (lexer h)
          argument_ <- case fst (arguments a) of { [(_, List _ _)] | applied_ -> Right "[]"; [(_, TC c as ps)] | applied_, not (null as) -> Right (erased Map.empty 10 (TC c (init as) ps)); [(_, b)] | not applied_ -> Right (erased Map.empty 10 b); _ -> Left "an instance of another form" }
          body <- measure own sc at_ names_ f new (filter (not . all isSpace) eqs)
          Right ("instance " ++ class_ ++ " " ++ argument_ ++ " where" ++ concatMap ("\1  " ++) (cut '\1' body))
  intercalate "\1" . (("class " ++ class_ ++ " " ++ var ++ " where " ++ new ++ " :: " ++ erased Map.empty 0 s) :) <$> mapM one is

-- | A module of the program, or the annotations that Liquid Haskell has for a
-- module of a library: what it declares, and what it imports.
data Module = Module { aliasesOf :: [(Bool, String, [String], [Tok])], synonyms :: [(String, [String], [Tok])], declares, defines :: [String], imports :: [Import], exports :: Maybe [String], fixities :: Map String (Int, Char) }
data Import = Import { from, as_ :: String, qualified_ :: Bool, listed :: Maybe (Bool, [String]) }

main :: IO ()
main = do
  rows <- map (cut '\t') . lines <$> getContents
  let of_ k m = [r | k' : n : r <- rows, k == k', n == m]; order = nub [n | "module" : n : _ <- rows]; top = fromMaybe "" (listToMaybe order)
      named_ t = [(n, [w | Id w <- ws], drop 1 body) | (Id n : ws, body) <- [break (== Op "=") (lexer (spread t))]]
      declared k m = [(c, t) | t : _ <- of_ k m, Just c <- [titled t]]
      readDecl s t = snd <$> declaration s (lexer (dataText t))
      modules = Map.fromList [(m, Module { aliasesOf = [(kind == "term", n, ps, b) | kind : t : _ <- of_ "alias" m, (n, ps, b) <- named_ t], synonyms = [x | t : _ <- of_ "htype" m, x <- named_ t]
                                         , declares = nub (map fst (declared "hdata" m) ++ concat [words x | x : _ <- of_ "odd" m])
                                         , defines = concat [words x | x : _ <- of_ "values" m] ++ [f | f : _ <- of_ "measure" m] ++ concat [map fst cs | (_, t) <- declared "hdata" m, Right (Decl _ _ cs) <- [readDecl nowhere t]]
                                         , imports = [Import i a (q == "qualified") (if l == "all" then Nothing else Just (l == "hiding", words ns)) | i : a : q : l : ns : _ <- of_ "import" m]
                                         , exports = listToMaybe [words x | x : _ <- of_ "exports" m], fixities = Map.fromList [(o, (read n, firstOf side)) | side : n : o : _ <- of_ "fix" m] }) | m <- order]
      unique m c = "\5" ++ m ++ "\5" ++ c
      -- what a module defines: the types of the program, the aliases of
      -- annotations for types and for predicates, and the values
      ownTypes m d = [(n, Alias (m ++ " " ++ n) (hsScope Map.! m) ps b) | (n, ps, b) <- synonyms d] ++ [(c, Named (unique m c)) | c <- declares d]
      ownAliases term m d = [(n, Alias (unwords (m : "alias" : n : map word b)) (lhScope Map.! m) ps b) | (t, n, ps, b) <- aliasesOf d, t == term]
      ownValues m d = [(n, Named m) | n <- nub (defines d)]
      -- for one kind of name: what a name means in each module, including the
      -- names that its imports bring; and what it means in any module, also
      -- with the name of that module in front
      tables pick = (seen, everywhere) where
        exported = Lazy.mapWithKey (\m d -> pick m d ++ case exports d of
          Just es -> [x | i <- imports d, x@(n, _) <- brought i, ("module:" ++ as_ i) `elem` es || not (qualified_ i) && n `elem` es]
          Nothing -> []) modules
        brought i = [x | x@(n, _) <- Map.findWithDefault [] (from i) exported, maybe True (\(hidden, ns) -> (n `elem` ns) /= hidden) (listed i)]
        seen = Lazy.mapWithKey (\m d -> Map.fromListWith (flip (++)) [(n, [x]) | (n, x) <- pick m d ++ [y | i <- imports d, (n, x) <- brought i, y <- [(n, x) | not (qualified_ i)] ++ [(as_ i ++ "." ++ n, x)]]]) modules
        everywhere = Map.fromListWith (flip (++)) [y | (m, d) <- Map.toList modules, (n, x) <- pick m d, y <- [(n, [x]), (m ++ "." ++ n, [x])]]
      -- a name of the module takes precedence over an imported one; one that
      -- the imports do not provide is looked up in all modules, unless its
      -- qualifier is that of an import
      look pick = let (seen, everywhere) = tables pick in \m -> let { d = modules Map.! m; mine = Map.fromListWith (flip (++)) [(n, [x]) | (n, x) <- pick m d]; table = seen Map.! m; quals = map as_ (imports d) } in \n -> case () of
        _ | Just xs <- Map.lookup n mine -> xs
          | Just xs <- Map.lookup n table -> xs
          | any (\q -> n == q ++ "." ++ lastPart n) quals -> []
          | otherwise -> Map.findWithDefault [] n everywhere
      (lookType, lookAlias, lookTerm, lookValue) = (look ownTypes, look (ownAliases False), look (ownAliases True), look ownValues)
      levelsIn d = Map.unions (fixities d : map fixities (Map.elems modules) ++ [Map.fromList [("++", (5, 'r')), (":", (5, 'r'))]])
      valuesIn m = map key . lookValue m
      hsScope = Lazy.mapWithKey (\m d -> Scope (lookType m) (const []) (valuesIn m) (levelsIn d)) modules
      lhScope = Lazy.mapWithKey (\m d -> Scope (\n -> case lookAlias m n of { [] -> lookType m n; xs -> xs }) (lookTerm m) (valuesIn m) (levelsIn d)) modules
      sc = lhScope Map.! top
      hdecls = Map.fromList [(unique m c, readDecl (hsScope Map.! m) t) | m <- order, (c, t) <- declared "hdata" m]
      ldecls = [(k, readDecl (lhScope Map.! m) t >>= agrees m c (Map.lookup k hdecls)) | m <- order, (c, t) <- declared "data" m, let k = case lookType m c of { Named k' : _ -> k'; _ -> unique m c }]
      agrees m c h d@(Decl vs qs cs) = case h of
        Just (Right (Decl hvs _ hcs)) | null cs, null qs -> Right (Decl (if null vs then hvs else vs) qs hcs)
                                    | not (null hcs), sort [(lastPart k, length fs) | (k, fs) <- cs] /= sort [(k, length fs) | (k, fs) <- hcs] -> Left ("the annotation of the type " ++ c ++ " has other constructors than its declaration")
        Just (Left e) -> Left ("the declaration of the type " ++ c ++ ": " ++ e)
        _ | n : _ <- [n | (_, fs) <- cs, (_, t) <- fs, n <- names t, n `notElem` vs ++ map fst qs ++ concatMap (map fst . snd) cs ++ binders t, valuesIn m n /= valuesIn top n] -> Left ("in the annotation of the type " ++ c ++ " `" ++ n ++ "` is something else than here")
          | otherwise -> Right d
      preludes = [("Maybe", Right (Decl ["a"] [] [("Nothing", []), ("Just", [("", TV "a" [])])])), ("Either", Right (Decl ["a", "b"] [] [("Left", [("", TV "a" [])]), ("Right", [("", TV "b" [])])]))]
      odds = [(unique m c, Left ("the family of types " ++ c)) | m <- order, x : _ <- of_ "odd" m, c <- words x] ++ [(unique m c, Left ("a signature for a constructor of the type " ++ c)) | m <- order, c : _ <- of_ "constructor" m]
      hs = Map.fromList (concat [[(n, t'), (n ++ "\3", Tup (map ((,) "") cs) [])] | n : t : _ <- of_ "type" top, Right ((_, cs, t'), _) <- take 1 (filter (either (const False) (const True)) [run signature (within s) (lexer t) | s <- [hsScope Map.! top, nowhere]])])
      hv = concat [words x | m <- order, x : _ <- of_ "values" m]
      ms ex = [(f, new, (numbered m new t ++) <$> measure (tested own ex) (lhScope Map.! m) (\x -> case valuesIn m x of { [m'] -> from_ m' x; _ -> x }) renames f new eqs) | m <- order, f : t : _ <- of_ "measure" m, let { eqs = filter (not . all isSpace) (drop 1 (cut '\1' t)); new = if f `elem` hv then f ++ "_m" else f }, not (null eqs)]
        ++ [(f, new, classMeasure (tested own ex) (lhScope Map.! m) (\x -> case valuesIn m x of { [m'] -> from_ m' x; _ -> x }) renames f new t (concat [of_ "imeasure" m' | m' <- order] >>= \case { g : x : _ | g == f -> [x]; _ -> [] })) | m <- order, f : t : _ <- of_ "cmeasure" m, let new = if f `elem` hv then f ++ "_m" else f]
      -- a measure may be written with the name under which its module is
      -- imported; no module exports one
      renames = Map.fromList ([(f, V n) | (f, n, Right _) <- ms Exact, f /= n] ++ [(as_ i ++ "." ++ f, V n) | d <- Map.elems modules, i <- imports d, (f, n, Right _) <- ms Exact, f `notElem` concat [words x | x : _ <- of_ "values" (from i)]])
      -- a number that is given as the result of a measure has the type that the
      -- measure declares: GHC cannot infer one if the number is only compared
      numbered m new t = case take 1 (cut '\1' t) of
        [l] | (_, Op "::" : ty_) <- break (== Op "::") (lexer l), Right ((_, _, s), _) <- run signature (within (lhScope Map.! m)) ty_, (as, r) <- arguments s, not (null as), n <- erased Map.empty 0 r, n `elem` ["Int", "Integer"] -> new ++ " :: (_) => " ++ concat ["_ -> " | _ <- as] ++ n ++ "\1"
        _ -> ""
      -- of two with the same name, the one of the nearer module counts
      texts ex = Map.fromList (reverse [(new, x) | (_, new, Right x) <- ms ex])
      brings = fst (tables ownTypes) Map.! top; spelledAs = Map.union (Map.fromList [(k, n) | (n, Named k : _) <- Map.toList brings, '.' `notElem` n || not (Map.member (lastPart k) brings)]) (Map.fromList [(unique m c, m ++ "." ++ c) | m <- order, c <- declares (modules Map.! m)])
      own = not (null [() | "equality" : _ <- rows]) || not (null (endless [(c, d) | (c, Right d) <- Map.toList hdecls])); inDecl ex (Decl vs qs cs) = Decl vs qs [(k, [(f, runIdentity (conditions (Identity . tested own ex) t)) | (f, t) <- fs]) | (k, fs) <- cs]
      -- a constructor or a value of another module, qualified with the name of
      -- that module unless its plain name means exactly this in the module of
      -- the properties
      from_ m x = if map key (Map.findWithDefault [] x (fst (tables ownValues) Map.! top)) == [m] || m == top || m `notElem` order then x else m ++ "." ++ x
      conAt_ c k = let k' = from_ (if take 1 c == "\5" then takeWhile (/= '\5') (drop 1 c) else top) k in if isAlpha (firstOf (lastPart k)) then k' else "(" ++ k' ++ ")"
      instances_ = Map.fromListWith (flip (++)) [(c, [t]) | "inst" : c : h : _ <- rows, Right ((_, _, t), []) <- [run signature (within sc) (lexer h)]]
      granted ex = [(runIdentity (conditions (Identity . tested own ex) t'), unwords (words (spread x))) | m <- order, x : _ <- of_ "invariant" m, Right ((_, _, t0), _) <- [run signature (within (lhScope Map.! m)) (lexer (spread x))], Right t' <- [settled (Env instances_ conAt_ own ex top (const True) [] sc Map.empty hs [] [] renames spelledAs) [] t0]]
      isOpen f = maybe True (\es -> f `elem` es || ("module:" ++ top) `elem` es) (exports (modules Map.! top))
      env_ ex = Env instances_ conAt_ own ex top isOpen (granted ex) sc (Map.map (fmap (inDecl ex)) $ Map.unions [Map.fromList odds, Map.fromList ldecls, hdecls, Map.fromList preludes]) hs (hv ++ [n | (_, n, _) <- ms ex])
        ([f | m <- order, f : t : _ <- of_ "measure" m, all (all isSpace) (drop 1 (cut '\1' t)), f `notElem` hv ++ ["len", "fst", "snd"]] ++ [f | (f, _, Left _) <- ms ex]) renames spelledAs
      -- the measures that a text mentions, and those that these mention
      reach ex done = \case { [] -> done; w : ws | Just x <- Map.lookup w (texts ex), Map.notMember w done -> reach ex (Map.insert w x done) (textWords x ++ ws) | otherwise -> reach ex done ws }
      -- the other modes are for a signature that GHC refuses in this one
      exactly_ = env_ Exact
  forM_ (instances exactly_) (\(c, cl, text) -> putStrLn (intercalate "\t" ["instance", c, cl, text]))
  let others ex s hp = Map.unions [hp, with_, selectors exactly_ (concatMap textWords (s : Map.elems hp ++ Map.elems with_))] where with_ = reach ex Map.empty (concatMap textWords (s : Map.elems hp))
  forM_ [r | r@("guard" : _) <- rows] $ \case
    _ : f : new : t : _ -> case guard_ exactly_ f new (lexer (spread t)) of
      Left m -> putStrLn (intercalate "\t" ["unguarded", f, m])
      Right Nothing -> pure ()
      Right (Just (s, hp)) -> forM_ (Map.toList (others Exact s hp)) (\(n, h) -> putStrLn (intercalate "\t" ["helper", f, n, h])) >> putStrLn (intercalate "\t" ["guard", f, s])
    _ -> pure ()
  forM_ [r | r@("sig" : _) <- rows] $ \case
    _ : k : f : p : eta : ex : t : _ -> case property (env_ (modeOf ex)) (read eta) f p (lexer (spread t)) of
      Left m -> putStrLn (intercalate "\t" ["no", k, m])
      Right (s, hp, foreigns, notes, given) -> do
        forM_ (Map.toList (others (modeOf ex) s hp)) (\(n, h) -> putStrLn (intercalate "\t" ["helper", k, n, h]))
        forM_ foreigns (\n -> putStrLn (intercalate "\t" ["foreign", k, n]))
        forM_ notes (\n -> putStrLn (intercalate "\t" ["note", k, n]))
        putStrLn (intercalate "\t" ["property", k, s])
        forM_ given (\g -> putStrLn (intercalate "\t" ["given", k, g]))
    _ -> pure ()
 where modeOf = \case { "plain" -> Plain; "wide" -> Wide; _ -> Exact }
       spread = map (\c -> if c == '\1' then ' ' else c)
       titled t = let hd = takeWhile (`notElem` [Op "=", Id "where"]) (lexer (spread t)) in case dropWhile (/= Op "=>") hd of { _ : Id c : _ -> Just c; _ -> case hd of { Id c : _ -> Just c; _ -> Nothing } }

-- | The text of a data type: after `where`, each line with a signature is one
-- constructor.
dataText :: String -> String
dataText t | "where" `elem` words (map (\c -> if c == '\1' then ' ' else c) t) = concatMap (\l -> (if signed (words l) then " ; " else " ") ++ l) (cut '\1' t)
           | otherwise = map (\c -> if c == '\1' then ' ' else c) t
 where signed = \case { _ : "::" : _ -> True; _ -> False }

cut :: Char -> String -> [String]
cut c s = case break (== c) s of { (a, _ : r) -> a : cut c r; (a, []) -> [a] }
