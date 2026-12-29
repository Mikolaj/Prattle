-- | All tests of Prattle, in one program (TESTING.md). The tests come from
-- lists. Checks, proofs and planted faults are commands with words that their
-- output must have; the runs of runs.list give many verdicts each; the laws
-- are QuickCheck properties of the pure modules here and of the linker. At
-- the end each verdict goes into the list of results.
--
-- > tests [NAME..] [OPTION OF TASTY..]
-- >   the tests that a NAME stands for: a tier (smoke, ci or full), a KIND,
-- >   a test KIND.NAME, or a part of its name up to a dot or a slash; by
-- >   default all. First make.sh makes what has changed; with MAKE=no it only
-- >   checks that there is nothing to make
-- > tests first STEP..
-- >   the first run of steps of the matrix over a GHC: it writes their tables,
-- >   and marks as expected the failures of a kind that refusals.list has
-- > tests show [NAME..]
-- >   the state of the tables, or the lines of these tests with their times
-- > tests expect GHC NAME..
-- >   marks failures as expected, with their words as the reason; a test that
-- >   passed once has to be named in full
-- > tests codes
-- >   the rows of the matrix by tests/codes.list, and what is wrong with them:
-- >   a file that no line has, a number that is not the right one
-- > tests matrix [ROW..]
-- >   the matrix: what passes, fails, has no verdict and is not written, by
-- >   step, class of the spec and group of rows; then the holes; or the cells
-- >   of these rows
-- > tests record GHC/KIND.tsv..
-- >   joins tables from elsewhere to those here: from GitHub, or from another
-- >   branch
module Main (main) where

import Control.Concurrent (forkIO, threadDelay)
import Control.Concurrent.MVar
import Control.Concurrent.STM
import Control.Exception
import Control.Monad
import Data.Char (isDigit)
import Data.Either (isLeft)
import Data.Functor ((<&>))
import Data.IORef
import Data.IntMap qualified as IntMap
import Data.List (find, intercalate, isInfixOf, isPrefixOf, isSuffixOf, nub, sort, stripPrefix, tails)
import Data.Map.Strict (Map)
import Data.Map.Strict qualified as Map
import Data.Maybe (fromMaybe, isJust, isNothing, listToMaybe, mapMaybe)
import Data.Set qualified as Set
import Data.Time (UTCTime, defaultTimeLocale, diffUTCTime, formatTime, getCurrentTime)
import GHC.IO.Encoding (setLocaleEncoding)
import GHC.IO.Handle.Lock (LockMode (..), hLock, hTryLock)
import Laws qualified
import Leave (Books (left, ran, records, works), Turn (Turn), clear, closeBooks, openBooks, outdated, turn)
import Ledger
import LinkerLaws qualified
import Matrix (apart, Cell (..), Code (..), Facts, Holes (..), Kind (..), Refusal, Step (..), answered, cells, chart, facts, kindly, kinds, moved, ofIO, reasons, stepOf, worstFirst)
import Matrix qualified
import Numeric (showFFloat)
import Output
import System.Directory
import System.Environment
import System.Exit
import System.FilePath
import System.IO
import System.Posix.Resource (Resource (ResourceDataSize, ResourceOpenFiles), ResourceLimit (..), ResourceLimits (..), getResourceLimit, setResourceLimit)
import System.Process hiding (shell)
import System.Timeout (timeout)
import Test.Tasty
import Test.Tasty.Ingredients
import Test.Tasty.Providers
import Test.Tasty.Runners
import Text.Read (readMaybe)
import TraceLaws qualified

-- | The settings of a run. @made@ is a full path; @ghc@ names the folder of the
-- tables; @slow@ is the factor for each time limit.
data Env = Env { made, ghc :: FilePath, cpus :: [String], free :: TVar [String], news :: IORef [Map (String, Name) Verdict], slow :: Double, places :: [(FilePath, String)]
               , refs :: [Refusal], own :: [String], begins :: Bool, needed :: Map (String, Name) String
               , books :: Books, always :: Bool, marks :: Map (String, Name) String, before' :: IORef (Map String Table), commands :: IORef [(String, [(String, Name)], Maybe Stamp)] }
-- ^ the kinds of refusal; the steps of the matrix as kinds of tests; whether
-- `first` asks for their first tables; the words that a failure needs, by
-- tests/expected.tsv; what decides which commands are skipped, and whether
-- none is; the failures that are marked as expected by hand; the tables as
-- they were before; and for each command its tests, and when it ran if it was
-- skipped

main :: IO ()
main = do
  -- the output of a program may be invalid UTF-8
  any' <- mkTextEncoding "UTF-8//ROUNDTRIP"; setLocaleEncoding any'; mapM_ (`hSetEncoding` any') [stdout, stderr]
  here <- getCurrentDirectory
  filterM (\d -> doesFileExist (d </> "checked/checks.list")) [here, here </> "prattle"] >>= \case
    kit : _ -> setCurrentDirectory kit
    [] -> die "start this program in the folder of the kit"
  getArgs >>= \case
    "show" : ws -> exhibit ws
    ["codes"] -> grid >>= \(Grid _ cs _ _ bad) -> do
      mapM_ putStrLn bad; putStrLn (show (length cs) ++ " rows, " ++ show (length bad) ++ " things wrong"); unless (null bad) exitFailure
    "matrix" : rs -> theMap rs
    "record" : fs -> forM_ (map (here </>) fs) $ \f -> do
      there <- doesFileExist f; unless there (die ("no file " ++ f))
      new <- load f; let own = "tests" </> takeFileName (takeDirectory f) </> takeFileName f
      (_, t) <- update own (joined new); putStrLn (own ++ ": " ++ summary t)
    "expect" : g : ws@(_ : _) -> refusals' >>= \(rs, own) -> tables >>= \ks -> do
     unless (g `elem` map fst ks) (die ("there are no tables over GHC " ++ g ++ concatMap (", but over " ++) [intercalate ", " (nub (map fst ks)) | not (null ks)] ++ ", so nothing is marked"))
     strangers ws [k | k <- ks, fst k == g] >>= mapM_ (\w -> die ("no table over GHC " ++ g ++ " has " ++ w ++ ", so nothing is marked"))
     forM_ [(tableOf g k, k) | (g', k) <- ks, g' == g] $ \(f, k) -> do
      -- of a step this marks only refusals of a kind that refusals.list has;
      -- any other has to be named in full
      let kind' t n = k `notElem` own || maybe False ((== "{") . take 1 . kindly rs k . said) (Map.lookup n (entries t))
      (_, t) <- update f (\t -> marked (\n -> any (`chosen` (k ++ "." ++ n)) ws && kind' t n) (\n -> (k ++ "." ++ n) `elem` ws) t); putStrLn (f ++ ": " ++ summary t)
    as -> let (ws, options) = break ("-" `isPrefixOf`) as in withArgs options (tests ws)

-- ---- the tables

tableOf :: FilePath -> String -> FilePath
tableOf g kind = "tests" </> g </> kind <.> "tsv"

load :: FilePath -> IO Table
load f = doesFileExist f >>= \case
  True -> readFile' f >>= either (\e -> die (f ++ ": " ++ e)) pure . table
  False -> pure empty

-- | Changes a table while no other run can change it. The new text replaces the
-- old one in a single step, so a run that is killed leaves either the old one
-- or the new one. Returns both tables.
update :: FilePath -> (Table -> Table) -> IO (Table, Table)
update f change = withFile "tests/.lock" AppendMode $ \h -> do
  hLock h ExclusiveLock; createDirectoryIfMissing True (takeDirectory f)
  old <- load f; let { t = change old }; writeFile (f ++ ".new") (text t); renameFile (f ++ ".new") f; pure (old, t)

-- | The tables of all GHCs, each given by its GHC and its kind.
tables :: IO [(FilePath, String)]
tables = do
  gs <- filterM (doesDirectoryExist . ("tests" </>)) . sort =<< listDirectory "tests"
  concat <$> forM gs (\g -> do fs <- listDirectory ("tests" </> g); pure [(g, dropExtension f) | f <- sort fs, takeExtension f == ".tsv"])

-- | The handwritten list of the known failures, and its marks for a version of
-- GHC.
byHand :: IO [(String, String, String, String)]
byHand = refusals' >>= \(_, own) -> readFile' "tests/expected.tsv" >>= either (\e -> die ("tests/expected.tsv: " ++ e)) pure . foreseen own

marksOf :: String -> [(String, String, String, String)] -> Map (String, Name) String
marksOf g es = Map.fromList [(split n, w) | (n, v, w, _) <- es, v `elem` ["*", g]]

-- | A verdict of this test, checked for the words that its line in
-- tests/expected.tsv requires, if any: a failure without them counts as
-- another one, in the table too.
foreseenAs :: Env -> (String, Name) -> Verdict -> Verdict
foreseenAs env t@(k, _) = if k `elem` own env then asForeseen (reasons k) (concatMap (apart "; ") ws) else asForeseen pure ws where ws = maybe [] pure (Map.lookup t (needed env))

-- | The reasons for the tests of one kind.
ofKind :: String -> Map (String, Name) String -> Map Name String
ofKind k given = Map.fromList [(n, w) | ((k', n), w) <- Map.toList given, k' == k]

-- | The first of these words that stands for no test of these tables.
strangers :: [String] -> [(FilePath, String)] -> IO (Maybe String)
strangers ws ks = do
  ns <- concat <$> forM ks (\(g, k) -> map ((k ++ ".") ++) . Map.keys . entries <$> load (tableOf g k))
  pure (find (\w -> not (any (chosen w) ns)) ws)

exhibit :: [String] -> IO ()
exhibit ws = (tables >>= strangers ws >>= mapM_ (\w -> die ("no table has " ++ w))) >> byHand >>= \es -> refusals' >>= \(rs, own) -> tables >>= mapM_ (\(g, k) -> let given = ofKind k (marksOf g es) in strays (if k `elem` own then moved rs k else \_ _ -> False) given . noted given <$> load (tableOf g k) >>= \t -> if null ws
  then putStrLn (tableOf g k ++ ": " ++ summary t) >> mapM_ (putStrLn . ("  " ++)) [n ++ ": passed " ++ passed e ++ ", failed " ++ failed e ++ ", " ++ said e | (n, e) <- Map.toList (entries t), unexpected e]
  else forM_ [(n, e) | (n, e) <- Map.toList (entries t), any (`chosen` (k ++ "." ++ n)) ws] $ \(n, e) ->
    putStrLn (intercalate ", " ([g ++ " " ++ k ++ "." ++ n ++ ": passed " ++ never (passed e), "failed " ++ never (failed e)] ++ ["expected to, because " ++ mark e | expected e, mark e /= ""] ++ ["under the condition: " ++ mark e | passes e, mark e /= ""] ++ [said e | said e `notElem` ["", mark e]])))
 where never t = if t == "" then "never" else t

-- ---- the matrix

-- | The matrix according to the texts: the groups of rows, each with the class
-- of its specs; the rows; the steps; the names and facts of each row; and
-- what is wrong with the list of the rows.
data Grid = Grid [((String, String), [Code])] [Code] [Step] (Map String ([(Name, Kind)], Facts)) [String]

grid :: IO Grid
grid = do
  -- what git ignores is generated, except the programs of nofib, which
  -- codes.list names in full; in a kit without git, all files count that are
  -- not in a folder of generated files
  files <- filter (".hs" `isSuffixOf`) <$> (said "git" ["--no-optional-locks", "ls-files", "-co", "--exclude-standard"] >>= either (const (below "")) (pure . lines))
  list <- readFile' "tests/codes.list"; to <- fromMaybe "made" <$> lookupEnv "MADE"
  let named' = [w | l <- lines list, take 1 l /= "#", w <- words l, '/' `elem` w, ".hs" `isSuffixOf` w, '*' `notElem` w, take 1 w /= "$"]
      others = ["checked/proofs.list", "checked/properties/of.sh", "tests/outside.tsv"]
  wrongs <- concat <$> forM ["checked/properties/wrong/", "checked/properties/allowed/"] (\d -> doesDirectoryExist d >>= \case
    True -> map (d ++) . filter (".txt" `isSuffixOf`) <$> listDirectory d; False -> pure [])
  there <- filterM doesFileExist (nub (files ++ named')); texts <- Map.fromList <$> forM there (\f -> (,) f <$> readFile' f)
  others' <- filterM doesFileExist others; more <- Map.fromList <$> forM (others' ++ wrongs) (\f -> (,) f <$> readFile' f)
  saids <- forM (Matrix.commands list) (\c -> (,) c <$> said "sh" ["-c", c]); let said' = Map.fromList [(c, either (const []) lines r) | (c, r) <- saids]
  ss <- readFile' "tests/steps.list" >>= either (\e -> die ("tests/steps.list: " ++ e)) pure . Matrix.steps
  let (cs, bad) = Matrix.codes texts said' list; made'' f = maybe f (to </>) (stripPrefix "$MADE/" f)
  prims <- Map.fromList . concat <$> forM [file c | c <- cs, take 1 (file c) == "$"] (\f -> doesFileExist (made'' f) >>= \case True -> (\t -> [(f, t)]) <$> readFile' (made'' f); False -> pure [])
  runs <- readFile' "tests/runs.list"
  let kindless = ["codes.list names the kind " ++ k ++ ", which tests/runs.list does not have" | l <- lines list, "none" : "|" : "kind" : k : _ <- [words l], not (any ((k ++ " |") `isPrefixOf`) (lines runs))]
      all' = Map.unions [texts, prims, more]; known' = Map.unions (map Matrix.opened (Map.elems texts))
      of' c = (maybe [] (kinds known') (Map.lookup (file c) all'), facts all' cs c)
      groups = [((k, if p == "" then "programs" else p), xs) | k <- Matrix.classes, p <- nub (map group cs), let xs = [c | c <- cs, k `elem` class' c, group c == p], not (null xs)]
      group c = let (a, b) = break (== '/') (row c) in if b == "" then "" else a ++ "/"
      mute = [row c ++ ": it binds no name, so no step has a cell for it, and nothing here compiles it" | c <- cs, Map.member (file c) all', null (fst (of' c))]
  pure (Grid groups cs ss (Map.fromList [(row c, of' c) | c <- cs]) (["the command `" ++ c ++ "` in codes.list " ++ why | (c, Left why) <- saids] ++ kindless ++ bad ++ mute ++ Matrix.misplaced all' cs))
 where
  -- the output of a program, or how it ended
  said p as = try (readProcessWithExitCode p as "") <&> \case
    Right (ExitSuccess, out, _) -> Right out
    Right (ExitFailure n, _, err) -> Left ("ends with " ++ show n ++ concat (take 1 (reverse [": " ++ l | l <- lines err, any (/= ' ') l])))
    Left e -> Left ("does not run: " ++ show (e :: IOException))
  below d = do
    ns <- filter (`notElem` ["made", "dist-newstyle", "work"]) . filter ((/= ".") . take 1) . sort <$> listDirectory (if d == "" then "." else d)
    concat <$> forM ns (\n -> let p = d </> n in doesDirectoryExist p >>= \case True -> below p; False -> pure [p])

-- | The tables of a GHC, by kind.
type Tables = Map String (Map Name Entry)

entryOf :: Tables -> Code -> String -> Name -> Maybe Entry
-- the programs of the kind `loop`, which is not a step yet, are named without
-- the folder
entryOf ts c k x = Map.lookup k ts >>= \t -> listToMaybe (mapMaybe ((`Map.lookup` t) . (++ "." ++ x)) (row c : [r | k == "loop", Just r <- [stripPrefix "loop/" (row c)]]))

-- | The names of a row by the table of @take@, for a program of nofib, whose
-- text is not in the kit: all of them, or those whose type is not @IO@ or
-- @ST@, which are cells of the steps that call a function.
seen :: [Refusal] -> Tables -> Bool -> Code -> [Name]
seen rs ts every c = [x | (n, e) <- maybe [] Map.toList (Map.lookup "take" ts), Just x <- [stripPrefix (row c ++ ".") n], x /= "printed", every || not (ofIO rs (said e))]

-- | The cells of a row in a step, if the step applies to the row.
ofRow :: Grid -> [Refusal] -> Tables -> Code -> String -> Maybe [Cell]
ofRow (Grid _ _ ss names _) rs ts c n = stepOf ss c n >>= \s -> if null (wants s) then Nothing else let (ns, fs) = names Map.! row c in
  Just (if outside c then [Cell x False | n == "take", isJust (entryOf ts c n "printed"), x <- ["printed"]] ++ [Cell x False | x <- seen rs ts (n == "take") c] else cells fs ns s)

-- | Whether a row is a program that is not a file of the kit: its names are
-- known only after @take@ has processed it.
outside :: Code -> Bool
outside c = "nofib/" `isPrefixOf` row c

-- | The holes, by the lines of holes.tsv; what is wrong with these lines; and
-- the contradictions between the steps, by the tables of a GHC.
looked :: Grid -> [Refusal] -> [Holes] -> Tables -> ([(Holes, [(String, Name, Name)])], [String], [String])
looked g@(Grid _ cs ss names _) rs hs ts = (found, wrong', Matrix.against rs [(c, if outside c then seen rs ts True c else map fst ns, fs) | c <- cs, let (ns, fs) = names Map.! row c] (entryOf ts))
 where (found, wrong') = Matrix.held (\r -> concat [class' c | c <- cs, row c == r]) hs [(n, row c, cell x) | c <- cs, n <- nub (map step ss), Just xs <- [ofRow g rs ts c n], x <- xs, open x]

holes' :: IO [Holes]
holes' = readFile' "tests/holes.tsv" >>= either (\e -> die ("tests/holes.tsv: " ++ e)) pure . Matrix.holes

-- | The kinds of refusal, and the names of the steps that have a command, which
-- are kinds of tests.
refusals' :: IO ([Refusal], [String])
refusals' = do
  rs <- readFile' "tests/refusals.list" >>= either (\e -> die ("tests/refusals.list: " ++ e)) pure . Matrix.refusals
  ss <- readFile' "tests/steps.list" >>= either (\e -> die ("tests/steps.list: " ++ e)) pure . Matrix.steps
  pure (rs, nub [step s | s <- ss, command s /= "?", not (null (wants s))])

theMap :: [String] -> IO ()
theMap rs = do
  g@(Grid groups cs ss names bad) <- grid; ks <- tables; hs <- holes'; (refs', _) <- refusals'
  v <- fromMaybe "none" . listToMaybe' <$> filterM (doesDirectoryExist . ("tests" </>)) (nub (map fst ks))
  ts <- Map.fromList <$> forM [k | (g', k) <- ks, g' == v] (\k -> (,) k . entries <$> load (tableOf v k))
  let order = nub (map step ss); (found, wrong', clash) = looked g refs' hs ts
      width t = [maximum (map length col) | col <- foldr (zipWith (:)) (repeat []) t]; line w r = concat [take (k + 2) (x ++ repeat ' ') | (k, x) <- zip w r]
  if null rs then do
    let t = chart groups order (\c n -> Map.lookup n (Matrix.origin (snd (names Map.! row c)))) (ofRow g refs' ts) (entryOf ts)
    putStrLn ("GHC " ++ v ++ "; for each step, the cells that pass (+), fail (x) or have no verdict yet (?), and the holes (o)"); mapM_ (putStrLn . line (width t)) t
    putStrLn "holes, by the lines of tests/holes.tsv:"
    mapM_ (\(h, xs) -> putStrLn (concat ["  ", intercalate "," (in' h), " ", where' h, ": ", show (length xs), ", ", reason h])) found
    putStrLn (show (length clash) ++ " contradictions between the steps"); mapM_ (putStrLn . ("  " ++)) clash
    mapM_ putStrLn (bad ++ wrong'); unless (null (bad ++ wrong' ++ clash)) exitFailure
  else forM_ (take 1 [r | r <- rs, not (any (asked r) cs)]) (\r -> die ("the matrix has no row " ++ r)) >> forM_ [c | c <- cs, any (`asked` c) rs] (\c -> forM_ order $ \n -> forM_ (fromMaybe [] (ofRow g refs' ts c n)) $ \x ->
    putStrLn (concat [n, ".", row c, ".", cell x, ": ", if open x then "a hole" else maybe "no verdict yet" (\e -> (if passes e then "passes" else "fails") ++ (if said e == "" then "" else ", " ++ said e)) (entryOf ts c n (cell x))]))
 where asked r c = row c == r || "/" `isSuffixOf` r && r `isPrefixOf` row c
       listToMaybe' = \case [] -> Nothing; xs -> Just (last xs)

-- ---- commands

-- | An action that is performed at most once, when its result is first needed;
-- others wait for it.
once :: IO a -> IO (IO a)
once act = newMVar Nothing <&> \v -> modifyMVar v (\case Just r -> pure (Just r, r); Nothing -> act <&> \r -> (Just r, r))

-- | Reserves one CPU, or all, while the action runs, so that there are no more
-- processes than CPUs.
withCpus :: Env -> Bool -> (String -> IO a) -> IO a
withCpus env every act = bracket grab (\cs -> atomically (modifyTVar' (free env) (cs ++))) (act . intercalate ",")
 where
  grab = atomically $ do cs <- readTVar (free env); when (length cs < n) retry; writeTVar (free env) (drop n cs); pure (take n cs)
  n = if every then length (cpus env) else 1

-- | A shell command, whose output is in MADE/said/NAME, and its verdicts, which
-- the last argument reads from there, given what is wrong with the end. The
-- command is skipped if it has passed, or failed as expected, and nothing
-- that it accessed has changed; the verdicts are then those of its last run,
-- by the current lists.
shell :: Env -> Bool -> Int -> String -> String -> [String] -> (a -> [((String, Name), Verdict)]) -> (FilePath -> Maybe String -> IO a) -> IO a
shell env every minutes name' cmd args verdicts judge = do
  let out = saidAt env name'; (bare, cmd') = maybe (False, cmd) (True,) (stripPrefix "ONCE=no " cmd)
  olds <- readIORef (before' env)
  -- why the command has to run again: a verdict is red, which includes each
  -- time limit and each missing answer that was not expected; or the test has
  -- failed since, by its table, although it passed here or in a way that was
  -- not expected
  let
      fault since a = case verdicts a of
        [] -> Just "it had no verdict"
        vs -> listToMaybe ([w | (k, xs) <- byKind vs, w <- redOf env (Map.findWithDefault empty k olds) k xs] ++ [k ++ "." ++ n ++ " has failed since" | ((k, n), v) <- vs, Just e <- [Map.lookup k olds >>= Map.lookup n . entries], not (passes e), failed e > since, unexpected e || v < Foreseen "" ""])
  (a, since) <- turn (books env) (Turn name' out (cmd : args) (if always env then Just "the word `again` was given" else Nothing) bare) (started env every minutes out cmd' args) (judge out) fault
  modifyIORef' (commands env) ((name', map fst (verdicts a), since) :); pure a

byKind :: [((String, Name), Verdict)] -> [(String, [(Name, Verdict)])]
byKind vs = Map.toList (Map.fromListWith (flip (++)) [(k, [(n, v)]) | ((k, n), v) <- vs])

-- | Which of these verdicts are red, by the current lists and by the table of
-- this kind as it was before the run: the same that are reported at the end
-- of a run.
redOf :: Env -> Table -> String -> [(Name, Verdict)] -> [String]
redOf env old k vs = wrong (if k `elem` own env then moved (refs env) k else \_ _ -> False) (ofKind k (marks env)) old [(n, entered' env (k, n) v) | (n, v) <- vs]

-- | A verdict in the form that its table has, which names no folder of this
-- machine.
entered' :: Env -> (String, Name) -> Verdict -> Verdict
entered' env t@(k, _) = inWords (if k `elem` own env then kindly (refs env) k else id) . foreseenAs env t . inWords (placed (places env))

saidAt :: Env -> String -> FilePath
saidAt env name' = made env </> "said" </> map (\c -> if c == '/' then '_' else c) name'

-- | Runs a command through checked/on, which limits its memory, after the
-- words of strace or none. The last argument is performed just before the
-- start. All output goes into a file. Returns what is wrong with the end, and
-- the seconds.
-- The time counts from when the command has its CPU. If the limit is exceeded,
-- or the run is stopped, the command and everything that it started are killed.
started :: Env -> Bool -> Int -> FilePath -> String -> [String] -> [String] -> IO () -> IO (Maybe String, Int)
started env every minutes out cmd args before ready = withCpus env every $ \cs -> do
  given <- getEnvironment
  createDirectoryIfMissing True (takeDirectory out); h <- openFile out WriteMode; nothing <- openFile "/dev/null" ReadMode
  let ps = ["sh", "-c", cmd, "sh"] ++ args
      start = createProcess (case before of [] -> proc "checked/on" ps; b : bs -> proc b (bs ++ "checked/on" : ps))
        { env = Just (("CPUS", cs) : filter ((/= "CPUS") . fst) given), std_in = UseHandle nothing, std_out = UseHandle h, std_err = UseHandle h, new_session = True, close_fds = True }
      -- by the session, since a command such as `timeout` makes a separate
      -- process group; with create_group there would silently be no new
      -- session. Twice, because of processes started in the meantime
      stop (_, _, _, p) = getPid p >>= mapM_ (\i -> replicateM_ 2 (rawSystem "pkill" ["-KILL", "-s", show i]) >> waitForProcess p)
  ready; from <- getCurrentTime; end <- bracket start stop $ \(_, _, _, p) -> timeout (round (fromIntegral minutes * slow env * 60000000)) (waitForProcess p)
  took' <- round . (`diffUTCTime` from) <$> getCurrentTime
  pure . (, took') $ case end of Nothing -> Just ("it did not finish within " ++ show minutes ++ " min" ++ concat [" times " ++ showFFloat Nothing (slow env) "" | slow env /= 1]); Just ExitSuccess -> Nothing; Just (ExitFailure n) -> Just ("exit " ++ show n)

-- | Whether a file has a line that matches this pattern.
has :: String -> FilePath -> IO Bool
has pattern' f = rawSystem "grep" ["-q", "--", pattern', f] >>= \case
  ExitSuccess -> pure True
  ExitFailure 1 -> pure False
  _ -> throwIO (NoVerdict ("grep rejects the pattern " ++ pattern'))

-- | The given words with parts of the output of a command. First comes the
-- line that goes into the list: the first one that reports what is wrong, or
-- else the last one. Then come such lines and the last ones. A line in which
-- a script reports that a planted fault was not noticed comes before the
-- others, since the script may have provoked the others and expect them.
failure :: FilePath -> String -> IO Verdict
failure out why = do
  ls <- filter (any (/= ' ')) . lines <$> readFile' out
  let end = drop (length ls - 5) ls; bad = take 3 (concat [filter (\l -> any (`isInfixOf` l) ws) ls | ws <- [unnoticed, ["DIFFERENT", "STOP:"]]])
      unnoticed = ["NOT AS IT SHOULD BE", "NOT NOTICED", "NOT TOLD", "NOT HEEDED", "NOT REFUSED", "NOT PLANTED", ": NOT PROVED", "TAKEN FOR "]
  pure (Failed (intercalate "\n" ((why ++ concatMap (": " ++) (take 1 (bad ++ reverse end))) : map (take 300) (filter (`notElem` end) bad ++ end))))

-- | A check passes if its command ends well and in time, and its output has the
-- required words and none of a failure.
judged :: Env -> Bool -> Int -> String -> Check -> IO Verdict
judged env every minutes kind (Check n want cmd) = do
  let verdict out end = do
        there <- has want out; bad <- has "[1-9][0-9]* wrong\\|otherwise [1-9]\\|^DIFFERENT" out
        case end of
          Just why -> failure out why
          Nothing | bad -> failure out "something is wrong"
                  | there -> pass <$> readFile' out
                  | otherwise -> failure out ("without the words " ++ want)
      out' = saidAt env (kind ++ "." ++ n)
  -- a tree that `make.sh trees` did not get to is from earlier texts
  old <- filterM (\t -> not <$> doesFileExist (made env </> "trees" </> t </> "finished")) [takeWhile (`notElem` "/ ") r | s <- tails cmd, Just r <- [stripPrefix "$MADE/trees/" s]]
  forM_ (take 1 old) $ \t -> throwIO (NoVerdict ("make.sh did not finish the tree " ++ t))
  -- make.sh itself determines what it can skip, and what it makes is there
  -- before anything else begins
  if kind == "make" then started env every minutes out' cmd [] [] (pure ()) >>= verdict out' . fst else shell env every minutes (kind ++ "." ++ n) cmd [] (\v -> [((kind, n), v)]) verdict

-- | A run that gives many verdicts. If it did not finish, there are none, and
-- its output up to then is not used.
shared :: Env -> Bool -> String -> Check -> [String] -> IO (Either String (Map (String, Name) Verdict))
shared env every name' (Check r want cmd) ws = shell env every 300 name' cmd ws (either (const []) Map.toList) judge >>= \vs -> vs <$ mapM_ (\m -> modifyIORef' (news env) (m :)) vs
 where
  judge out end = do
    there <- has want out; said' <- readFile' out
    let vs = Map.fromListWith max [((k, n), v) | (k, n, v) <- rows r said']
        dead why = failure out (why ++ maybe "" (", " ++) end) <&> \case Failed w -> Left w; _ -> Left why
    if not there then dead "the run did not finish" else if null vs then dead "no verdict in the run" else pure (Right vs)

-- | A step of the matrix over one row, on one CPU: its verdicts, or why none of
-- them counts.
stepped :: Env -> Code -> Step -> [(Name, Kind)] -> Maybe [Name] -> IO (Either String (Map Name Verdict))
stepped env c s ns cs = shell env False 90 (k ++ "." ++ row c) (command s) [row c, maybe (file c) (made env </>) (stripPrefix "$MADE/" (file c))] (either (const []) (Map.toList . Map.mapKeys test')) judge >>= \vs ->
  -- `wrong` of Zlib, 41 versions of a minute each, takes half an hour on one
  -- CPU
  vs <$ mapM_ (\m -> modifyIORef' (news env) (Map.mapKeys test' m :)) vs
 where
  k = step s; test' n = (k, row c ++ "." ++ n)
  judge out end = do
    mine <- if isJust cs && take 1 (file c) /= "$" then readFile' (file c) else pure ""; let names' = made env </> "matrix" </> row c </> "names"
    core <- doesFileExist names' >>= \there -> if there then readFile' names' else pure ""
    let agreed = \case Right _ | step s == "take", w : _ <- Matrix.otherKinds mine ns core -> Left w; v -> v
        -- `take` has just printed the names of a program of nofib: a step that
        -- calls functions has to have a verdict for each that is not in `IO`
        cs' = if isNothing cs && step s /= "take" then Just [n | l <- lines core, (n, '\t' : k') <- [break (== '\t') l], k' /= show Io] else cs
    agreed . answered (Matrix.selectors mine) s c cs' end <$> readFile' out >>= \case
      Left why -> failure out why <&> \case Failed w -> Left w; _ -> Left why
      Right vs -> pure (Right vs)

-- ---- the tests

-- | Why a test could not be run. Such a test is red, and the list keeps its old
-- entry.
newtype NoVerdict = NoVerdict String deriving Show
instance Exception NoVerdict where
  displayException (NoVerdict why) = "no verdict: " ++ why
  backtraceDesired _ = False

-- | A test, and whether it is expected to fail. If it does so, it is green, and
-- its result is 'asExpected'; the result of one that passes under a condition
-- is 'if''.
data Asked = Asked Bool (IO Verdict)
instance IsTest Asked where
  run _ (Asked fails act) _ = act <&> \case
    Passed -> if fails then (testPassed "") { resultShortDescription = "OK, which was not expected" } else testPassed ""
    PassedIf w -> (testPassed w) { resultShortDescription = if' }
    Foreseen _ w -> (testPassed w) { resultShortDescription = asExpected }
    Failed w -> if fails && not (worst w) then (testPassed (takeWhile (/= '\n') w)) { resultShortDescription = asExpected } else testFailed w
  testOptions = pure []

data Test = Test { kind :: String, name :: Name, tree :: TestTree }

asExpected, if' :: String
asExpected = "FAILS, as expected"
if' = "OK, under a condition"

-- | All tests, kind by kind. The words of the command line determine what a run
-- of runs.list has to process.
known :: Env -> Bool -> Map (String, Name) String -> [String] -> IO [Test]
known env made' given ws = do
  there <- tables; full' <- forM there (\(g, k) -> (,,) g k <$> load (tableOf g k)); writeIORef (before' env) (Map.fromList [(k, t) | (g, k, t) <- full', g == ghc env])
  let full = [(g, k, entries t) | (g, k, t) <- full']
  let ts = [(g, k, Map.keys es) | (g, k, es) <- full]; marks = Map.unions ((() <$ given) : [Map.mapKeys ((,) k) (() <$ Map.filter (\e -> expected e && mark e /= "") es) | (g, k, es) <- full, g == ghc env])
      asked k n act = Test k n (singleTest n (Asked (Map.member (k, n) marks) (inWords (if k `elem` own env then worstFirst k else id) . foreseenAs env (k, n) <$> act)))
  kit <- once (judged env True 180 "make" (Check "kit" "^== programs" (make ++ "tools plugin library primitives check programs")))
  -- if some trees cannot be made, for example over another GHC, only the tests
  -- that need them fail: prove.sh requires a tree that make.sh has finished
  trees <- once (kit >>= \case Failed _ -> throwIO (NoVerdict "make.kit failed"); _ -> judged env True 180 "make" (Check "trees" "^== trees" (make ++ "trees")))
  runs' <- newIORef []
  let after' :: IO a -> IO a
      after' act = kit >>= \case Failed why -> stopped why; _ -> trees >>= \case Failed why | made' -> stopped why; _ -> act
      stopped why = throwIO (NoVerdict ("make.sh: " ++ line1 why))
      -- the check `reached` uses what the step `run` leaves for all rows, so
      -- the rows that are requested as well come first
      first' k n = when ((k, n) == ("check", "reached")) (readIORef runs' >>= mapM_ (\act -> try act :: IO (Either SomeException ())))
      list k file cs = [asked k n (after' (first' k n >> judged env False (if k == "fault" then 150 else 30) k c)) | c@(Check n _ _) <- cs] ++ gone k file [n | Check n _ _ <- cs]
      gone k file there' = [asked k n (throwIO (NoVerdict ("not in " ++ file ++ " any more"))) | (g, k', ns) <- ts, g == ghc env, k' == k, n <- ns, n `notElem` there']
      read' k file = list k file <$> (readFile' file >>= either (\e -> die (file ++ ": " ++ e)) pure . checks)
  cs <- read' "check" "checked/checks.list"; fs <- read' "fault" "tests/faults.list"
  runs <- readFile' "tests/runs.list" >>= either (\e -> die ("tests/runs.list: " ++ e)) pure . checks
  each <- readFile' "tests/each.list" >>= either (\e -> die ("tests/each.list: " ++ e)) pure . checks
  rs <- forM runs $ \c@(Check r _ _) -> do
    let ns = [(k, n) | (k, n) <- nub ([(k, n) | (_, k, ns') <- ts, n <- ns'] ++ Map.keys given), k == r || (r ++ "-") `isPrefixOf` k, (k, n) /= (r, "run")]
        ks = nub (r : map fst ns ++ [k | w <- ws, let k = takeWhile (/= '.') w, (r ++ "-") `isPrefixOf` k])
        -- all tests of a kind whose name differs from that of the run are
        -- requested by the name of the kind
        some' = if null ws || any (`elem` [r ++ ".run", r]) ws then [] else nub ([word n | w <- ws, k <- ks, Just n <- [stripPrefix (k ++ ".") w]] ++ filter (`elem` ws) (drop 1 ks))
    -- one run for everything that is requested, or one for each program
    programs <- maybe (pure []) (fmap lines . \cmd -> readCreateProcess (proc "sh" ["-c", cmd]) "") (listToMaybe [cmd | Check r' _ cmd <- each, r' == r])
    let parts = [w | w <- programs, null some' || w `elem` map word some']; long = concat [words p | Check r' p _ <- each, r' == r]
    gets <- if null parts then (\g -> [(const True, g)]) <$> once (after' (shared env True (r ++ ".run") c some')) else forM parts (\w -> (,) (== w) <$> once (after' (shared env (w `elem` long) (r ++ "." ++ w) c [w])))
    let get n = fromMaybe (pure (Left "none of its programs has this name")) (listToMaybe [g | (is, g) <- gets, is (word n)])
    pure (asked r "run" (maybe Passed Failed . listToMaybe . concatMap (either pure (const [])) <$> mapM snd gets)
      : [asked k n (get n >>= either (throwIO . NoVerdict . line1) (maybe (throwIO (NoVerdict "the run says nothing about it")) pure . Map.lookup (k, n))) | (k, n) <- ns])
  -- The names of a module that make.sh writes are read from that module, so
  -- if it is not there, make.sh comes first, unless no more than the laws is
  -- requested, or only the names of the tests.
  -- The programs of nofib, which make.sh puts into the kit, may be missing
  -- although MADE is there: it can come from another copy of the kit, as on
  -- GitHub.
  codes' <- readFile' "tests/codes.list"; options <- getArgs
  absent <- filterM (fmap not . doesFileExist) [f | l <- lines codes', take 1 l /= "#", w <- words l, '/' `elem` w, ".hs" `isSuffixOf` w, '*' `notElem` w, let f = maybe w (made env </>) (stripPrefix "$MADE/" w)]
  unless (null absent || not (null ws) && all (\w -> any (`chosen` w) ["law", "make"]) ws || any (`elem` options) ["-l", "--list-tests"]) $
    putStrLn ("make.sh, since " ++ unwords absent ++ " is not there yet") >> void kit
  table'@(Grid _ cs' ss names bad) <- grid; hs <- holes'; gets <- newIORef Map.empty
  let of' = Map.fromList [(k, es) | (g', k, es) <- full, g' == ghc env]; (_, wrong', clash) = looked table' (refs env) hs of'
      -- what `codes` and `matrix` report on the command line, as tests; the
      -- contradictions are those in the tables as they were before this run
      looks = [asked "matrix" n act | (n, act) <- [("codes", found bad), ("holes", found wrong'), ("contradictions", if Map.member "take" of' then found [Matrix.mark' (map (takeWhile (/= ':')) clash) ++ " contradict each other: " ++ intercalate "; " clash | not (null clash)] else throwIO (NoVerdict ("there is no table of `take` over GHC " ++ ghc env)))]]
      found ws' = pure (case ws' of [] -> Passed; w : more -> Failed (intercalate "\n" ((show (length ws') ++ " wrong: " ++ w) : take 20 more)))
  ms <- forM [(c, s) | c <- cs', n <- nub (map step ss), Just s <- [stepOf ss c n], not (null (wants s)), command s /= "?"] $ \(c, s) -> do
    let k = step s; (ns, fs') = names Map.! row c; before = [x | n <- maybe [] Map.keys (Map.lookup k of'), Just x <- [stripPrefix (row c ++ ".") n]]
        static = if outside c then Nothing else Just [cell x | x <- cells fs' ns s, not (open x)]
        -- the names of a program of nofib are those in the table of `take`
        tabled = isJust (Map.lookup "take" of' >>= Map.lookupMin . Map.filterWithKey (\n _ -> (row c ++ ".") `isPrefixOf` n)); now' = fromMaybe (if k /= "take" then seen (refs env) of' False c else if null before then ["printed"] else before) static
    -- what needs theorems needs the trees; `run` needs the names that `take`
    -- leaves, and `ok` the calls of `run`: these two earlier steps are then
    -- done as well, even if they were not requested
    -- if the earlier step has died, what it left may be incomplete or from
    -- another run
    earlier <- readIORef gets; let needs = [either (\why -> Left ("the step `" ++ t ++ "` before it: " ++ why)) (const (Right Map.empty)) <$> act | t <- fromMaybe [] (lookup (step s) [("run", ["take"]), ("ok", ["run"])]), Just act <- [Map.lookup (row c, t) earlier]]
    get <- once ((if any ("theorem" `isSuffixOf`) (wants s) then after' else \act -> kit >>= \case Failed why -> stopped why; _ -> act) (sequence needs >>= maybe (stepped env c s ns static) pure . find isLeft))
    modifyIORef' gets (Map.insert (row c, step s) get); when (k == "run" && any (wanted ws k . ((row c ++ ".") ++)) now') (modifyIORef' runs' ((() <$ get) :))
    pure ([asked k (row c ++ "." ++ x) (get >>= either (throwIO . NoVerdict . line1) (maybe (throwIO (NoVerdict "its step says nothing about it")) pure . Map.lookup x)) | x <- now']
      ++ [asked k (row c ++ ".printed") (throwIO (NoVerdict "its names are not known before `take` has them in its table")) | isNothing static, k /= "take", not tabled]
      ++ [asked k (row c ++ "." ++ x) (throwIO (NoVerdict "it is no longer a cell of its step")) | x <- before, x `notElem` now'])
  let there' = Set.fromList [(step s, row c) | c <- cs', s <- ss, Just s == stepOf ss c (step s), not (null (wants s)), command s /= "?"]
      lost = [asked k n (throwIO (NoVerdict "tests/codes.list no longer has this row, or tests/steps.list no longer has this step for it")) | k <- own env, n <- maybe [] Map.keys (Map.lookup k of'), (k, takeWhile (/= '.') n) `Set.notMember` there']
      same act = act >>= \case Failed why | made' -> stopped why; v -> pure v
      all' = [asked "make" n (same act) | (n, act) <- [("kit", kit), ("trees", trees)]] ++ [Test "law" n t | t <- laws, n <- testsNames mempty t] ++ gone "law" "tests/Laws.hs" (concatMap (testsNames mempty) laws) ++ looks ++ cs ++ concat rs ++ concat ms ++ lost ++ fs
  pure (all' ++ [t | (g, k, _) <- ts, g == ghc env, k `notElem` ("make" : map kind all'), t <- gone k "tests/runs.list" []])
 where
  line1 = takeWhile (/= '\n')
  make = if made' then "./make.sh same " else "./make.sh "

-- | The variables that the scripts read for an inspection by hand: other tests
-- than those of the lists, fewer of them, another harness or another kit. No
-- table says with which of these a test passed, so a test never gets them.
byHandOnly :: [String]
byHandOnly = words "ALL CACHE CHECKING COUNT DONE EDIT EFFORT FLAGS FOR_SECONDS GHC_WARN HANDS HARNESS KEEP KIT LIMIT LINES_ LOOP MACHINE MOST OLD ONLY OUT PLAIN PRINT PRINTER PROGRAMS PROPERTIES_OUT REUSE ROWS SEED SLOT STEPS TIMES WIDTH WRITES"

laws :: [TestTree]
laws = Laws.laws ++ TraceLaws.laws ++ LinkerLaws.laws

wanted :: [String] -> String -> Name -> Bool
wanted ws k n = meant ws (k ++ "." ++ n)

-- | For a run of runs.list a word can also stand for a test that no table has
-- yet, as at the first run over a GHC; the test of the run itself is then
-- selected instead.
picked :: [String] -> Test -> Bool
picked ws t = wanted ws (kind t) (name t) || name t == "run" && any (\w -> any (`isPrefixOf` w) [kind t ++ ".", kind t ++ "-"]) ws

tests :: [String] -> IO ()
tests words' = do
  -- into a pipe or a file, such as GitHub's log, what is printed would
  -- otherwise appear only when some kilobytes have accumulated
  hSetBuffering stdout LineBuffering
  let given = filter (`notElem` ["first", "again"]) words'
  -- close_fds, which keeps the locks away from processes that a command leaves
  -- behind, closes each file descriptor up to this limit: half a second for a
  -- command where that is a million
  files <- getResourceLimit ResourceOpenFiles; setResourceLimit ResourceOpenFiles files { softLimit = ResourceLimit (case softLimit files of ResourceLimit n -> min 1024 n; _ -> 1024) }
  list <- readFile' "tests/tiers.list"; began' <- getCurrentTime; let first = fromMaybe [] (tier list "first")
  let ws = asWords list given; positive = filter ((/= "!") . take 1) ws
  when (null positive && not (null given) && "full" `notElem` given) (die ("tests/tiers.list has nothing for " ++ unwords given))
  forM_ byHandOnly $ \v -> lookupEnv v >>= mapM_ (\x -> unsetEnv v >> hPutStrLn stderr (v ++ "=" ++ x ++ " is ignored: it is only for manual runs"))
  -- tasty also reads each of its options from the environment: with a pattern,
  -- a part of the tests would run and pass for all
  getEnvironment >>= \es -> forM_ [(v, x) | (v, x) <- es, "TASTY_" `isPrefixOf` v, v /= "TASTY_NUM_THREADS"] $ \(v, x) -> unsetEnv v >> hPutStrLn stderr (v ++ "=" ++ x ++ " is ignored: options of tasty come last on the command line")
  from <- fromMaybe "../ghc" <$> lookupEnv "GHC_TREE"; to <- fromMaybe "made" <$> lookupEnv "MADE"; cs <- maybe ["0"] numbers <$> lookupEnv "CPUS"
  createDirectoryIfMissing True to; to' <- canonicalizePath to; from' <- canonicalizePath from; setEnv "MADE" to'; setEnv "GHC_TREE" from'; setEnv "TESTS" =<< getExecutablePath
  g <- takeWhile (/= '\n') <$> readProcess (from' </> "_build/stage1/bin/ghc") ["--numeric-version"] ""; (refs', own') <- refusals'; foreseen' <- byHand; let given' = marksOf g foreseen'
  self <- getExecutablePath
  env' <- Env to' g cs <$> newTVarIO cs <*> newIORef []
    <*> (lookupEnv "SLOW" >>= maybe (pure 1) (\s -> maybe (die ("SLOW is no number: " ++ s)) pure (readMaybe s)))
    <*> (do ps <- forM ["RATTLE_TREE", "HOME"] (\v -> (, v) . fromMaybe "" <$> lookupEnv v); here <- getCurrentDirectory; pure ([(to', "MADE"), (from', "GHC_TREE")] ++ take 1 ps ++ [(here, "KIT")] ++ drop 1 ps)) <*> pure refs' <*> pure own' <*> pure ("first" `elem` words') <*> pure (Map.fromList [(split n, x) | (n, v, _, x) <- foreseen', v `elem` ["*", g]])
    <*> pure (error "no books yet") <*> pure ("again" `elem` words') <*> pure given' <*> newIORef Map.empty <*> newIORef []
  -- without AnTT every function of `loop` would be refused, and a first run
  -- would take that as expected
  memory <- fromMaybe "4194304" . mfilter (/= "") <$> lookupEnv "MEMORY"; room <- hardLimit <$> getResourceLimit ResourceDataSize
  unless (all isDigit memory && read memory >= (3145728 :: Integer)) (die ("MEMORY is " ++ memory ++ ", and AnTT does not begin with less than 3145728 KiB"))
  case room of { ResourceLimit n | n < 1024 * read memory -> die ("this shell allows a process " ++ show (n `div` 1024) ++ " KiB of memory, and MEMORY is " ++ memory); _ -> pure () }
  forM_ cs $ \c -> readProcessWithExitCode "taskset" ["-c", c, "true"] "" >>= \(code, _, _) -> unless (code == ExitSuccess) (die ("CPUS names the CPU " ++ c ++ ", which this machine does not have, or which this process may not use"))
  made' <- (== Just "no") <$> lookupEnv "MAKE"
  withFile (to' </> "tests.lock") AppendMode $ \h -> do
    alone <- hTryLock h ExclusiveLock; unless alone (die ("another run of the tests is using " ++ to'))
    began <- pure (formatTime defaultTimeLocale "%F %T" began'); version <- versionNow
    bs <- openBooks to' self (began ++ " " ++ version); let env = env' { books = bs }
    terminal <- hIsTerminalDevice stdout; unless terminal (void (forkIO (progress bs began')))
    -- after a run of a tier, all output files are from this run, except those
    -- of the commands that it skips
    when (any (isJust . tier list) given) $ doesDirectoryExist (to' </> "said") >>= \there -> when there $ do
      kept <- Set.fromList . map (takeFileName . saidAt env) . Map.keys <$> readMVar (records bs)
      listDirectory (to' </> "said") >>= mapM_ (\f' -> unless (f' `Set.member` kept) (removePathForcibly (to' </> "said" </> f')))
    ts <- known env made' given' ws
    forM_ foreseen' $ \(n, _, _, _) -> unless (any (\t -> kind t ++ "." ++ name t == n) ts || any (\t -> name t == "run" && picked [n] t) ts) (die ("tests/expected.tsv has " ++ n ++ ", which no list has"))
    forM_ (map (\w -> fromMaybe w (stripPrefix "!" w)) ws) $ \w -> unless (any (picked [w]) ts) (die ("no test " ++ w ++ "; the kinds are " ++ unwords (nub (map kind ts))))
    -- as many threads as tests, since the cells of a row all wait for one
    -- command; withCpus ensures that no more commands run than there are CPUs
    lookupEnv "TASTY_NUM_THREADS" >>= maybe (setEnv "TASTY_NUM_THREADS" (show (max (length cs) (length (filter (picked ws) ts))))) (const (pure ()))
    putStrLn ("GHC " ++ g ++ ", version " ++ version ++ ", CPUs " ++ intercalate "," cs)
    defaultMainWithIngredients [listingTests, keeping env ws given' first (began ++ " " ++ version) ts (tookOf bs given began' cs made')]
      (testGroup "tests" [testGroup k [tree t | t <- ts, kind t == k, picked ws t] | k <- nub (map kind ts)])

-- | A line every ten minutes. With @--hide-successes@ a run in which every test
-- passes prints none until its end, some hours later in the tier @ci@.
progress :: Books -> UTCTime -> IO ()
progress bs began = forever (threadDelay 600000000 >> getCurrentTime >>= \now -> length <$> readMVar (ran bs) >>= \m ->
  hPutStrLn stderr ("after " ++ show (round (diffUTCTime now began / 60) :: Int) ++ " minutes: " ++ show m ++ " commands have ended"))

-- | How long a run took, with the name of the tier that was requested.
tookOf :: Books -> [String] -> UTCTime -> [String] -> Bool -> IO ()
tookOf bs given began cs made' = getCurrentTime >>= \now -> readMVar (left bs) >>= \n -> length <$> readMVar (ran bs) >>= \m -> do
  putStrLn (show (length n) ++ " commands were left out, since they had passed or failed as expected, and nothing that they used has changed; " ++ show m ++ " ran")
  putStrLn ((if null given then "full" else unwords given) ++ ": " ++ show (round (diffUTCTime now began) :: Int) ++ " s on " ++ show (length cs) ++ " CPUs" ++ (if made' then "" else ", with make.sh"))

-- | The numbers in @4-7,9@.
numbers :: String -> [String]
numbers s = case break (== ',') s of
  (a, r) -> (case break (== '-') a of (x, '-' : y) -> map show [read x .. read y :: Int]; _ -> [a]) ++ (if r == "" then [] else numbers (drop 1 r))

-- | The last commit that changed the kit, with a + if there are changes on top
-- of it; the tables do not count.
versionNow :: IO String
versionNow = either (\e -> const "unknown" (e :: IOException)) id <$> try (do
  h <- git ["log", "-1", "--format=%h"]; s <- git ["status", "--porcelain"]; pure (if h == "" then "unknown" else takeWhile (/= '\n') h ++ ['+' | s /= ""]))
 where git as = readProcess "git" (["--no-optional-locks"] ++ as ++ ["--", ".", ":!tests/*/*.tsv"]) ""

-- | The console reporter, followed by the list: the verdicts go into the
-- tables, and the run is red if a test has no verdict or fails and is not
-- expected to.
keeping :: Env -> [String] -> Map (String, Name) String -> [String] -> Stamp -> [Test] -> IO () -> Ingredient
keeping env ws given firsts began ts end = case consoleTestReporter of
  TestReporter os report -> TestReporter os $ \opts tests' -> report opts tests' <&> \go status -> do
    final <- go status
    rs <- forM (zip (testsNames opts tests') (IntMap.elems status)) $ \(n, v) -> (,) (split (drop (length "tests.") n)) <$> atomically (readTVar v >>= \case Done r -> pure r; _ -> retry)
    pure (\t -> do _ <- final t; ok <- enter env ws given firsts began ts rs; swept env; closeBooks (books env); end; pure ok)
  other -> other

-- | Deletes what tests/goes.list names among the files of commands that passed,
-- and writes to MADE/passed/stays what of that is still there and why.
swept :: Env -> IO ()
swept env = when (works (books env)) $ do
  list <- filter (\l -> take 1 l /= "#" && any (/= ' ') l) . lines <$> readFile' "tests/goes.list"
  (n, size, stay) <- clear (books env) list
  writeFile (made env </> "passed/stays") (unlines [g ++ '\t' : w | (g, w) <- stay])
  when (n > 0) (putStrLn (show n ++ " files and folders of commands that passed were deleted, " ++ show (size `div` 1000000) ++ " MB"))

-- | Kind and name.
split :: String -> (String, Name)
split n = let (k, m) = break (== '.') n in (k, drop 1 m)

enter :: Env -> [String] -> Map (String, Name) String -> [String] -> Stamp -> [Test] -> [((String, Name), Result)] -> IO Bool
enter env ws given firsts began ts rs = do
  -- what the tier excludes from a run does not count here either, even if the
  -- script has reported it
  more <- Map.filterWithKey (\(k, n) _ -> not (takenOut ws (k ++ "." ++ n))) . Map.unions <$> readIORef (news env); version <- versionNow; cs <- readIORef (commands env); old' <- outdated (books env)
  let stale = Map.fromList [(t, w) | (c, w) <- old', (c', ts', _) <- cs, c == c', t <- ts']; away = Map.fromList [(t, at) | (_, ts', Just at) <- cs, t <- ts']
      of' t r = maybe (outcome r) Left (Map.lookup t stale)
      outcome r = case resultOutcome r of
        Success -> Right (case resultShortDescription r of s | s == asExpected -> Failed (resultDescription r) | s == if' -> PassedIf (resultDescription r); _ -> Passed)
        Failure (TestThrewException e) -> Left (maybe (displayException e) (\(NoVerdict why) -> why) (fromException e))
        Failure TestDepFailed -> Left "what it depends on failed"
        Failure _ -> Right (Failed (resultDescription r))
      -- the run has verdicts for more of its tests than their results show
      vs = Map.withoutKeys (Map.union more (Map.fromList [(t, v) | (t, r) <- rs, Right v <- [of' t r]])) (Map.keysSet stale)
      -- the kit has changed during the run
      stamp = if any (`isSuffixOf` began) [version, "+"] then began else began ++ "+"
  oks <- forM (nub (map kind ts ++ map fst (Map.keys vs))) $ \k -> do
    let mine = Map.toList (Map.mapKeys snd (Map.mapWithKey (entered' env) (Map.filterWithKey (\(k', _) _ -> k' == k) vs)))
        none = [n ++ ": " ++ why | (t@(k', n), r) <- rs, k' == k, Left why <- [of' t r]]
        here = ofKind k given
        shared' = Map.keysSet more; every = null ws || any (\w -> chosen w k || w == k ++ ".run") ws
        full = and [Map.member (k, name t) vs | t <- ts, kind t == k] && (every || all ((/= k) . fst) shared')
    if null mine && null none then pure True else do
      let f = tableOf (ghc env) k
      there <- doesFileExist f
      let isStep = k `elem` own env; failures = length [() | (_, v) <- mine, v >= Foreseen "" ""]
      let -- if the table has no run of all yet and nothing of a program,
          -- the failures of that program are not regressions: they are marked
          -- at once, except for a value that differs from GHC's. This is done
          -- only for the kinds that tiers.list names for it. For a step of the
          -- matrix it is done only if `first` was given, there is no table yet,
          -- and the refusal is of a kind that refusals.list has
          new old = if isStep then Map.fromList [(n, "the first table") | begins env, not there, (n, Failed w) <- mine, not (worst w), take 1 w == "{", Map.notMember n here] else if whole old /= "" || not (any (`chosen` k) firsts) then Map.empty else let had = Set.fromList (map word (Map.keys (entries old))) in
            Map.fromList [(n, "the first table") | (n, Failed w) <- mine, (k, n) `Set.member` shared', not (worst w), word n `Set.notMember` had, Map.notMember n here]
      old <- if null mine then load f else fst <$> update f (\t -> marked (`Map.member` new t) (const False) (entered stamp (ofKind k away) full mine t))
      let first = new old; less = under old mine; bad = wrong (if isStep then moved (refs env) k else \_ _ -> False) (Map.union here first) old mine
          lost = ["this is the first table of this step over GHC " ++ ghc env ++ ", and it has not been read yet: `expect " ++ ghc env ++ " " ++ k ++ "` marks in it what is refused for a known reason" | isStep, not there, not (begins env)]
            ++ ["there is a table of this step already, so `first` marks nothing; `expect " ++ ghc env ++ " " ++ k ++ "` does" | isStep, there, begins env, not (null bad)] ++ [show (length none) ++ " without a verdict, as " ++ why | why <- take 1 none]
      putStrLn (k ++ ": " ++ show (length mine - failures) ++ " passed, " ++ show (failures - length bad) ++ " failed as expected, " ++ show (length bad) ++ " failed" ++ (if null mine then "" else ", see " ++ f))
      mapM_ (putStrLn . ("  " ++)) (["the first run of these over GHC " ++ ghc env ++ ": its " ++ show (Map.size first) ++ " failures are taken as expected" | not (Map.null first)] ++ [show (length less) ++ " of them under a condition that the table did not have" | not (null less)] ++ less ++ bad ++ lost ++ better here old mine)
      pure (null (bad ++ lost))
  let unknown = [w | w <- ws, take 1 w /= "!", not (any (chosen w) ([k ++ "." ++ n | (k, n) <- Map.keys vs] ++ [kind t ++ "." ++ name t | t <- ts]))]
  forM_ old' $ \(c, w) -> putStrLn (c ++ " has no verdict: " ++ w)
  forM_ unknown $ \w -> putStrLn ("no run has a test " ++ w)
  when (null rs) (putStrLn "no test was run")
  pure (and oks && null old' && null unknown && not (null rs))
