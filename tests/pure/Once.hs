{-# LANGUAGE OverloadedStrings #-}
-- | Whether a command that has passed has to run again. The record of a command
-- has the words of its command line, the variables, and for each path that it
-- accessed, as given by "Trace", what was there. So there is no handwritten
-- list of what a command reads. The command is skipped if all of that is
-- unchanged (/verifying traces/ in Mokhov, Mitchell and Peyton Jones, /Build
-- Systems a la Carte/, 2018).
-- Pure; "Leave" accesses the files.
module Once (Ask (..), How (..), Input (..), Record (..), asks, lacking, within, inputs, Kept (..), recorded, recordText, readRecord, inputText, readInput, unsure, certain, stands, touches, heeded) where

import Control.Monad (filterM)
import Data.ByteString (ByteString)
import Data.ByteString.Char8 qualified as B
import Data.Char (chr, ord)
import Data.List (isPrefixOf, isSuffixOf, nub, sort)
import Data.Map.Strict (Map)
import Data.Map.Strict qualified as Map
import Data.Set (Set)
import Data.Set qualified as Set
import Trace

-- | A question about a path: whether it is there, and as what; the contents of
-- a file; the names in a folder, except for some, each with whether it is a
-- folder, a link or something else; where a link leads, directly and in the
-- end; for a bare name, which program the shell finds by it; and for a folder
-- in which something else begins, where it really is.
data How = There | Content | Names | Target | Place | Found deriving (Eq, Ord, Show, Enum, Bounded)

data Ask = Ask { how :: How, path :: Path, but :: [ByteString] } deriving (Eq, Ord, Show)

-- | With the answer, in the words of "Leave"; the answer for an absent path is
-- always @-@.
data Input = Input { ask :: Ask, answer :: ByteString } deriving (Eq, Ord, Show)

-- | @ended@: what was wrong with its end, since a failure may be an expected
-- one. @given@: the variables with the hashes of their values. @roots@: where
-- it writes, in this run or an earlier one. @mine@: all files there, as this
-- run has left them, since other commands may read them.
data Record = Record { stamp :: String, took :: Int, ended :: Maybe String, asked' :: [String], given :: [(String, String)], reads', mine :: [Input], roots :: [Path] } deriving (Eq, Show)

-- | The record of a command that did not pass, or for which it is not known
-- what it has read: it never holds, but shows what must not be deleted.
unsure :: Record -> Record
unsure r = r { reads' = [i { answer = "?" } | i <- reads' r] }

certain :: Record -> Bool
certain = all ((/= "?") . answer) . reads'

-- | Whether the answer to a question may change if this path is deleted, with
-- everything below it.
touches :: Path -> Ask -> Bool
touches g (Ask k p _) = p == g || (g <> "/") `B.isPrefixOf` p || k == Names && p == fst (split' g)

-- | The questions that a command has asked, by the output of strace, each with
-- the answers that it got to whether the path was there: none, one, or both
-- if something changed. The first argument tells which paths are ignored;
-- the second has the folders of PATH. If there was nothing at a path in such
-- a folder, the question was which program has this name. What Python has
-- compiled counts as its source.
asks :: (Path -> Bool) -> [Path] -> Trail -> [(Ask, [Bool])]
asks nothing folders s = Map.toList (Map.fromListWith (\a b -> nub (a ++ b)) (concatMap one (Map.toList (looked s))))
 where
  one (p, a) = case python p of
    _ | nothing p -> []
    Just Nothing -> []
    Just (Just source) -> [(Ask Content source [], [True]) | not (absent a)]
    Nothing -> let { (d, b) = split' p; here = [True | there a || content a || names a] ++ [False | absent a]; bare = d `Set.member` search } in
      [(Ask Found b [], []) | bare] ++ if bare && absent a && not (there a) then [] else
        [(Ask k p (if k == Names then "__pycache__" : Map.findWithDefault [] p written else []), here) | k <- ways a]
  ways a = [Target | target a] ++ [Place | place a] ++ case [k | (k, True) <- [(Content, content a), (Names, names a)]] of [] -> [There | through a || not (target a || place a)]; ks -> ks
  search = Set.fromList folders
  written = Map.fromListWith (++) [(d, [b]) | p <- Map.keys (own s), let (d, b) = split' p]

split' :: Path -> (Path, ByteString)
split' p = let (d, b) = B.breakEnd (== '/') p in (if B.length d > 1 then B.dropEnd 1 d else d, b)

-- | The source of a module whose compiled form Python keeps at this path; there
-- is none for the folder and for names that belong to no module.
python :: Path -> Maybe (Maybe Path)
python p = case B.breakSubstring "/__pycache__" p of
  (_, "") -> Nothing
  (d, r) -> Just (case B.split '/' r of ["", _, f] | (m, k) <- B.break (== '.') f, ".cpython-" `B.isPrefixOf` k -> Just (d <> "/" <> m <> ".py"); _ -> Nothing)

-- | Whether a path is one of these folders, or below one.
within :: Set Path -> Path -> Bool
within ds p = not (Set.null ds) && any (`Set.member` ds) (p : ups p)
 where ups q = case split' q of ("/", _) -> []; ("", _) -> []; (d, _) -> d : ups d

-- | The reason why a path is absent: the highest path on the way to it, or
-- the path itself, that is missing or is not a folder. This is also the
-- reason for everything below that, including what the command makes there by
-- another way.
lacking :: Monad m => (Path -> m ByteString) -> Path -> m Path
lacking is p = case split' p of
  (d, b) | b == "" || d `elem` ["", "/"] -> pure p
         | otherwise -> is d >>= \k -> if k == "d" then pure p else lacking is d

-- | The parts of a record, before it is checked whether the answers are still
-- those that the command got: the questions about what is not its own, each
-- as in 'asks'; what it had asked for, or left in an earlier run, and has
-- removed (if that is there again, something else has put it there); what it
-- has left; and its roots.
data Kept = Kept { outside :: [(Ask, [Bool])], taken :: [Path], left :: [Ask], roots' :: [Path] } deriving Show

-- | The arguments are the answers as they are when the command has ended,
-- the names in a folder, the files and links at a path or below it, the
-- paths that are ignored, the folders of PATH, and the roots of the last
-- record. The names in a folder that the command has made are recorded only
-- if the command has listed it, even before it made it again: others put
-- files there too.
recorded :: Monad m => (Ask -> m ByteString) -> (Path -> m [ByteString]) -> (Path -> m [Ask]) -> (Path -> Bool) -> [Path] -> [Path] -> Trail -> m Kept
recorded look namesIn files nothing folders before s = do
  let there p = (/= "-") <$> look (Ask Target p [])
      made = [p | (p, Folder) <- Map.toList (own s), not (nothing p)]
  rs <- filterM there (Set.toList (Set.fromList (before ++ lefts (own s)))); fs <- concat <$> mapM files rs
  folders' <- filterM (fmap (== "d") . look) [Ask There p [] | p <- made]; lists' <- filterM (fmap (== "d") . look . \q -> q { how = There }) [Ask Names p ["__pycache__"] | p <- Set.toList (Set.fromList (listed s ++ [q | (q, a) <- Map.toList (later s), names a])), not (nothing p)]
  gone' <- filterM (fmap not . there) [p | p <- Set.toList (Set.fromList (Map.keys (later s) ++ lacked s)), not (nothing p)]
  let mine' = Set.fromList (map path fs)
      ours (Ask k p _, told) = k `notElem` [Found, Names] && told /= [False] && p `Set.member` mine'
  qs <- unanswered namesIn (filter (not . ours) (asks nothing folders s))
  pure (Kept qs gone' (fs ++ folders' ++ lists') rs)

-- | Without the questions that a list of names also answers: a name that was
-- absent, in a folder whose names are asked for and do not include it.
unanswered :: Monad m => (Path -> m [ByteString]) -> [(Ask, [Bool])] -> m [(Ask, [Bool])]
unanswered namesIn qs = do
  listed' <- Map.fromList <$> mapM (\(p, xs) -> (,) p . (xs ++) <$> namesIn p) [(p, xs) | (Ask Names p xs, _) <- qs]
  pure [q | q@(Ask k p _, told) <- qs, let (d, b) = split' p, not (k == There && told == [False] && maybe False (notElem b) (Map.lookup d listed'))]

-- | The files and links that a command has left; and a folder below which
-- nothing else is recorded, such as one that has been renamed, with
-- everything in it.
lefts :: Map Path Place -> [Path]
lefts o = [p | (p, k) <- Map.toList o, case k of File -> True; Link _ -> True; Folder -> not (full p); Gone -> False]
 where full p = maybe False (((p <> "/") `B.isPrefixOf`) . fst) (Map.lookupGT (p <> "/") o)

-- | The current answers, or the first question for which it is not known what
-- the command has found: something else has written there since it began.
inputs :: Monad m => (Ask -> [Bool] -> m (Maybe Input)) -> [(Ask, [Bool])] -> m (Either Ask [Input])
inputs look = go []
 where
  go done [] = pure (Right (reverse done))
  go done ((q, found') : qs) = look q found' >>= maybe (pure (Left q)) (\i -> go (i : done) qs)

-- | Whether a record still holds, or else why the command has to run: its
-- words, its folder or its variables are different; or something that it
-- accessed has changed, or something that it had left, for itself or for
-- others. The latter may be gone if the test program has deleted it, which
-- the second argument tells.
stands :: Monad m => (Ask -> m ByteString) -> (Path -> Bool) -> [String] -> [(String, String)] -> Record -> m (Maybe String)
stands look deleted ws vs r
  | not (certain r) = pure (Just "it did not pass, or it was not known what it had read")
  | asked' r /= ws = pure (Just "its command has changed, or the folder of the kit")
  | v : _ <- map fst (differ vs (given r)) = pure (Just ("the variable " ++ v ++ " has changed"))
  | otherwise = go ([(False, i) | i <- reads' r] ++ [(True, i) | i <- mine r])
 where
  differ a b = [x | x <- a, x `notElem` b] ++ [x | x <- b, x `notElem` a]
  go [] = pure Nothing
  go ((own', i) : is) = look (ask i) >>= \now -> if now == answer i || own' && now == "-" && deleted (path (ask i)) then go is else pure (Just (said' i now))
  said' (Input (Ask k p _) old) now = B.unpack p ++ (case () of _ | k == Found -> " is another program"; _ | old == "-" -> " is there now"; _ | now == "-" -> " is gone"; _ | k == Names -> " has other names in it"; _ -> " has changed")

-- | The variables that can affect a command: all except those of the terminal
-- and of the desktop; those of the network, which no command uses; those that
-- the test program sets for each command or that name the program itself,
-- which strace sees; and PATH, for which each program counts that was looked
-- up there. So a variable that is not known here makes everything run.
heeded :: [(String, String)] -> [(String, String)]
heeded vs = sort [v | v@(n, _) <- vs, n `notElem` others, not (theirs && "GIT_CONFIG_" `isPrefixOf` n), not (any (`isPrefixOf` n) families), not (any (`isSuffixOf` n) ["_proxy", "_PROXY"])]
 where
  -- the folders in which git may work, as set by a sandbox
  theirs = null [n | (n, x) <- vs, "GIT_CONFIG_KEY_" `isPrefixOf` n, x /= "safe.directory"]
  others = words "_ PATH PWD OLDPWD SHLVL TMPDIR CPUS TESTS MAKE TASTY_NUM_THREADS LANE QUEUE_CPU X T HOSTNAME CI TERM COLORTERM TERMINFO EDITOR VISUAL PAGER SHELL DISPLAY WAYLAND_DISPLAY XAUTHORITY WINDOWID WINDOWPATH DESKTOP_SESSION SESSION_MANAGER INVOCATION_ID JOURNAL_STREAM MANAGERPID LS_COLORS LESSOPEN LESSCLOSE PARINIT GDMSESSION XMODIFIERS AI_AGENT SANDBOX_RUNTIME SYSTEMD_EXEC_PID DEBUGINFOD_URLS USERNAME GIT_SSH_COMMAND GIT_CONFIG_PARAMETERS GIT_EDITOR BASH_FUNC_ll%% TMPPREFIX NoDefaultCurrentDirectoryInExePath DISABLE_V8_COMPILE_CACHE"
  families = ["CLAUDE", "GNOME_", "GTK_", "QT_", "XDG_", "DBUS_", "SSH_", "VTE_", "GPG_", "HIST", "LESS", "GITHUB_", "RUNNER_", "GITLAB_", "ACTIONS_", "KONSOLE", "TMUX", "STY", "CLOUDSDK_", "DOCKER_", "COREPACK_", "NODE_", "GSM_", "CLUTTER_", "MEMORY_PRESSURE_"]

-- ---- the texts

-- | A line for each fact. The inputs are numbers of lines in a list that all
-- records share, since most commands access the same files of GHC. Nothing if
-- a name contains a character that separates the parts of a line.
recordText :: (Input -> Int) -> Record -> Maybe ByteString
recordText n (Record s t e as vs is ms rs) = mapM inputText ms >>= \ms' -> if any (B.elem '\n') rs then Nothing else Just (B.unlines (["passed " <> B.pack s, "took " <> B.pack (show t)] ++ ["ended " <> line' w | Just w <- [e]] ++ ["word " <> line' a | a <- as]
  ++ ["with " <> line' (v ++ "=" ++ x) | (v, x) <- vs] ++ ["read " <> B.unwords (map (B.pack . show . n) is)] ++ ["root " <> r | r <- rs] ++ ["left " <> m | m <- ms'] ++ ["end"]))
 where line' = B.pack . concatMap (\case '\\' -> "\\\\"; '\n' -> "\\n"; c | c > '\x7f' -> "\\u" ++ show (fromEnum c) ++ ";" | otherwise -> [c])

-- | Nothing if a line is missing, for example because the program was stopped,
-- or if a number has no meaning.
readRecord :: (Int -> Maybe Input) -> ByteString -> Maybe Record
readRecord of' s = case B.lines s of
  p : t : ls | Just stamp' <- B.stripPrefix "passed " p, Just (n, "") <- B.readInt =<< B.stripPrefix "took " t, (ls', ["end"]) <- splitAt (length ls - 1) ls -> do
    let field k = [r | l <- ls', Just r <- [B.stripPrefix k l]]
    is <- case field "read " of [l] -> mapM (\w -> B.readInt w >>= \(i, _) -> of' i) (B.words l); _ -> Nothing
    ms <- mapM readInput (field "left ")
    vs <- mapM (\v -> case break (== '=') (plain v) of (a, '=' : b) -> Just (a, b); _ -> Nothing) (field "with ")
    pure (Record (B.unpack stamp') n (case field "ended " of w : _ -> Just (plain w); [] -> Nothing) (map plain (field "word ")) vs is ms (field "root "))
  _ -> Nothing
 where
  plain l = back (B.unpack l)
  back = \case '\\' : 'n' : r -> '\n' : back r; '\\' : 'u' : r | (ds, ';' : r') <- break (== ';') r -> chr (foldl' (\n d -> 10 * n + ord d - 48) 0 ds) : back r'; '\\' : c : r -> c : back r; c : r -> c : back r; "" -> ""

-- | A line of the list, or nothing if a name contains a character that
-- separates the parts of a line.
inputText :: Input -> Maybe ByteString
inputText (Input (Ask k p xs) a) = if any (B.any (`elem` ("\t\n" :: String))) (p : a : xs) then Nothing else Just (B.intercalate "\t" (B.pack (show k) : a : p : sort (nub xs)))

readInput :: ByteString -> Maybe Input
readInput l = case B.split '\t' l of
  k : a : p : xs | Just h <- lookup k [(B.pack (show h), h) | h <- [minBound ..]] -> Just (Input (Ask h p xs) a)
  _ -> Nothing
