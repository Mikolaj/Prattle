{-# LANGUAGE GHC2024 #-}
-- | Finds out from git's history, for each example in a list, whether the
-- wish and the properties were there before the code, and for each property
-- whether the code was in the tree when it was written. order.sh runs it;
-- order.list describes the format of an example.
module Main (main) where

import Control.Monad (forM, forM_, unless)
import Data.Char (isAlphaNum, isSpace)
import Data.List (intercalate, isPrefixOf, isSuffixOf, nub)
import Data.Map.Strict (Map)
import Data.Map.Strict qualified as Map
import Data.Maybe (catMaybes, fromMaybe, mapMaybe)
import System.Environment (getArgs, getEnv)
import System.Exit
import System.Process

data Example = Example { name :: String, fields :: [(String, String)] }

-- | A commit that changed a file, with the name that the file had there.
data Change = Change { commit :: String, path :: FilePath } deriving Eq

main :: IO ()
main = do
  list <- getEnv "LIST" >>= readFile; ns <- getArgs
  let named = [e | e <- examples list, null ns || name e `elem` ns]; classes = concat [words (drop 8 l) | l <- lines list, "classes " `isPrefixOf` l]
  unless (all (`elem` map name named) ns && not (null named)) (die "no such example")
  rev <- getEnv "REV"; prefix <- getEnv "PREFIX"; here <- forM named (madeHere rev)
  let es = [e | (e, True) <- zip named here]; others = [name e | (e, False) <- zip named here]
  shallow <- maybe False ("true" `isPrefixOf`) <$> git ["rev-parse", "--is-shallow-repository"]
  unless (null es || not shallow) (die "STOP: this clone has only a part of the history; `git fetch --unshallow` brings the rest")
  rs <- forM es (example (not (null ns)))
  let count w = sum [n | (_, cs) <- rs, (v, n) <- cs, v == w]; bad = length (filter (not . fst) rs)
  unless (null others) (putStrLn ("CONDITIONAL: if the spec came first in the history in which these were made, which this repository does not have: " ++ unwords others))
  putStrLn (show (length es) ++ " examples, " ++ show bad ++ " not in the order that their list claims; properties: " ++ intercalate ", " [show (count w) ++ " " ++ w | w <- [blind, byWord, inView, unknown], w /= unknown || count w > 0] ++ concat ["; waiting for their code: " ++ unwords ws | ws@(_ : _) <- [[name e | (e, (_, cs)) <- zip es rs, ("waits", 1) `elem` cs]]])
  -- otherwise a module of a customer's properties that no example names would
  -- go unnoticed
  customers <- concat <$> mapM (fmap specsOf . readFile . (prefix ++)) (if null ns then classes else [])
  there <- if null customers then pure [] else maybe [] lines <$> git ("ls-files" : "--" : [":(glob)" ++ prefix ++ f | f <- customers])
  let missing = [f | f <- map (drop (length prefix)) there, f `notElem` concat [map (takeWhile (/= '<')) (words r) | e <- named, ("spec", r) <- fields e]]
  mapM_ (\f -> putStrLn ("NO EXAMPLE NAMES " ++ f ++ ", which has a customer's properties")) missing
  unless (bad == 0 && null missing) (exitWith (ExitFailure 1))

-- | Whether the example was made in the history up to this commit. It was if it
-- has no line `history`; otherwise only if the history contains the commit
-- that this line names. A copy of a repository can begin a new history, in
-- which the spec and the code of an old example were added at once.
madeHere :: String -> Example -> IO Bool
madeHere rev e = maybe (pure True) (`before` rev) (lookup "history" (fields e))

-- | The names and patterns of the modules of properties of the class
-- `customer`, from the text of tests/codes.list.
specsOf :: String -> [FilePath]
specsOf s = [f | l <- lines s, "customer | props/" `isPrefixOf` l, f <- words (reverse (takeWhile (/= '|') (reverse l))), "Props.hs" `isSuffixOf` f]

blind, byWord, inView, unknown :: String
blind = "blind"; byWord = "blind only on somebody's word"; inView = "with the code in view"; unknown = "without evidence in git"

examples :: String -> [Example]
examples s = go [(w, dropWhile isSpace r) | l <- lines s, take 1 l /= "#", not ("classes " `isPrefixOf` l), let (w, r) = break isSpace (dropWhile isSpace l), w /= ""]
 where
  go [] = []
  go (("example", n) : r) = let (fs, more) = break ((== "example") . fst) r in Example n fs : go more
  go ((w, _) : _) = error ("the list has the line " ++ show w ++ " before its first example")

git :: [String] -> IO (Maybe String)
git as = readProcessWithExitCode "git" ("--no-optional-locks" : as) "" >>= \(e, a, _) -> pure (if e == ExitSuccess then Just a else Nothing)

-- | The changes of a file up to a commit, the oldest first. If the file was
-- renamed in the commit that gave it this name, the changes under the old
-- name come first. Without `--full-history` git leaves out the branch in
-- which a file began, if a merge took the text of another branch. `git log
-- --follow` would treat a copy as the same file even if the original stays,
-- and a page that began as a copy of another one would seem too old.
changes :: String -> FilePath -> IO [Change]
changes upTo p = maybe [] lines <$> git ["log", "--full-history", "--no-merges", "--reverse", "--topo-order", "--format=%H", upTo, "--", p] >>= \case
  [] -> pure []
  cs@(c : _) -> do
    moved <- maybe [] lines <$> git ["show", "-M", "--name-status", "--format=", c]
    old <- case [o | l <- moved, 'R' : _ <- [l], [_, o, n] <- [tabs l], n == p] of { o : _ -> changes (c ++ "^") o; [] -> pure [] }
    pure (old ++ [Change x p | x <- cs])
 where tabs l = case break (== '\t') l of { (a, _ : r) -> a : tabs r; (a, "") -> [a] }

-- | The changes of a file that the list names, with its path relative to the
-- folder of the kit. After a `<` comes the file that it was copied from,
-- and after that perhaps another one. The changes of the older file come
-- first, except those that were made when the copy was already there. A name
-- with a `*` matches every file that ever fitted it, in any folder of the
-- repository.
history :: String -> FilePath -> String -> IO [Change]
history rev prefix w = case break (== '<') w of
  (f, '<' : older) -> do
    cs <- new f; os <- history rev prefix older
    was <- case cs of { c : _ -> filterIO (fmap not . before (commit c) . commit) os; [] -> pure os }
    pure (was ++ [c | c <- cs, commit c `notElem` map commit was])
  _ -> new w
 where
  new f | '*' `elem` f = maybe [] (go "" . lines) <$> git ["log", "--full-history", "--no-merges", "--reverse", "--topo-order", "--format=>%H", "--name-only", rev, "--", f]
        | otherwise = changes rev (prefix ++ f)
  go c ls = case ls of { ('>' : c') : r -> go c' r; "" : r -> go c r; f : r -> Change c f : go c r; [] -> [] }
  filterIO p xs = catMaybes <$> mapM (\x -> p x >>= \b -> pure (if b then Just x else Nothing)) xs

-- | The text of the file in the commit before the change and in the commit of
-- the change, `Nothing` where the file does not exist.
textsAt :: Change -> IO (Maybe String, Maybe String)
textsAt c = (,) <$> git ["show", commit c ++ "^:" ++ path c] <*> git ["show", commit c ++ ":" ++ path c]

-- | Whether the first commit is the second one or an ancestor of it.
before :: String -> String -> IO Bool
before a b = maybe False (const True) <$> git ["merge-base", "--is-ancestor", a, b]

shown :: String -> IO String
shown c = maybe c (takeWhile (/= '\n')) <$> git ["show", "-s", "--date=format:%F %R", "--format=%h %cd", c]

-- | Selects from the changes of a text, each with the text before and after it,
-- those that changed its words. A new line break is no change. Neither is a
-- copy: a text in a file that did not have it before, if an earlier change in
-- the list had produced it. The first change selected is the one where the
-- text began.
steps :: [(Change, (Maybe String, Maybe String))] -> [Change]
steps = go []
 where
  go _ [] = []
  go seen ((c, (old, new)) : r) = case words <$> new of
    Nothing -> go seen r
    Just t | maybe (t `elem` seen) ((== t) . words) old -> go (t : seen) r
           | otherwise -> c : go (t : seen) r

-- | The text of each property with everything that it uses from its file,
-- without comments.
properties :: String -> [(String, String)]
properties s = [(p, unlines [t | n <- reach [p] [p], Just t <- [Map.lookup n defs]] ++ imports) | p <- Map.keys defs, "p_" `isPrefixOf` p]
 where
  ls = [l | l <- lines s, not (all isSpace l), not ("--" `isPrefixOf` dropWhile isSpace l)]
  blocks [] = []
  blocks (l : r) = let (more, r') = span ((`elem` " \t") . firstOf) r in (l : more) : blocks r'
  firstOf l = case l of { c : _ -> c; "" -> ' ' }
  defs = Map.fromListWith (flip (++)) [(n, unlines b) | b@(l : _) <- blocks ls, n <- names l (unlines b)] :: Map String String
  names l b = case words l of
    w : _ | w `elem` ["import", "module"] -> []
          | w `elem` ["data", "newtype", "type", "class", "instance"] -> nub [x | x@(c : _) <- drop 1 (idents b), c `elem` ['A' .. 'Z']]
          | otherwise -> [takeWhile (\c -> isAlphaNum c || c `elem` "_'") w]
    [] -> []
  imports = unlines [l | l <- ls, "import" `isPrefixOf` l]
  reach done [] = done
  reach done (n : r) = let new = [x | x <- nub (idents (Map.findWithDefault "" n defs)), Map.member x defs, x `notElem` done] in reach (done ++ new) (r ++ new)
  idents t = case dropWhile (not . isAlphaNum') t of { "" -> []; t' -> let (a, r) = span isAlphaNum' t' in a : idents r }
  isAlphaNum' c = isAlphaNum c || c `elem` "_'"

-- | What the comment above a property says about who wrote it.
saysOf :: String -> Map String String
saysOf s = Map.fromList (go [] (lines s))
 where
  go _ [] = []
  go above (l : r) | "--" `isPrefixOf` l = go (l : above) r
                   | "p_" `isPrefixOf` l, (n, ' ' : ':' : ':' : _) <- break (== ' ') l = [(n, w) | w <- take 1 [w | a <- above, w <- [inView, blind], ("-- " ++ w) `isPrefixOf` a]] ++ go [] r
                   | otherwise = go [] r

-- | Prints what git says about an example. Returns whether the example is as
-- its list claims, and how many properties are of each kind. An example that
-- does not claim that its spec was first gets a single line, unless it was
-- requested by name.
example :: Bool -> Example -> IO (Bool, [(String, Int)])
example asked e = do
  rev <- getEnv "REV"; prefix <- getEnv "PREFIX"
  let of' w = concat [words r | (v, r) <- fields e, v == w]; claim = fromMaybe "spec-first" (lookup "order" (fields e)); word = lookup "word" (fields e)
  codes <- forM (of' "code") $ \f -> (,) f <$> history rev prefix f
  let births = nub [commit c | (_, c : _) <- codes]; absent = [f | (f, []) <- codes]
      -- the code was in the tree of this commit, or was added by it
      withCode c = or <$> mapM (`before` c) births
      -- all code came after this commit; for a commit on another branch both
      -- can be false
      early c = if c `elem` births then pure False else and <$> mapM (before c) births
      -- the wish and the properties are saved, and the program is not written
      -- yet
      waits = null births && claim == "spec-first"
      -- the commit changes the code too
      together c = pure (c `elem` concatMap (map commit . snd) codes)
      tell c = do { w <- withCode c; e' <- early c; t <- together c; s <- shown c; pure (s ++ (if t then ", IN ONE COMMIT WITH CODE" else if w then ", after the code" else if null births then "" else if e' then ", before the code" else ", on a branch without the code")) }
  wishes <- forM (of' "wish") $ \f -> do { cs <- history rev prefix f; ts <- mapM textsAt cs; pure (f, steps (zip cs ts)) }
  props <- concat <$> forM (of' "spec") (\f -> do
    cs <- history rev prefix f; ts <- mapM textsAt cs; there <- git ["show", rev ++ ":" ++ prefix ++ takeWhile (/= '<') f]
    let read' = fmap (Map.fromList . properties); all' = [(read' old, read' new) | (old, new) <- ts]; now = if '*' `elem` takeWhile (/= '<') f then lastOf (mapMaybe snd ts) else there
    pure [(p, Map.lookup p =<< fmap saysOf now, steps (zip cs [(Map.lookup p =<< old, Map.lookup p =<< new) | (old, new) <- all'])) | p <- maybe [] Map.keys (read' now)])
  birthLines <- mapM shown births
  -- the parts of the spec: whether each began before the code, and how it
  -- changed since
  wishFirst <- and <$> mapM (\(_, cs) -> or <$> mapM (early . commit) cs) wishes
  judged <- forM props $ \(p, says, cs) -> do
    born <- not . or <$> mapM (early . commit) cs; later <- filterM' (fmap not . early . commit) (drop 1 cs); mixed <- filterM' (together . commit) cs
    let kind | says == Just inView = inView
             | null births = if waits then blind else if word == Nothing then unknown else byWord
             | not born && null later = blind
             -- it was written blind, and was changed when the code was there
             | not born = inView
             | says == Just blind || word /= Nothing = byWord
             | otherwise = inView
        lie = says == Just blind && kind == inView || says == Just blind && kind == byWord && word == Nothing
    pure (p, kind, born, later, mixed, lie)
  mixedWish <- concat <$> forM wishes (\(_, cs) -> filterM' (together . commit) cs)
  let blindFirst = [p | (p, _, False, _, _, _) <- judged]; lies = [p | (p, _, _, _, _, True) <- judged]; mixed = nub ([commit c | (_, _, _, _, cs, _) <- judged, c <- cs] ++ map commit mixedWish)
      right = not (null births) && null absent && not (null (of' "wish")) && wishFirst && not (null blindFirst) && null mixed && null lies
      asClaimed = null lies && case claim of { "spec-first" -> right || waits && ready; _ -> not (null props) }
      kinds = ("waits", if waits && ready then 1 else 0) : [(w, length [() | (_, k, _, _, _, _) <- judged, k == w]) | w <- [blind, byWord, inView, unknown]]
      ready = not (null wishes) && wishFirst && not (null props)
  mixedShown <- mapM shown mixed
  if not asked && claim /= "spec-first" && null lies then putStrLn (name e ++ ": " ++ claim ++ (if right then ", though according to git the spec was first" else "") ++ (if null births then "; the code is not in the history" else "") ++ concat ["; " ++ show n ++ " " ++ w ++ concat [" (" ++ x ++ ")" | w == byWord, Just x <- [word]] | (w, n) <- drop 1 kinds, n > 0]) else do
    putStrLn (name e ++ ": " ++ (if right then "spec first" else if waits && ready then "the spec is there, and no code yet" else if claim == "spec-first" then "WRONG ORDER" else claim ++ ", not spec first")
      ++ concat ["; " ++ w | not right || not asClaimed, w <- catMaybes
          [ if null births && not waits then Just "the code is not in the history" else Nothing, if null absent || null births then Nothing else Just ("no history of " ++ unwords absent)
          , if wishFirst && not (null wishes) then Nothing else Just "the wish was not there before the code", if null blindFirst then Just "no property was there before the code" else Nothing
          , if null mixed then Nothing else Just ("spec and code changed in one commit: " ++ intercalate ", " mixedShown), if null lies then Nothing else Just ("SAYS BLIND, but the code was in the tree: " ++ unwords lies) ]])
    forM_ wishes $ \(f, cs) -> mapM (tell . commit) cs >>= \ts -> putStrLn ("  wish       " ++ f ++ ": " ++ (if null ts then "no history" else intercalate "; then " ts))
    forM_ (if null birthLines then [] else [()]) $ \_ -> putStrLn ("  code       " ++ intercalate "; " birthLines)
    let groups = nub [(k, map commit (later :: [Change]), b) | (_, k, b, later, _, _) <- judged]
    forM_ groups $ \g@(k, later, _) -> do
      let ps = [(p, cs) | (p, _, cs) <- props, (p', k', b, l, _, _) <- judged, p == p', (k', map commit l, b) == g]
      first <- nub <$> mapM (tell . commit) (concatMap (take 1 . snd) ps); ls <- mapM tell later
      putStrLn ("  properties " ++ show (length ps) ++ " " ++ k ++ (if k == byWord then " (" ++ fromMaybe "their own" word ++ ")" else "") ++ ": " ++ intercalate " or " first ++ concatMap ("; changed " ++) ls ++ (if length ps < length props then ": " ++ unwords (map fst ps) else ""))
  pure (asClaimed, kinds)
 where
  lastOf xs = if null xs then Nothing else Just (last xs)
  filterM' f xs = catMaybes <$> mapM (\x -> f x >>= \b -> pure (if b then Just x else Nothing)) xs
