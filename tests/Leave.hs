{-# LANGUAGE MultiWayIf, OverloadedStrings #-}
-- | Skips a command that has passed, or failed as expected, and for which
-- "Once" reports that nothing has changed. Otherwise runs it under strace,
-- and keeps the record of what it accessed if it passes or fails as expected.
--
-- The data for this is in MADE/passed: a record for each command; `answers`,
-- the list of the answers that the records share; `hashes`, the hashes of files
-- by their sizes and times; `ran`, what the last run had to run and why; and
-- `gone`, what was deleted of the files left by such commands.
module Leave (Books (..), Turn (..), openBooks, closeBooks, turn, outdated, clear) where

import Control.Concurrent (threadDelay)
import Control.Concurrent.MVar
import Control.Exception
import Control.Monad
import Data.ByteString (ByteString)
import Data.ByteString.Char8 qualified as B
import Data.ByteString.Lazy.Char8 qualified as L
import Data.Functor ((<&>))
import Data.IORef
import Data.IntMap.Strict (IntMap)
import Data.IntMap.Strict qualified as IntMap
import Data.List (sort)
import Data.Map.Strict (Map)
import Data.Map.Strict qualified as Map
import Data.Maybe (catMaybes, fromMaybe, isJust, isNothing, mapMaybe)
import Data.Set qualified as Set
import Data.Time.Clock.POSIX (POSIXTime, getPOSIXTime)
import GHC.Foreign qualified as F
import GHC.Fingerprint (Fingerprint, fingerprintString, getFileHash)
import Once hiding (left)
import Once qualified
import System.Directory
import System.Environment (getEnvironment)
import System.FilePath
import System.IO.Error (isDoesNotExistError)
import System.IO.Unsafe (unsafePerformIO)
import System.IO (IOMode (ReadMode), withBinaryFile)
import GHC.IO.Encoding (getFileSystemEncoding)
import System.Posix.Directory (closeDirStream, openDirStream)
import System.Posix.Directory.Internals qualified as D
import System.Posix.Files (FileStatus)
import System.Posix.Files qualified as P
import System.Process (readProcessWithExitCode)
import System.Exit (ExitCode (..))
import Trace hiding (place)

-- | The state of a file in its folder, by its inode, size and times: if another
-- file is put in its place, or its text is changed, the mark is different.
type Mark = ByteString

data Books = Books
  -- | MADE/passed; the time and the version of this run
  { place, today :: FilePath
  -- | whether there is a working strace
  , works :: Bool
  -- | the paths that are ignored; the folders of PATH; this program
  , nothing' :: Path -> Bool, search :: [Path], tests' :: Path
  -- | with the time at which this text of the file was first read
  , hashes :: MVar (Map Path (Mark, ByteString, POSIXTime))
  , answers :: MVar (Map ByteString Int, IntMap Input)
  , records :: MVar (Map String Record)
  -- | what was deleted, with the commands that had left it
  , gone :: MVar (Map Path [String])
  , ran :: MVar [(String, String, Int)]
  -- | the commands that were skipped, each with a check whether its record
  -- still holds
  , left :: MVar [(String, IO (Maybe String))]
  -- | the commands that ran and looked for something that was deleted
  , doubts :: MVar [(String, String)]
  -- | a lock for examining files, one thread at a time: each has some files
  -- open
  , one :: MVar () }

-- | A command: its name, the file for its output, its words, the reason why it
-- has to run in any case, if there is one, and whether it cannot be traced,
-- since it starts strace itself.
data Turn = Turn { called, output :: String, said :: [String], anyway :: Maybe String, unseen :: Bool }

openBooks :: FilePath -> FilePath -> String -> IO Books
openBooks made tests stamp' = do
  let at' = made </> "passed"
  createDirectoryIfMissing True (at' </> "of"); vs <- getEnvironment; mapM_ (removePathForcibly . (at' </>)) ["traces", "ran"]; createDirectory (at' </> "traces")
  (code, _, _) <- (readProcessWithExitCode "strace" (flags (at' </> "traces/try") ++ ["true"]) "") `catch` \e -> pure (ExitFailure 1, "", show (e :: IOException))
  unless (code == ExitSuccess) (putStrLn "strace is missing or does not work here, so it is not known what a command reads: every command runs, even where nothing has changed")
  hs <- B.lines <$> old (at' </> "hashes"); as <- B.lines <$> old (at' </> "answers"); gs <- B.lines <$> old (at' </> "gone"); fs <- filter ((/= ".new") . takeExtension) <$> listDirectory (at' </> "of")
  let list = IntMap.fromList [(n, i) | l <- as, Just (n, r) <- [B.readInt l], Just i <- [readInput (B.drop 1 r)]]
      home' = fromMaybe "" (lookup "HOME" vs); home = if home' == "" then "" else home' </> ".claude/"; mine = map B.pack [made </> "passed", made </> "said", made </> "tests.lock"]
      -- what AnTT keeps about the modules that it has checked, which it uses
      -- for a module only if the hash of its text matches
      cache p = any (`elem` ["cache", "cache-shown"]) (maybe [] (B.split '/') (B.stripPrefix (B.pack made <> "/") p)) || home' /= "" && (B.pack home' <> "/.cache/antt") `B.isPrefixOf` p
      -- where Claude Code runs, it has a separate folder for each session on
      -- PATH
      harness = B.pack home
  rs <- forM fs $ \f -> (\s -> (,) f <$> readRecord (`IntMap.lookup` list) s) <$> B.readFile (at' </> "of" </> f)
  Books at' stamp' (code == ExitSuccess) (\p -> any (\m -> p == m || (m <> "/") `B.isPrefixOf` p) mine || cache p || home /= "" && harness `B.isPrefixOf` p)
    [B.pack (dropTrailingPathSeparator d) | d <- splitSearchPath (fromMaybe "" (lookup "PATH" vs)), isAbsolute d, not (home /= "" && harness `B.isPrefixOf` B.pack (d ++ "/"))] (B.pack tests)
    <$> newMVar (Map.fromList (mapMaybe hashed hs)) <*> newMVar (Map.fromList [(t, n) | (n, i) <- IntMap.toList list, Just t <- [inputText i]], list) <*> newMVar (Map.fromList (catMaybes rs))
    <*> newMVar (Map.fromListWith (++) [(p, [B.unpack (B.drop 1 n)]) | l <- gs, let (p, n) = B.break (== '\t') l]) <*> newMVar [] <*> newMVar [] <*> newMVar [] <*> newMVar ()
 where
  old f = doesFileExist f >>= \case True -> B.readFile f; False -> pure ""
  hashed l = case B.split '\t' l of [p, m, h, t] -> Just (p, (m, h, maybe 0 (fromIntegral . fst) (B.readInt t))); _ -> Nothing

flags :: FilePath -> [String]
flags f = ["-f", "-y", "-q", "--seccomp-bpf", "-e", "signal=none", "-e", "trace=" ++ concatMap (++ ",") (init traced) ++ last traced, "-o", f]

-- | Writes the hashes, what was deleted, and what ran and why; also the
-- answers, without those that no record uses any more.
closeBooks :: Books -> IO ()
closeBooks b = do
  used <- Set.fromList . mapMaybe inputText . concatMap reads' . Map.elems <$> readMVar (records b)
  modifyMVar_ (answers b) $ \(byText, list) -> do
    let kept = Map.restrictKeys byText used
    when (Map.size kept < Map.size byText) (whole (place b </> "answers") (B.unlines [B.pack (show n) <> "\t" <> t | (t, n) <- Map.toList kept])); pure (kept, list)
  writeGone b
  hs <- readMVar (hashes b); whole (place b </> "hashes") (B.unlines [B.intercalate "\t" [p, m, h, B.pack (show (ceiling t :: Int))] | (p, (m, h, t)) <- Map.toList hs, B.notElem '\n' p, B.notElem '\t' p])
  rs <- readMVar (ran b); whole (place b </> "ran") (B.concat (map ranText (sort rs)))

ranText :: (String, String, Int) -> ByteString
ranText (n, why, s) = B.pack (n ++ "\t" ++ show s ++ "\t" ++ why ++ "\n")

whole :: FilePath -> ByteString -> IO ()
whole f s = B.writeFile (f ++ ".new") s >> renameFile (f ++ ".new") f

-- ---- the current state of a file

mark' :: FileStatus -> Mark
mark' s = B.pack (unwords [show (P.fileID s), show (P.fileSize s), nano (P.modificationTimeHiRes s), nano (P.statusChangeTimeHiRes s)])
 where nano t = show (truncate (t * 1000000000) :: Integer)

status :: Path -> IO (Maybe FileStatus)
status p = either (\e -> const Nothing (e :: IOException)) Just <$> try (P.getFileStatus (path' p))

path' :: Path -> FilePath
path' p = if B.all (< '\x80') p then B.unpack p else unsafePerformIO (B.useAsCStringLen p (F.peekCStringLen (unsafePerformIO getFileSystemEncoding)))

-- | The inverse: a name need not be valid in any encoding.
bytes :: FilePath -> Path
bytes f = if all (< '\x80') f then B.pack f else unsafePerformIO (F.withCStringLen (unsafePerformIO getFileSystemEncoding) f B.packCStringLen)

short :: Fingerprint -> ByteString
short = B.pack . show

-- | The current answer to a question.
now :: Books -> Ask -> IO ByteString
now b (Ask k p0 xs) = case k of
  Found -> firstOf [d <> "/" <> p | d <- search b]
  Target -> try (P.readSymbolicLink (path' p)) >>= either (\e -> const (is p) (e :: IOException)) (\l -> (\end -> "l " <> bytes l <> " " <> bytes end) <$> canonicalizePath (path' p))
  Place -> is p >>= \a -> if a == "d" then bytes <$> canonicalizePath (path' p) else pure a
  Names -> try (listed' p) >>= either (\e -> const (is p) (e :: IOException)) (\ns -> pure ("n " <> short (fingerprintString (show (sort [n | n <- ns, snd n `Set.notMember` Set.fromList xs])))))
  There -> is p
  Content -> status p >>= maybe (is p) (\s -> if P.isRegularFile s then (kind s <>) . maybe " unreadable" (" " <>) <$> hash b p s else pure (kind s))
 where
  p = if p0 == "$TESTS" then tests' b else p0
  -- a link that leads nowhere is not absent, but everything asked through it
  -- is; a link in a circle, or to a place without access, gives other errors
  is q = try (P.getFileStatus (path' q)) >>= either (\e -> either (\e' -> const "-" (e' :: IOException)) (const (if isDoesNotExistError e then "b" else "e")) <$> try (P.getSymbolicLinkStatus (path' q))) (pure . kind)
  kind s | P.isDirectory s = "d" :: ByteString
         | P.isRegularFile s = if executable s then "x" else "f"
         | otherwise = "o"
  executable s = P.isRegularFile s && P.fileMode s `P.intersectFileModes` P.ownerExecuteMode /= 0
  firstOf [] = pure "-"
  firstOf (q : qs) = status q >>= \case Just s | executable s -> maybe "x" ("x " <>) <$> hash b q s; _ -> firstOf qs

-- | The names in a folder, each with its kind as given in the folder, so
-- without a further system call for each.
listed' :: Path -> IO [(Char, ByteString)]
listed' p = bracket (openDirStream (path' p)) closeDirStream (go [])
 where
  go ns d = D.readDirStreamWith (\e -> (,) <$> (kind <$> D.dirEntType e) <*> (D.dirEntName e >>= B.packCString)) d >>= \case
    Nothing -> pure ns
    Just (_, n) | n `elem` [".", ".."] -> go ns d
    Just n -> go (n : ns) d
  kind t | D.isDirectoryType t = 'd' | D.isSymbolicLinkType t = 'l' | D.isUnknownType t = '?' | otherwise = 'f'

-- | The hash of a file, which is read only if its mark is not the one from when
-- it was last read. A hash is not kept if the file was written shortly before
-- it was read, since the file may be written again with the same time.
hash :: Books -> Path -> FileStatus -> IO (Maybe ByteString)
hash b p s = Map.lookup p <$> readMVar (hashes b) >>= \case
  Just (m, h, _) | m == mark' s -> pure (Just h)
  _ -> do
    t <- getPOSIXTime
    try (getFileHash (path' p)) >>= \case
      Left e -> const (pure Nothing) (e :: IOException)
      Right h -> do
        after' <- status p
        when (fmap mark' after' == Just (mark' s) && P.statusChangeTimeHiRes s < t - 0.1) (modifyMVar_ (hashes b) (pure . Map.insertWith (\(m', h', t') (_, h0, t0) -> (m', h', if h' == h0 then t0 else t')) (B.copy p) (mark' s, short h, t)))
        pure (Just (short h))

-- ---- a turn

-- | Runs a command or skips it, and returns the verdict and, if the command was
-- skipped, when it ran.
--
-- The first function starts the command, with the given words in front of its
-- own, and performs the given action just before that, once the command has a
-- CPU. The second reads the verdict from the output, given what was wrong with
-- the end. The third says why the command has to run again in spite of that
-- verdict, given when it ran, if it has to.
turn :: Books -> Turn -> ([String] -> IO () -> IO (Maybe String, Int)) -> (Maybe String -> IO a) -> (String -> a -> Maybe String) -> IO (a, Maybe String)
turn b t0 start judge fault = getCurrentDirectory >>= \at' -> turn' b t0 { said = at' : said t0 } start judge fault

turn' :: Books -> Turn -> ([String] -> IO () -> IO (Maybe String, Int)) -> (Maybe String -> IO a) -> (String -> a -> Maybe String) -> IO (a, Maybe String)
turn' b t start judge fault = do
  -- some of them may be passwords
  vs <- map (fmap (show . fingerprintString)) . heeded <$> getEnvironment
  r <- Map.lookup (fileOf (called t)) <$> readMVar (records b)
  let holds x = withMVar (one b) (\_ -> readMVar (gone b) >>= \gs -> stands (now b) (within (Map.keysSet gs)) (said t) vs x)
  why <- if not (works b) then pure (Just "there is no strace") else if unseen t then pure (Just "it cannot be traced") else case (anyway t, r) of
    (Just w, _) -> pure (Just w)
    (_, Nothing) -> pure (Just "it has no record")
    (_, Just x) -> holds x
  case (why, r) of
    (Nothing, Just x) -> do
      a <- judge (ended x)
      case fault (stamp x) a of
        Just w -> run' vs r w
        Nothing -> (a, Just (stamp x)) <$ modifyMVar_ (left b) (pure . ((called t, holds x) :))
    _ -> run' vs r (fromMaybe "" why)
 where
  watched = works b && not (unseen t)
  trace' = place b </> "traces" </> fileOf (called t)
  run' vs r why = do
    -- if this run is interrupted, no record says that the command had passed
    forM_ r (keep b (called t) . unsure)
    here <- B.pack <$> getCurrentDirectory; from <- newIORef (0, Map.empty)
    (end, took') <- start (if watched then "strace" : flags trace' ++ ["--"] else []) (((,) <$> tick (trace' ++ ".clock") <*> readMVar (gone b)) >>= writeIORef from)
    (begun, gs) <- readIORef from
    a <- judge end
    -- at once, for anyone who is waiting for a long run
    modifyMVar_ (ran b) (\rs -> ((called t, why, took') : rs) <$ B.appendFile (place b </> "ran") (ranText (called t, why, took')))
    when watched $ withMVar (one b) $ \_ -> do
      let ls = map L.toStrict . L.lines <$> L.readFile trace'
      s <- seen here <$> ls <*> ls
      noted begun vs r took' s gs end (fault (today b) a) `catch` \e -> why' (show (e :: IOException))
    removePathForcibly trace'; pure (a, Nothing)
  noted begun vs r took' s gs end bad = do
    let me = tests' b; out' = Ask Content (B.pack (output t)) []
    k <- recorded (now b) (\d -> either (\e -> const [] (e :: IOException)) (map snd) <$> try (listed' d)) (files b) (nothing' b) (search b) (maybe [] roots r) s
    let others = [(if path q == me then q { path = "$TESTS" } else q, f) | (q, f) <- outside k]; rs = roots' k
    -- a `..` after a link that was there before leads to another place than
    -- "Trace" assumed
    astray <- filterM (\p -> (`notElem` [p, "-"]) <$> now b (Ask Place p [])) [p | (p, a) <- Map.toList (looked s) ++ Map.toList (later s), hop a]
    -- the kernel starts the program named in the first line of a script, and
    -- the dynamic loader, and strace does not report these
    more <- filter (`notElem` map fst others) . Set.toList . Set.fromList . concat <$> mapM (interpreter . path) ([q | (q@(Ask Content _ _), _) <- others] ++ [q | q@(Ask Content _ _) <- Once.left k])
    -- what other commands had left and what was deleted: if this command looked
    -- for that, its verdict is not valid, and those others run again
    let mine' g = maybe False (called t `elem`) (Map.lookup g gs)
        missed = [(g, ns) | (g, ns) <- Map.toList gs, not (mine' g), any (\(q, f) -> touches g q && (how q == Names || False `elem` f)) others]
    is <- if isJust bad || not (null missed) then pure (Left (maybe "" ("its verdict: " ++) bad)) else case away s ++ astray of
      [] -> either (Left . ("it is not known what it has read: " ++) . B.unpack . path) Right <$> inputs (then' b begun (Set.fromList (map folderOf (Map.keys (own s))))) (others ++ [(q, []) | q <- Ask Content "/lib64/ld-linux-x86-64.so.2" [] : more])
      p : _ -> pure (Left ("it is not known what it has read: " ++ B.unpack p))
    -- if a file is on the way to a path that is absent, the file exists, and
    -- the command may have left it; what the command had removed and someone
    -- has put there again is not what it was
    absent' <- forM (taken k) $ \p -> lacking (\x -> now b (Ask There x [])) p >>= \p' -> now b (Ask There p' []) <&> \a -> Input (Ask There p' []) (if p' == p || a == "d" then "-" else a)
    out <- Input out' <$> now b out'  -- its verdict is read from there again
    let new = Record (today b) took' end (said t) vs [out] [] (filter (B.notElem '\n') rs); all' = [Input q "" | (q, _) <- others]
        doubtful = unsure new { reads' = [i | i <- nub' (out : all' ++ (if isJust end then maybe [] reads' r else [])), isJust (inputText i)] }
    case is of
      -- so that the next run has their hashes: only these can show that a file
      -- is unchanged if another link to it was made
      Left w -> keep b (called t) doubtful >> unless (w == "") (why' w >> mapM_ (now b . fst) others)
      Right xs -> do
        x <- mapM (\q -> Input q <$> now b q) (Once.left k)
        fine <- keep b (called t) new { reads' = out : xs ++ nub' absent', mine = x }
        unless fine (keep b (called t) doubtful >> why' "a name with a tab or a newline in it")
    -- what the command has left does not count as deleted any more; a command
    -- that looked for it before that has found it absent
    modifyMVar_ (gone b) (pure . Map.filterWithKey (\_ ns -> called t `notElem` ns))
    forM_ (take 1 missed) $ \(g, ns) -> evaluate (length ns) >> modifyMVar_ (doubts b) (pure . ((called t, "it looked for " ++ B.unpack g ++ ", which was deleted once " ++ unwords ns ++ " had passed; that test runs again whenever it is requested, and this one after it") :))
    forM_ (concatMap snd missed) $ \n -> readMVar (records b) >>= mapM_ (keep b n . unsure) . Map.lookup (fileOf n)
  why' w = evaluate (length w) >> modifyMVar_ (ran b) (pure . map (\(n, y, s) -> (n, if n == called t then y ++ "; NO RECORD: " ++ w else y, s)))
  nub' = Set.toList . Set.fromList

fileOf :: String -> FilePath
fileOf = map (\c -> if c == '/' then '_' else c)

-- | Replaces the last record by this one, unless a name in it cannot be
-- written.
keep :: Books -> String -> Record -> IO Bool
keep b n r = number b (reads' r) >>= \of' -> case of' >>= (`recordText` r) of
  Nothing -> pure False
  Just s -> do
    whole (place b </> "of" </> fileOf n) s; (_, list) <- readMVar (answers b)
    -- in the form in which it is read again from there: the paths of the given
    -- record are slices of the output of strace, which they would keep in
    -- memory
    True <$ forM_ (readRecord (`IntMap.lookup` list) s) (\r' -> modifyMVar_ (records b) (\m -> pure $! Map.insert (fileOf n) r' m))

-- | The files and links at a path or below it.
files :: Books -> Path -> IO [Ask]
files b p | nothing' b p || "/__pycache__" `B.isInfixOf` p = pure []
          | otherwise = try (P.getSymbolicLinkStatus (path' p)) >>= \case
  Left e -> const (pure []) (e :: IOException)
  Right s | P.isSymbolicLink s -> pure [Ask Target p []]
          | P.isDirectory s -> listDirectory (path' p) >>= fmap concat . mapM (\n -> files b (p <> "/" <> bytes n))
          | P.isRegularFile s -> pure [Ask Content p []]
          | otherwise -> pure []

-- | The program named in the first line of a script.
interpreter :: Path -> IO [Ask]
interpreter p = status p >>= \case
  Just s | P.isRegularFile s, P.fileMode s `P.intersectFileModes` P.ownerExecuteMode /= 0 -> try (withBinaryFile (path' p) ReadMode (`B.hGet` 256)) <&> \case
    Right l | Just r <- B.stripPrefix "#!" l, i : _ <- B.words (B.takeWhile (/= '\n') r) -> [Ask Content i []]
    Left e -> const [] (e :: IOException)
    _ -> []
  _ -> pure []

-- | The commands whose verdict is not valid any more once all have ended:
-- those that were skipped and for which something has changed since, through
-- another command or otherwise, and those that looked for something that was
-- deleted. The next run runs them.
outdated :: Books -> IO [(String, String)]
outdated b = do
  ls <- readMVar (left b) >>= mapM (\(n, holds) -> (,) n <$> holds); ds <- readMVar (doubts b)
  pure ([(n, "it was left out, and since then " ++ w ++ "; the same command will now run it") | (n, Just w) <- ls] ++ ds)

-- | Deletes the paths under MADE that match the given patterns, where a `*`
-- stands for one name or a part of it. A path is deleted if all its files
-- were left by commands that passed and if no other command has accessed it,
-- according to the records. Returns the number of deleted paths and of their
-- bytes, and for each other path the reason why it stays.
clear :: Books -> [String] -> IO (Int, Integer, [(FilePath, String)])
clear b patterns = do
  rs <- readMVar (records b); gs <- Set.toList . Set.fromList . concat <$> mapM (expand (B.pack (takeDirectory (place b))) . B.split '/' . B.pack) patterns
  let makers = Map.fromListWith Set.union [(p, Set.singleton n) | (n, r) <- Map.toList rs, p <- roots r]
      readers = Map.fromListWith Set.union [(p, Set.singleton (n, how q == Names)) | (n, r) <- Map.toList rs, q <- map ask (reads' r) ++ [q | q@(Ask Names _ _) <- map ask (mine r)], let p = path q, B.pack (takeDirectory (place b)) `B.isPrefixOf` p]
      under m g = Map.takeWhileAntitone ((g <> "/") `B.isPrefixOf`) (Map.dropWhileAntitone (<= g <> "/") m)
      stays g = do
        fs <- map path <$> files b g
        let ms = Set.unions (map snd (Map.toList (under makers g)) ++ [Map.findWithDefault Set.empty p makers | p <- g : above g])
            others = [n | (n, _) <- concatMap Set.toList (Map.findWithDefault Set.empty g readers : Map.elems (under readers g)) ++ [x | x@(_, True) <- maybe [] Set.toList (Map.lookup (B.pack (takeDirectory (path' g))) readers)], n `Set.notMember` ms]
            -- files that someone has put there or changed since are not what
            -- these commands have left
            theirs = Map.fromListWith (++) [(path (ask i), [i]) | n <- Set.toList ms, Just r <- [Map.lookup n rs], i <- mine r]
        strange <- filterM (\f -> and <$> mapM (\i -> (/= answer i) <$> now b (ask i)) (Map.findWithDefault [] f theirs)) fs
        pure (if | n : _ <- [n | n <- Set.toList ms, not (maybe False certain (Map.lookup n rs))] -> Left (n ++ " did not pass")
                 | n : _ <- others -> Left (n ++ " has used it")
                 | f : _ <- strange -> Left ("no command has left " ++ path' f ++ " in its current form")
                 | Set.null ms -> Left "no command has left it"
                 | otherwise -> Right (Set.toList ms, fs))
  found <- mapM (\g -> (,) g <$> stays g) gs
  -- first the list, so that a run that is interrupted here has not deleted
  -- anything that is not on record
  modifyMVar_ (gone b) (pure . Map.union (Map.fromList [(g, ns) | (g, Right (ns, _)) <- found])); writeGone b
  -- a folder that the command has listed itself has one name less now, and that
  -- does not count as a change
  let parents = Set.fromList [B.pack (takeDirectory (path' g)) | (g, Right _) <- found]
  lists <- forM [(n, r) | (n, r) <- Map.toList rs, any (\i -> how (ask i) == Names && path (ask i) `Set.member` parents) (mine r)] $ \(n, r) -> (,,) n r <$> mapM (\i -> if how (ask i) == Names then (== answer i) <$> now b (ask i) else pure False) (mine r)
  sizes <- forM [(g, fs) | (g, Right (_, fs)) <- found] $ \(g, fs) -> (sum <$> mapM (fmap (maybe 0 (toInteger . P.fileSize)) . status) fs) <* removePathForcibly (path' g)
  forM_ lists $ \(n, r, same) -> forM (zip same (mine r)) (\(s, i) -> if s then Input (ask i) <$> now b (ask i) else pure i) >>= \ms -> keep b n r { mine = ms }
  pure (length sizes, sum sizes, [(path' g, w) | (g, Left w) <- found])
 where
  above p = case B.dropWhileEnd (== '/') (fst (B.breakEnd (== '/') p)) of "" -> []; d -> d : above d
  expand d [] = pure [d]
  expand d (c : cs) | B.elem '*' c = try (listDirectory (path' d)) >>= either (\e -> const (pure []) (e :: IOException)) (fmap concat . mapM (\n -> expand (d <> "/" <> n) cs) . filter (like c) . map bytes)
                    | otherwise = isJust <$> status (d <> "/" <> c) >>= \there' -> if there' then expand (d <> "/" <> c) cs else pure []
  like c n = case B.break (== '*') c of
    (a, r) | B.null r -> a == n
           | otherwise -> maybe False (\m -> any (like (B.drop 1 r)) (B.tails m)) (B.stripPrefix a n)

writeGone :: Books -> IO ()
writeGone b = readMVar (gone b) >>= \gs -> whole (place b </> "gone") (B.unlines [g <> "\t" <> B.pack n | (g, ns) <- Map.toList gs, n <- ns])

-- | What a command has found, judging by what is there after it has ended,
-- unless something was written there since it began and not by the
-- command. The set has the folders in which the command has written.
-- Three cases are not detected: a file that was different for a while and is
-- now the same as before; a file with old times that came with its folder, if
-- the folder got this name in the meantime; and a file that the command had
-- written itself, if another command overwrote it before the first one read it.
then' :: Books -> POSIXTime -> Set.Set Path -> Ask -> [Bool] -> IO (Maybe Input)
then' b begun wrote' q@(Ask k p xs) told = if k == Found then Just . Input q <$> now b q else case told of
  [False] -> absent'
  _ : _ : _ -> pure Nothing
  _ -> do
    known <- Map.lookup p <$> readMVar (hashes b); a <- now b q; s <- status p'; turned <- either (\e -> const False (e :: IOException)) (\l -> P.isSymbolicLink l && not (before l)) <$> try (P.getSymbolicLinkStatus (path' p'))
    -- a name that appeared while the command ran, and not through it; one that
    -- disappeared is not detected
    came <- if k /= Names || maybe True before s then pure False else either (\e -> const True (e :: IOException)) or <$> try (listed' p >>= mapM (\n -> let q' = p <> "/" <> n in P.getSymbolicLinkStatus (path' q') >>= \x -> if before x then pure False else if P.isDirectory x && q' `Set.member` wrote' then not <$> older q' else pure True) . filter (`notElem` xs) . map snd)
    -- a folder at a path where a call that needed a folder had found none:
    -- there was a file, or nothing
    new <- if k == There && null told && a == "d" then not <$> older p' else pure False
    let old = maybe False before s
        same = case known of Just (_, h, t) -> t < begun && B.isSuffixOf h a; _ -> False
    if a == "-" && null told then absent' else pure (if turned || came || new || a `elem` ["-", "b", "e"] || not (k `elem` [There, Target, Place] || a == "d" || old || k == Content && same || k == Names && length xs > 1) then Nothing else Just (Input q a))
 where
  p' = if p == "$TESTS" then tests' b else p; before x = max (P.statusChangeTimeHiRes x) (P.modificationTimeHiRes x) < begun
  -- whether a folder was made before the command began, even if something was
  -- written in it since: the file system records that time too, or gives 0
  older x = either (\e -> const False (e :: IOException)) ((\t -> t > 0 && t < begun) . P.creationTimeHiResX) <$> try (P.getExtendedFileStatus Nothing (path' x) mempty P.StatxBtime)
  absent' = lacking (\x -> now b (Ask There x [])) p >>= \p' -> now b (Ask There p' []) <&> \a -> if a `elem` ["-", "b"] || p' /= p && a `notElem` ["d", "e"] then Just (Input (Ask There p' []) a) else Nothing

folderOf :: Path -> Path
folderOf p = let d = B.dropWhileEnd (== '/') (fst (B.breakEnd (== '/') p)) in if d == "" then "/" else d

-- | A time later than the times of everything written before, by the clock of
-- the file system.
tick :: FilePath -> IO POSIXTime
tick f = at' >>= \t -> let later' = at' >>= \t' -> if t' > t then pure t' else threadDelay 500 >> later' in later' <* removePathForcibly f
 where at' = B.writeFile f "x" >> P.modificationTimeHiRes <$> P.getFileStatus f

number :: Books -> [Input] -> IO (Maybe (Input -> Int))
number b is = case mapM (\i -> (,) i <$> inputText i) is of
  Nothing -> pure Nothing
  Just ts -> modifyMVar (answers b) $ \(byText, list) -> do
    let new = zip (Map.toList (Map.fromList [(t, i) | (i, t) <- ts, Map.notMember t byText])) [maybe 0 ((+ 1) . fst) (IntMap.lookupMax list) ..]
        byText' = foldr (\((t, _), n) -> Map.insert t n) byText new
    unless (null new) (B.appendFile (place b </> "answers") (B.unlines [B.pack (show n) <> "\t" <> t | ((t, _), n) <- new]))
    pure ((byText', foldr (\((t, i), n) -> IntMap.insert n (fromMaybe i (readInput t))) list new), Just (\i -> byText' Map.! fromMaybe "" (inputText i)))
