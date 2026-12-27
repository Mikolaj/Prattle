-- | usage: says DIR HOLDS.antt NAME.. ; prints two modules of AnTT, for the
-- properties NAME of the project DIR of `start.sh`, each of which has an Eq
-- file.
--
-- `Says` has two declarations for each property. NAME_says is the proposition
-- that the text of the property states. NAME-means says that a No of its run
-- refutes the proposition and a Yes proves it.
--
-- `Proved` has NAME-cannot-fail for each property with a declaration
-- `NAME-holds` in the module Holds: the machine on the Core of the
-- property never evaluates to No. `NAME-holds` takes the arguments of the
-- property. After each argument whose code has a bound (Word8 to Word64, Int,
-- Char) it takes a proof of `fits CODE x ≡ true`. It also takes the laws, if
-- it requires them.
--
-- The proposition is derived, connective by connective, from the plain
-- function, which `NAME-right` of the Eq file connects to GHC's Core. Nothing
-- here is trusted: AnTT checks NAME-means, and rejects it if a proposition is
-- not that of the run.
module Main (main) where

import Control.Monad (when)
import Data.Char (isSpace)
import Data.List (dropWhileEnd, unsnoc, intercalate, isInfixOf, isPrefixOf, isSuffixOf, nub)
import Data.Maybe (fromMaybe, isJust)
import System.Directory (doesFileExist)
import System.Environment (getArgs)
import System.Exit (die)

-- | Splits a term into its parts: a word, or a group in brackets with its text.
atoms :: String -> [String]
atoms s = case dropWhile isSpace s of
  "" -> []
  r@(c : _)
    | c `elem` "([" -> let (a, b) = group r in case atoms b of
        (x : xs) | take 1 b /= " ", "." `isPrefixOf` b -> (a ++ x) : xs
        xs -> a : xs
    | otherwise -> let (a, b) = break (\d -> isSpace d || d `elem` ")]") r in a : atoms b

-- | The group in brackets at the start, and what comes after it.
group :: String -> (String, String)
group = go (0 :: Int)
  where
    go _ "" = ("", "")
    go n (c : cs)
      | c `elem` "([{" = let (a, b) = go (n + 1) cs in (c : a, b)
      | c `elem` ")]}" = if n == 1 then ([c], cs) else let (a, b) = go (n - 1) cs in (c : a, b)
      | otherwise = let (a, b) = go n cs in (c : a, b)

bare :: String -> String
bare s = let t = trim s in if take 1 t == "(" && null (trim (snd (group t))) && not (isTuple t) then bare (inside t) else t
  where isTuple t = ',' `elem` level0 (inside t)

inside :: String -> String
inside = dropEnd 1 . drop 1

level0 :: String -> String
level0 "" = ""
level0 s@(c : cs) = if c `elem` "([{" then level0 (snd (group s)) else c : level0 cs

lastOf :: [String] -> String
lastOf = foldl (\_ x -> x) ""

dropEnd :: Int -> [a] -> [a]
dropEnd n xs = take (length xs - n) xs

trim :: String -> String
trim = dropWhile isSpace . dropWhileEnd isSpace

par :: String -> String
par s = if length (atoms s) > 1 then "(" ++ s ++ ")" else s

-- | The arms of @[ p ↦ t | .. ]@.
arms :: String -> [(String, String)]
arms g = [(trim p, trim (drop 1 t)) | a <- bars (0 :: Int) "" (inside g), not (null (trim a)), let (p, t) = break (== '↦') a]
  where
    bars _ acc "" = [reverse acc]
    bars n acc (c : cs)
      | c `elem` "([{" = bars (n + 1) (c : acc) cs
      | c `elem` ")]}" = bars (n - 1) (c : acc) cs
      | c == '|', n == 0, take 1 cs /= "|", take 1 acc /= "|" = reverse acc : bars n "" cs
      | otherwise = bars n (c : acc) cs

-- | Changes each word.
unwords' :: (String -> String) -> String -> String
unwords' _ "" = ""
unwords' f s@(c : cs) = if wordy c then let (w, r) = span wordy s in f w ++ unwords' f r else c : unwords' f cs

wordy :: Char -> Bool
wordy d = not (isSpace d) && d `notElem` "()[]{},.;"

wordsOf :: String -> [String]
wordsOf s = case dropWhile (not . wordy) s of "" -> []; r -> let (w, r') = span wordy r in w : wordsOf r'

-- | Replaces words by terms.
put :: [(String, String)] -> String -> String
put sub = unwords' (\w -> fromMaybe w (lookup w sub))

data Def = Def [String] String  -- the words on its left, and its text

-- | The plain function of a name, from an Eq file: the words on its left and
-- its text. If it is in a module with parameters, these come first.
defOf :: [String] -> String -> Maybe Def
defOf ls name = case [(i, l) | (i, l) <- zip [0 ..] ls, take 1 (words l) == [name], "=" `elem` words l] of
  (i, l) : _ -> let (left, right) = break (== '=') l
                    ind = length (takeWhile isSpace l)
                    more = takeWhile (\k -> all isSpace k || length (takeWhile isSpace k) > ind || trim k == "]") (drop (i + 1) ls)
                    outer = if ind == 0 then [] else free (reverse (take i ls))
                in Just (Def (outer ++ drop 1 (words left)) (unwords (words (unwords (drop 1 right : takeWhile (not . all isSpace) more)))))
  [] -> Nothing
  where
    free above = case filter ("mod _" `isPrefixOf`) above of
      m : _ -> concat [words (takeWhile (/= ':') g) | g <- groups m]
      [] -> []
    groups s = case dropWhile (`notElem` "(\n") s of "" -> []; r -> let (a, b) = group r in inside a : groups b

type Env = String -> Maybe Def

-- | What a term means that gives a verdict at the effort @n@, or a claim if
-- @n@ is `Nothing`; the proof of its `Means`; and the names that have to be
-- unfolded.
says :: Env -> Maybe String -> String -> Either String (String, String, [String])
says env n t0 = case atoms t of
  "elim" : e : rest | [as'] <- filter ("[" `isPrefixOf`) (take 1 (reverse rest)) -> do
    let of' = arms as'
    parts <- mapM (says env n . snd) of'
    let ty = "elim " ++ e ++ " [ " ++ intercalate " | " [p ++ " ↦ " ++ a | ((p, _), (a, _, _)) <- zip of' parts] ++ " ]"
        run = "elim r [ " ++ intercalate " | " [p ++ " ↦ " ++ b | (p, b) <- of'] ++ " ]"
        ty' = "elim r [ " ++ intercalate " | " [p ++ " ↦ " ++ a | ((p, _), (a, _, _)) <- zip of' parts] ++ " ]"
        pr = "elim " ++ e ++ " as (λ r. Means (" ++ maybe id (\x -> (("λ " ++ x ++ ". ") ++)) n run ++ ") (" ++ ty' ++ ")) [ "
             ++ intercalate " | " [p ++ " ↦ " ++ q | ((p, _), (_, q, _)) <- zip of' parts] ++ " ]"
    Right (ty, pr, concat [o | (_, _, o) <- parts])
  "cond" : b : rest | [x, y] <- rest -> says env n ("elim " ++ b ++ " [ true ↦ " ++ bare x ++ " | false ↦ " ++ bare y ++ " ]")
  f : as | Just as' <- dropEffort as -> known f as'
  _ -> Left ("no form for: " ++ take 200 t)
  where
    t = bare t0
    dropEffort as = case n of
      Nothing -> Just as
      Just x | Just (front, end) <- unsnoc as, end == x -> Just front
      _ -> Nothing
    known "is_" [b] = Right (par (bare b) ++ " ≡ true", "is_-means _", [])
    known "over_back" [a, b] = two a b (\p q -> "(" ++ p ++ ") × (" ++ q ++ ")") "over_back-means"
    known "eq_eq_gt" [a, b] = two a b (\p q -> "(" ++ p ++ ") → (" ++ q ++ ")") "eq_eq_gt-means"
    known "each" [xs, f] | Just (Def ps b) <- env (takeWhile (not . isSpace) (bare f)), g : given <- atoms (bare f), length ps == length given + 2 = do
      let x = "a'" ; m = lastOf ps
      (p, q, o) <- says env (Just m) (put (zip ps (given ++ [x])) b)
      Right ("(" ++ x ++ " : _) → Member " ++ x ++ " " ++ xs ++ " → " ++ p, "each-means _ _ (λ " ++ x ++ ". " ++ q ++ ") _", g : o)
    known f as | Just (Def ps b) <- env f, length ps == length as + 1 = do
      (p, q, o) <- says env (Just (lastOf ps)) (put (zip ps as) b)
      Right (p, q, f : o)
    known f _ = Left ("no reading for `" ++ f ++ "` in: " ++ take 200 t)
    two a b k lemma = do
      (p, x, o) <- says env Nothing a
      (q, y, o') <- says env Nothing b
      Right (k p q, lemma ++ " (" ++ x ++ ") (" ++ y ++ ")", o ++ o')

-- | The type in the declaration of a name in a file: from the line that begins
-- with it in the first column, with the indented lines after it.
signature :: [String] -> String -> Maybe String
signature ls name = case dropWhile (\l -> not (any (`isPrefixOf` l) [name ++ " :", "pub " ++ name ++ " :", "unfoldable pub " ++ name ++ " :"])) ls of
  l : more -> Just (unwords (words (unwords (drop 1 (dropWhile (/= ':') l) : takeWhile (\k -> " " `isPrefixOf` k) more))))
  [] -> Nothing

-- | Splits @A → B → C@ at the outermost level.
arrows :: String -> [String]
arrows s = map trim (go (0 :: Int) "" s)
  where
    go _ acc "" = [reverse acc]
    go n acc (c : cs)
      | c `elem` "([{" = go (n + 1) (c : acc) cs
      | c `elem` ")]}" = go (n - 1) (c : acc) cs
      | c == '→', n == 0 = reverse acc : go n "" cs
      | otherwise = go n (c : acc) cs

main :: IO ()
main = do
  as <- getArgs
  case as of
    dir : holds : names -> do
      let src = dir ++ "/antt/src/"
      there <- doesFileExist holds
      hs <- if there then lines <$> readFile holds else pure []
      made <- mapM (one src hs) names
      let good = apart [x | Right x <- made]
          bad = [n ++ ": " ++ e | (n, Left e) <- zip names made]
          proved = [x | x@(n, _, _, _, _) <- good, isJust (signature hs (n ++ "-holds"))]
          front = ["from Prim.Native.Nat use ℕ", "from std.Bool use Bool, false, true", "from std.Path use ◌≡◌", "from Deep.Claim use Means"]
      writeFile (src ++ "Says.antt") (unlines (nub ("-- printed by says from the Eq files: what each property says" : [named "Says" m | (_, _, m, _, _) <- good, not (null m)]
        ++ merged (front ++ concat [u | (_, u, _, _, _) <- good])) ++ concat [d | (_, _, _, d, _) <- good]))
      writeFile (src ++ "Proved.antt") (unlines (nub ("-- printed by says: the run of each property that holds never says No on the machine" : [named "Proved" m | (_, _, m, _, _) <- proved, not (null m)]
        ++ merged (front ++ concat [u | (_, u, _, _, _) <- proved])) ++ (if null proved then [] else [importOf proved "Says" (concatMap (\(n, _, _, _, _) -> [n ++ "_says", n ++ "-means"]) proved), importOf proved "Holds" [n ++ "-holds" | (n, _, _, _, _) <- proved]]
        ++ ["from Deep.Laws use " ++ intercalate ", " ls | let ls = [l | l <- ["OrdLaws"], any (\(_, _, _, _, d) -> any (l `isInfixOf`) d) proved], not (null ls)])
        ++ concat [d | (_, _, _, _, d) <- proved]))
      mapM_ (putStrLn . ("Says: no reading of " ++)) bad
      putStrLn ("Says: " ++ show (length good) ++ " read, " ++ show (length proved) ++ " with a proof")
    _ -> die "usage: says DIR HOLDS.antt NAME.."
  where
    -- If two properties take a name from one module at different types, such
    -- as `++` at texts and at numbers, it gets another name from the second
    -- type on. So does a name in the arguments that an import gives to its
    -- module, such as the `rel` in `(with_rel (rel nat) no_rels)`, which with
    -- type variables is different from the one without them. Then the module is
    -- another one too, so this is repeated until nothing changes
    apart xs = settle [[] | _ <- xs]
      where
        settle subs = let new = [sub s u | (s, (_, u, _, _, _)) <- zip subs xs] in if new == subs then zipWith named' subs xs else settle new
          where
            named' s (n, u, m, d, e) = (n, map (again s) u, m, map (put s) d, map (put s) e)
            at s l = put s (headOf l)
            pairs = nub [(at s l, here x) | (s, (_, u, _, _, _)) <- zip subs xs, l <- u, x <- names' (after l)]
            other h x = case takeWhile (/= h) (nub [k | (k, y) <- pairs, y == x]) of { [] -> x; ks -> x ++ "_" ++ show (length ks + 1) }
            sub s u = nub [(here x, y) | l <- u, x <- names' (after l), let y = other (at s l) (here x), y /= here x]
            again s l = at s l ++ " use " ++ intercalate ", " [if y' == y then x else takeWhile (/= ' ') x ++ " as " ++ y' | x <- names' (after l), let y = here x, let y' = other (at s l) y]
        -- for `foldr as foldr2` the name that the text uses
        here x = lastOf (words x)
    -- one line for each module
    merged ls = [h ++ " use " ++ intercalate ", " (nub (concat [names' (after l) | l <- ls, headOf l == h])) | h <- nub (map headOf ls)]
    headOf l = unwords (takeWhile (/= "use") (words l))
    after l = unwords (drop 1 (dropWhile (/= "use") (words l)))
    names' = map trim . foldr (\c acc -> if c == ',' then "" : acc else case acc of a : as -> (c : a) : as; [] -> [[c]]) [""]
    named m pars = "mod " ++ m ++ " " ++ pars
    importOf good m xs = "from Deep." ++ m ++ (if any (\(_, _, q, _, _) -> not (null q)) good then " Vars VarRs" else "") ++ " use " ++ intercalate ", " xs

-- | For a property: its name, the imports, the parameters of its module, the
-- declarations of `Says`, and that of `Proved`.
one :: FilePath -> [String] -> String -> IO (Either String (String, [String], String, [String], [String]))
one src hs n = do
  let file = src ++ "EqP" ++ camel (drop 2 n) ++ ".antt"
  ok <- doesFileExist file
  if not ok then pure (Left ("no " ++ file)) else do
    ls <- lines <$> readFile file
    let env f = if (n ++ "_arg") `isPrefixOf` f then own (drop (length n + 4) f) <$> defOf ls f else Nothing
        -- renames its variables to names that no other text has, since the text
        -- is inserted into another one
        own k (Def ps b) = Def (map (apart k) ps) (unwords' (apart k) b)
        apart k w = case w of 'x' : c : _ | c >= '0', c <= '9' -> w ++ "_" ++ k; _ -> w
        header = fromMaybe "" (lookup' "mod Eq" ls)
        pars = dropWhile (/= '(') header
        imports = [l | l <- logical ls, "from " `isPrefixOf` l, not ("Deep.Loops" `isInfixOf` l)]
    pure $ do
      Def ps b <- maybe (Left "no plain function") Right (defOf ls n)
      sig <- maybe (Left "no signature") Right (signature ls n)
      mach <- maybe (Left "no theorem on the machine") Right (signature ls (n ++ "-machine"))
      (p, q, o) <- says env (Just (lastOf ps)) b
      let xs = dropEnd 1 ps; tys = take (length xs) (arrows sig)
          quant = concat ["(" ++ x ++ " : " ++ t ++ ") " | (x, t) <- zip xs tys] ++ (if null xs then "" else "→ ")
          machine = arrows mach; run = lastOf machine; before = intercalate " → " (dropEnd 1 machine)
          app f = unwords (f : xs); e = lastOf ps
          thunks = concat [[x, x ++ "_thunk", x ++ "_is"] | x <- ps]
          value = drop (length "(rel verdict_ty).is ") run
          rest = snd (group value)
          -- whether the proof requires that the instance that is the first
          -- argument obeys the laws of its class
          lawful = maybe False ("Laws" `isInfixOf`) (signature hs (n ++ "-holds"))
          -- after an argument whose code has a bound comes the proof that it is
          -- within the bound, `fits CODE x ≡ true`, which follows from the
          -- machine's premise about the argument
          -- the theorem on the machine may have other names for the arguments
          -- than the handwritten plain function, so the arguments are matched
          -- by their order
          binders = [takeWhile wordy (inside g) | g : t : _ <- map atoms (dropEnd 1 machine), "_thunk :" `isInfixOf` t]
          code x = take 1 [bare (drop (length "(rel ") (dropEnd (length ").is") r)) | r : y : _ <- map atoms machine, Just y == lookup x (zip ps binders), "(rel " `isPrefixOf` r, ").is" `isSuffixOf` r]
          within x = ["(fits-of " ++ par c ++ " " ++ x ++ " (of " ++ x ++ "_thunk) " ++ x ++ "_is)" | c <- code x, any (`elem` ["byte", "char", "word16", "word32", "word64", "int"]) (wordsOf c)]
          held = unwords ((n ++ "-holds") : concat [x : within x ++ ["laws" | lawful, i == (0 :: Int)] | (i, x) <- zip [0 ..] xs])
          lemmas = [("is_-means", "EqIs"), ("over_back-means", "EqOverBack"), ("eq_eq_gt-means", "EqEqEqGt"), ("each-means", "EqEach")]
          theirs = [at m ++ " use " ++ l | (l, m) <- lemmas, l `isInfixOf` q] ++ ["from Deep.Claim use Member" | "Member " `isInfixOf` p]
          -- a connective over any type is a module with parameters: this
          -- imports the lemma at the parameters at which the property uses the
          -- connective, after the imports that these parameters need
          at m = case [h | l <- imports, let h = takeWhile (/= "use") (words l), take 2 h == ["from", "Deep." ++ m]] of h : _ -> unwords h; [] -> "from Deep." ++ m
          self = "from Deep.EqP" ++ camel (drop 2 n) ++ (if null pars then "" else " Vars VarRs") ++ " use " ++ intercalate ", " (nub (n : (n ++ "-machine") : (n ++ "_ok") : o))
      when (lawful && not ("ord_dict" `isInfixOf` mach)) (Left "its proof asks for the laws of another class than `Ord`")
      Right (n, self : imports ++ theirs, if null pars then "" else pars,
        [ "", "abbrev pub " ++ n ++ "_says : " ++ quant ++ "Type 0", app (n ++ "_says") ++ " = " ++ p, ""
        , "pub " ++ n ++ "-means : " ++ quant ++ "Means (" ++ app n ++ ") (" ++ app (n ++ "_says") ++ ")"
        , "unfolding " ++ unwords (nub (n : o)), app (n ++ "-means") ++ " = " ++ q ],
        [ "", "pub " ++ n ++ "-cannot-fail : " ++ before ++ (if lawful then " → OrdLaws " ++ concat (take 1 xs) else "") ++ " → (v : Verdict) × (rel verdict_ty).is v " ++ trim rest ++ " × ¬ (v ≡ no_)"
        , unwords ((n ++ "-cannot-fail") : thunks ++ ["good"] ++ ["laws" | lawful]) ++ " = (" ++ unwords (n : ps) ++ ", " ++ unwords ((n ++ "-machine") : thunks ++ ["good"])
          ++ ", λ no'. (" ++ app (n ++ "-means") ++ ").refutes " ++ e ++ " no' (" ++ held ++ "))" ])
  where
    lookup' w ls = case [l | l <- logical ls, w `isPrefixOf` l, "(" `isInfixOf` l] of l : _ -> Just l; [] -> Nothing
    camel s = case s of c : cs | c >= 'a', c <= 'z' -> toEnum (fromEnum c - 32) : go cs; _ -> go s
    go s = case s of '_' : c : cs | c >= 'a', c <= 'z' -> toEnum (fromEnum c - 32) : go cs; '\'' : cs -> go cs; c : cs -> c : go cs; "" -> ""
    -- each line joined with its continuation lines
    logical ls = case ls of
      [] -> []
      l : r -> let (m, r') = span (\k -> " " `isPrefixOf` k && not (all isSpace k)) r in unwords (l : map trim m) : logical r'

