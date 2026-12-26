-- | Runs all tests of Prattle (TESTING.md). The tests are made from
-- lists. Checks, proofs and planted faults are commands with words that their
-- output must have. The runs of runs.list give many verdicts each. The laws
-- are QuickCheck properties of the pure modules here. At the end each verdict
-- goes into the list of results.
--
-- > tests [NAME..] [OPTION OF TASTY..]
-- > tests show [NAME..]
-- > tests expect GHC NAME..
-- > tests record GHC/KIND.tsv..
--
-- The first form runs the tests that a NAME stands for: a tier, smoke, ci or
-- full, a KIND, a test KIND.NAME, or a part of its name up to a dot; by default
-- all. First make.sh makes what has changed; with MAKE=no the program only
-- checks that there is nothing to make.
--
-- @show@ prints a summary of the tables, or the lines of these tests with
-- their times. @expect@ marks failures as expected, with what was reported
-- for them as the reason; a test that passed once has to be named in full.
-- @record@ joins tables from elsewhere to those here, from GitHub or from
-- another branch.
module Main (main) where

import Control.Concurrent.MVar
import Control.Concurrent.STM
import Control.Exception
import Control.Monad
import Data.Char (isDigit)
import Data.Functor ((<&>))
import Data.IORef
import Data.IntMap qualified as IntMap
import Data.List (intercalate, isInfixOf, isPrefixOf, isSuffixOf, nub, sort, stripPrefix, tails)
import Data.Map.Strict (Map)
import Data.Map.Strict qualified as Map
import Data.Maybe (fromMaybe, isJust)
import Data.Set qualified as Set
import Data.Time (UTCTime, defaultTimeLocale, diffUTCTime, formatTime, getCurrentTime)
import GHC.IO.Encoding (setLocaleEncoding)
import GHC.IO.Handle.Lock (LockMode (..), hLock, hTryLock)
import Laws
import Ledger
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

-- | The settings of a run. @made@ is a full path; @ghc@ names the folder of the
-- tables; @slow@ is the factor for each time limit.
data Env = Env { made, ghc :: FilePath, cpus :: [String], free :: TVar [String], news :: IORef [Map (String, Name) Verdict], slow :: Double, places :: [(FilePath, String)] }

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
    "record" : fs -> forM_ (map (here </>) fs) $ \f -> do
      there <- doesFileExist f; unless there (die ("no file " ++ f))
      new <- load f; let own = "tests" </> takeFileName (takeDirectory f) </> takeFileName f
      (_, t) <- update own (joined new); putStrLn (own ++ ": " ++ summary t)
    "expect" : g : ws@(_ : _) -> tables >>= \ks -> forM_ [(tableOf g k, k) | (g', k) <- ks, g' == g] $ \(f, k) -> do
      (_, t) <- update f (marked (\n -> any (`chosen` (k ++ "." ++ n)) ws) (\n -> (k ++ "." ++ n) `elem` ws)); putStrLn (f ++ ": " ++ summary t)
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
byHand :: IO [(String, String, String)]
byHand = readFile' "tests/expected.tsv" >>= either (\e -> die ("tests/expected.tsv: " ++ e)) pure . foreseen

marksOf :: String -> [(String, String, String)] -> Map (String, Name) String
marksOf g es = Map.fromList [(split n, w) | (n, v, w) <- es, v `elem` ["*", g]]

-- | The reasons for the tests of one kind.
ofKind :: String -> Map (String, Name) String -> Map Name String
ofKind k given = Map.fromList [(n, w) | ((k', n), w) <- Map.toList given, k' == k]

exhibit :: [String] -> IO ()
exhibit ws = byHand >>= \es -> tables >>= mapM_ (\(g, k) -> noted (ofKind k (marksOf g es)) <$> load (tableOf g k) >>= \t -> if null ws
  then putStrLn (tableOf g k ++ ": " ++ summary t) >> mapM_ (putStrLn . ("  " ++)) [n ++ ": passed " ++ passed e ++ ", failed " ++ failed e ++ ", " ++ said e | (n, e) <- Map.toList (entries t), unexpected e]
  else forM_ [(n, e) | (n, e) <- Map.toList (entries t), any (`chosen` (k ++ "." ++ n)) ws] $ \(n, e) ->
    putStrLn (intercalate ", " ([g ++ " " ++ k ++ "." ++ n ++ ": passed " ++ never (passed e), "failed " ++ never (failed e)] ++ ["expected to, because " ++ mark e | expected e, mark e /= ""] ++ ["under the condition: " ++ mark e | passes e, mark e /= ""] ++ [said e | said e `notElem` ["", mark e]])))
 where never t = if t == "" then "never" else t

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

-- | Runs a command of the shell with checked/on, which limits its memory. Its
-- output goes into MADE/said/NAME. Returns that file, and what is wrong with
-- the way it ended. The time counts from when the command has its CPU. If the
-- time is over, or the run is stopped, the command and everything that it
-- started are killed.
shell :: Env -> Bool -> Int -> String -> String -> [String] -> IO (FilePath, Maybe String)
shell env every minutes name' cmd args = withCpus env every $ \cs -> do
  given <- getEnvironment; let out = made env </> "said" </> map (\c -> if c == '/' then '_' else c) name'
  createDirectoryIfMissing True (takeDirectory out); h <- openFile out WriteMode; nothing <- openFile "/dev/null" ReadMode
  let start = createProcess (proc "checked/on" (["sh", "-c", cmd, "sh"] ++ args))
        { env = Just (("CPUS", cs) : filter ((/= "CPUS") . fst) given), std_in = UseHandle nothing, std_out = UseHandle h, std_err = UseHandle h, new_session = True, close_fds = True }
      -- by the session, since a command such as `timeout` makes a separate
      -- process group; with create_group there would silently be no new
      -- session. Twice, because of processes started in the meantime
      stop (_, _, _, p) = getPid p >>= mapM_ (\i -> replicateM_ 2 (rawSystem "pkill" ["-KILL", "-s", show i]) >> waitForProcess p)
  end <- bracket start stop $ \(_, _, _, p) -> timeout (round (fromIntegral minutes * slow env * 60000000)) (waitForProcess p)
  pure (out, case end of Nothing -> Just ("it did not finish within " ++ show minutes ++ " min" ++ concat [" times " ++ showFFloat Nothing (slow env) "" | slow env /= 1]); Just ExitSuccess -> Nothing; Just (ExitFailure n) -> Just ("exit " ++ show n))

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
  -- a tree that `make.sh trees` did not get to is from earlier texts
  old <- filterM (\t -> not <$> doesFileExist (made env </> "trees" </> t </> "finished")) [takeWhile (`notElem` "/ ") r | s <- tails cmd, Just r <- [stripPrefix "$MADE/trees/" s]]
  forM_ (take 1 old) $ \t -> throwIO (NoVerdict ("make.sh did not finish the tree " ++ t))
  (out, end) <- shell env every minutes (kind ++ "." ++ n) cmd []; there <- has want out; bad <- has "[1-9][0-9]* wrong\\|otherwise [1-9]\\|^DIFFERENT" out
  case end of
    Just why -> failure out why
    Nothing | bad -> failure out "something is wrong"
            | there -> pass <$> readFile' out
            | otherwise -> failure out ("without the words " ++ want)

-- | A run that gives many verdicts. If it did not finish, there are none, and
-- its output up to then is not used.
shared :: Env -> Check -> [String] -> IO (Either String (Map (String, Name) Verdict))
shared env (Check r want cmd) ws = do
  (out, end) <- shell env True 300 (r ++ ".run") cmd ws; there <- has want out; said' <- readFile' out
  let vs = Map.fromListWith max [((k, n), v) | (k, n, v) <- rows r said']
      dead why = failure out (why ++ maybe "" (", " ++) end) <&> \case Failed w -> Left w; _ -> Left why
  if not there then dead "the run did not finish" else if null vs then dead "no verdict in the run" else Right vs <$ modifyIORef' (news env) (vs :)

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
  there <- tables; full <- forM there (\(g, k) -> (,,) g k . entries <$> load (tableOf g k))
  let ts = [(g, k, Map.keys es) | (g, k, es) <- full]; marks = Map.unions ((() <$ given) : [Map.mapKeys ((,) k) (() <$ Map.filter (\e -> expected e && mark e /= "") es) | (g, k, es) <- full, g == ghc env])
      asked k n act = Test k n (singleTest n (Asked (Map.member (k, n) marks) act))
  kit <- once (judged env True 180 "make" (Check "kit" "^== programs" (make ++ "tools plugin library primitives check programs")))
  -- if some trees cannot be made, for example over another GHC, only the tests
  -- that need them fail: prove.sh requires a tree that make.sh has finished
  trees <- once (kit >>= \case Failed _ -> throwIO (NoVerdict "make.kit failed"); _ -> judged env True 180 "make" (Check "trees" "^== trees" (make ++ "trees")))
  let after' :: IO a -> IO a
      after' act = kit >>= \case Failed why -> stopped why; _ -> trees >>= \case Failed why | made' -> stopped why; _ -> act
      stopped why = throwIO (NoVerdict ("make.sh: " ++ line1 why))
      list k file cs = [asked k n (after' (judged env False (if k == "fault" then 150 else 30) k c)) | c@(Check n _ _) <- cs] ++ gone k file [n | Check n _ _ <- cs]
      gone k file there' = [asked k n (throwIO (NoVerdict ("not in " ++ file ++ " any more"))) | (g, k', ns) <- ts, g == ghc env, k' == k, n <- ns, n `notElem` there']
      read' k file = list k file <$> (readFile' file >>= either (\e -> die (file ++ ": " ++ e)) pure . checks)
  proofs <- lines <$> readFile' "checked/proofs.list"; cs <- read' "check" "checked/checks.list"; fs <- read' "fault" "tests/faults.list"
  let ps = list "proof" "checked/proofs.list" [Check d ("^" ++ d ++ ": exit 0;") ("checked/prove.sh " ++ d) | l <- proofs, take 1 l /= "#", d : _ <- [words l]]
  runs <- readFile' "tests/runs.list" >>= either (\e -> die ("tests/runs.list: " ++ e)) pure . checks
  rs <- forM runs $ \c@(Check r _ _) -> do
    let ns = [(k, n) | (k, n) <- nub ([(k, n) | (_, k, ns') <- ts, n <- ns'] ++ Map.keys given), k == r || (r ++ "-") `isPrefixOf` k, (k, n) /= (r, "run")]
        some' = if null ws || any (`elem` (r ++ ".run") : r : map fst ns) ws then [] else nub [word n | w <- ws, k <- nub (r : map fst ns), Just n <- [stripPrefix (k ++ ".") w]]
    get <- once (after' (shared env c some'))
    pure (asked r "run" (either Failed (const Passed) <$> get)
      : [asked k n (get >>= either (throwIO . NoVerdict . line1) (maybe (throwIO (NoVerdict "the run says nothing about it")) pure . Map.lookup (k, n))) | (k, n) <- ns])
  let same act = act >>= \case Failed why | made' -> stopped why; v -> pure v
      all' = [asked "make" n (same act) | (n, act) <- [("kit", kit), ("trees", trees)]] ++ [Test "law" n t | t <- laws, n <- testsNames mempty t] ++ gone "law" "tests/Laws.hs" (concatMap (testsNames mempty) laws) ++ cs ++ ps ++ concat rs ++ fs
  pure (all' ++ [t | (g, k, _) <- ts, g == ghc env, k `notElem` ("make" : map kind all'), t <- gone k "tests/runs.list" []])
 where
  line1 = takeWhile (/= '\n')
  make = if made' then "./make.sh same " else "./make.sh "

-- | The variables that the scripts read for an inspection by hand: other tests
-- than those of the lists, fewer of them, another harness or another kit. No
-- table says with which of these a test passed, so a test never gets them.
byHandOnly :: [String]
byHandOnly = words "ALL CACHE COUNT EDIT EFFORT FLAGS GHC_WARN HANDS HARNESS KIT LIMIT LINES_ LOOP MACHINE MOST OLD ONLY PLAIN PRINT PRINTER PROPERTIES_OUT REUSE ROWS SEED SLOT STEPS WIDTH WRITES"

wanted :: [String] -> String -> Name -> Bool
wanted ws k n = null ws || any (`chosen` (k ++ "." ++ n)) ws

-- | For a run of runs.list a word can also stand for a test that no table has
-- yet, as at the first run over a GHC; the test of the run itself is then
-- selected instead.
picked :: [String] -> Test -> Bool
picked ws t = wanted ws (kind t) (name t) || name t == "run" && any (\w -> any (`isPrefixOf` w) [kind t ++ ".", kind t ++ "-"]) ws

tests :: [String] -> IO ()
tests given = do
  -- into a pipe or a file, such as GitHub's log, what is printed would
  -- otherwise appear only when some kilobytes have accumulated
  hSetBuffering stdout LineBuffering
  -- close_fds, which keeps the locks away from processes that a command leaves
  -- behind, closes each file descriptor up to this limit: half a second for a
  -- command where that is a million
  files <- getResourceLimit ResourceOpenFiles; setResourceLimit ResourceOpenFiles files { softLimit = ResourceLimit (case softLimit files of ResourceLimit n -> min 1024 n; _ -> 1024) }
  list <- readFile' "tests/tiers.list"; began' <- getCurrentTime; let first = fromMaybe [] (tier list "first")
  let ws = if "full" `elem` given then [] else nub (concat [fromMaybe [w] (tier list w) | w <- given])
  when (null ws && not (null given) && "full" `notElem` given) (die ("tests/tiers.list has nothing for " ++ unwords given))
  forM_ byHandOnly $ \v -> lookupEnv v >>= mapM_ (\x -> unsetEnv v >> hPutStrLn stderr (v ++ "=" ++ x ++ " is ignored: it is only for manual runs"))
  from <- fromMaybe "../ghc" <$> lookupEnv "GHC_TREE"; to <- fromMaybe "made" <$> lookupEnv "MADE"; cs <- maybe ["0"] numbers <$> lookupEnv "CPUS"
  createDirectoryIfMissing True to; to' <- canonicalizePath to; from' <- canonicalizePath from; setEnv "MADE" to'; setEnv "GHC_TREE" from'; setEnv "TESTS" =<< getExecutablePath
  lookupEnv "TASTY_NUM_THREADS" >>= maybe (setEnv "TASTY_NUM_THREADS" (show (length cs))) (const (pure ()))
  g <- takeWhile (/= '\n') <$> readProcess (from' </> "_build/stage1/bin/ghc") ["--numeric-version"] ""
  env <- Env to' g cs <$> newTVarIO cs <*> newIORef []
    <*> (lookupEnv "SLOW" >>= maybe (pure 1) (\s -> maybe (die ("SLOW is no number: " ++ s)) pure (readMaybe s)))
    <*> (do ps <- forM ["RATTLE_TREE", "HOME"] (\v -> (, v) . fromMaybe "" <$> lookupEnv v); here <- getCurrentDirectory; pure ([(to', "MADE"), (from', "GHC_TREE")] ++ take 1 ps ++ [(here, "KIT")] ++ drop 1 ps))
  -- without AnTT every function of `loop` would be refused, and a first run
  -- would take that as expected
  memory <- fromMaybe "4194304" . mfilter (/= "") <$> lookupEnv "MEMORY"; room <- hardLimit <$> getResourceLimit ResourceDataSize
  unless (all isDigit memory && read memory >= (3145728 :: Integer)) (die ("MEMORY is " ++ memory ++ ", and AnTT does not begin with less than 3145728 KiB"))
  case room of { ResourceLimit n | n < 1024 * read memory -> die ("this shell allows a process " ++ show (n `div` 1024) ++ " KiB of memory, and MEMORY is " ++ memory); _ -> pure () }
  forM_ cs $ \c -> readProcessWithExitCode "taskset" ["-c", c, "true"] "" >>= \(code, _, _) -> unless (code == ExitSuccess) (die ("CPUS names the CPU " ++ c ++ ", which this machine does not have, or which this process may not use"))
  made' <- (== Just "no") <$> lookupEnv "MAKE"
  withFile (to' </> "tests.lock") AppendMode $ \h -> do
    alone <- hTryLock h ExclusiveLock; unless alone (die ("another run of the tests is using " ++ to'))
    -- the output that a tier keeps is all from this run
    when (any (isJust . tier list) given) (removePathForcibly (to' </> "said"))
    began <- pure (formatTime defaultTimeLocale "%F %T" began'); version <- versionNow
    foreseen' <- byHand; let given' = marksOf g foreseen'
    ts <- known env made' given' ws
    forM_ foreseen' $ \(n, _, _) -> unless (any (\t -> kind t ++ "." ++ name t == n) ts || any (\t -> name t == "run" && picked [n] t) ts) (die ("tests/expected.tsv has " ++ n ++ ", which no list has"))
    forM_ ws $ \w -> unless (any (picked [w]) ts) (die ("no test " ++ w ++ "; the kinds are " ++ unwords (nub (map kind ts))))
    putStrLn ("GHC " ++ g ++ ", version " ++ version ++ ", CPUs " ++ intercalate "," cs)
    defaultMainWithIngredients [listingTests, keeping env ws given' first (began ++ " " ++ version) ts (tookOf given began' cs made')]
      (testGroup "tests" [testGroup k [tree t | t <- ts, kind t == k, picked ws t] | k <- nub (map kind ts)])

-- | How long a run took, with the name of the tier that was requested.
tookOf :: [String] -> UTCTime -> [String] -> Bool -> IO ()
tookOf given began cs made' = getCurrentTime >>= \now ->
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
    pure (\t -> do _ <- final t; ok <- enter env ws given firsts began ts rs; end; pure ok)
  other -> other

-- | Kind and name.
split :: String -> (String, Name)
split n = let (k, m) = break (== '.') n in (k, drop 1 m)

enter :: Env -> [String] -> Map (String, Name) String -> [String] -> Stamp -> [Test] -> [((String, Name), Result)] -> IO Bool
enter env ws given firsts began ts rs = do
  more <- Map.unions <$> readIORef (news env); version <- versionNow
  let of' r = case resultOutcome r of
        Success -> Right (case resultShortDescription r of s | s == asExpected -> Failed (resultDescription r) | s == if' -> PassedIf (resultDescription r); _ -> Passed)
        Failure (TestThrewException e) -> Left (maybe (displayException e) (\(NoVerdict why) -> why) (fromException e))
        Failure TestDepFailed -> Left "what it depends on failed"
        Failure _ -> Right (Failed (resultDescription r))
      -- the run has verdicts for more of its tests than their results show
      vs = Map.union more (Map.fromList [(t, v) | (t, r) <- rs, Right v <- [of' r]])
      -- the kit has changed during the run
      stamp = if any (`isSuffixOf` began) [version, "+"] then began else began ++ "+"
  oks <- forM (nub (map kind ts ++ map fst (Map.keys vs))) $ \k -> do
    -- the tables name no folder of this machine
    let mine = Map.toList (Map.mapKeys snd (inWords (placed (places env)) <$> Map.filterWithKey (\(k', _) _ -> k' == k) vs));
        none = [n ++ ": " ++ why | ((k', n), r) <- rs, k' == k, Left why <- [of' r]]
        here = ofKind k given
        shared' = Map.keysSet more; every = null ws || any (\w -> chosen w k || w == k ++ ".run") ws
        full = and [Map.member (k, name t) vs | t <- ts, kind t == k] && (every || all ((/= k) . fst) shared')
    if null mine && null none then pure True else do
      let f = tableOf (ghc env) k; failures = length [() | (_, v) <- mine, v >= Foreseen "" ""]
      let -- if the table has no run of all yet and nothing of a program,
          -- the failures of that program are not regressions: they are marked
          -- at once, except for a value that differs from GHC's. This is done
          -- only for the kinds that tiers.list names for it
          new old = if whole old /= "" || not (any (`chosen` k) firsts) then Map.empty else let had = Set.fromList (map word (Map.keys (entries old))) in
            Map.fromList [(n, "the first table") | (n, Failed w) <- mine, (k, n) `Set.member` shared', not (worst w), word n `Set.notMember` had, Map.notMember n here]
      old <- if null mine then load f else fst <$> update f (\t -> marked (`Map.member` new t) (const False) (t `joined` ofRun stamp full mine))
      let first = new old; bad = wrong (Map.union here first) old mine; lost = [show (length none) ++ " without a verdict, as " ++ why | why <- take 1 none]
      putStrLn (k ++ ": " ++ show (length mine - failures) ++ " passed, " ++ show (failures - length bad) ++ " failed as expected, " ++ show (length bad) ++ " failed" ++ (if null mine then "" else ", see " ++ f))
      mapM_ (putStrLn . ("  " ++)) (["the first run of these over GHC " ++ ghc env ++ ": its " ++ show (Map.size first) ++ " failures are taken as expected" | not (Map.null first)] ++ bad ++ lost ++ better here old mine)
      pure (null (bad ++ lost))
  let unknown = [w | w <- ws, not (any (chosen w) ([k ++ "." ++ n | (k, n) <- Map.keys vs] ++ [kind t ++ "." ++ name t | t <- ts]))]
  forM_ unknown $ \w -> putStrLn ("no run has a test " ++ w)
  when (null rs) (putStrLn "no test was run")
  pure (and oks && null unknown && not (null rs))
