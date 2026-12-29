{-# LANGUAGE MultiWayIf, OverloadedStrings #-}
-- | What a command accessed before it wrote there itself, by the calls that
-- strace has recorded: the contents of files, the names in folders, and what
-- was not there. Pure; "Main" runs strace, and "Once" makes the record from
-- this.
--
-- strace records the calls in 'traced', with @-f -y -q@ and without signals. A
-- line is @PID NAME(ARGUMENTS) = RESULT@, split into two halves if another
-- process comes between them; the path of an open file comes after its
-- number. Reading and writing through a file that is already open is not
-- recorded as a call: the opening counts, for both.
module Trace (Path, Asked (..), Trail (..), Place (..), seen, traced, lister, isOwn) where

import Data.Bits (shiftL, (.|.))
import Data.ByteString (ByteString)
import Data.ByteString.Char8 qualified as B
import Data.ByteString.Unsafe qualified as B
import Data.Char (isDigit, isOctDigit)
import Data.IntMap.Strict (IntMap)
import Data.IntMap.Strict qualified as IntMap
import Data.Map.Strict (Map)
import Data.Map.Strict qualified as Map
import Data.Maybe (fromMaybe, isJust)
import Data.Set (Set)
import Data.Set qualified as Set
import Data.Word (Word8)

-- | An absolute path, without @.@ or @..@, and without a slash at the end.
type Path = ByteString

-- | What was asked about a path, and what was found: there or absent. If both,
-- something else has written there meanwhile; if neither, no call has shown
-- it. @place@: where a folder really is, if a link leads to it. @hop@: a @..@
-- comes after it. @through@: for a link, the question was about what is at
-- its end.
data Asked = Asked { content, names, target, place, there, absent, hop, through :: !Bool } deriving (Eq, Show)

instance Semigroup Asked where Asked a b c d e f g h <> Asked a' b' c' d' e' f' g' h' = Asked (a || a') (b || b') (c || c') (d || d') (e || e') (f || f') (g || g') (h || h')
instance Monoid Asked where mempty = Asked False False False False False False False False

-- | What the command itself has left at a path: a file; a folder that it made,
-- so that everything below it belongs to the command; a link; or nothing,
-- where it has removed something.
data Place = File | Folder | Link !ByteString | Gone deriving (Eq, Show)

-- | @looked@: what was accessed before the command wrote there. @later@: the
-- same for those paths where it wrote later. @own@: its own paths. @away@: a
-- file or a folder that was there before and has another name now, for which
-- it is not known any more what was read. @listed@: folders that it has made
-- and then listed. @lacked@: what it has looked for in these and not found.
data Trail = Trail { looked, later :: Map Path Asked, own :: Map Path Place, away, listed, lacked :: [Path] } deriving Show

-- | The calls that name files, and those that start a process or change its
-- folder.
traced :: [String]
traced = words "open openat openat2 creat stat lstat newfstatat statx access faccessat faccessat2 readlink readlinkat execve execveat chdir fchdir mkdir mkdirat rmdir unlink unlinkat rename renameat renameat2 link linkat symlink symlinkat truncate getdents64 clone clone3 fork vfork"

-- | Programs that check whether something is there and print its name, not its
-- contents: @find -L@ checks this for every file in a folder. No script of
-- the kit makes them print a size or a time.
lister :: ByteString -> Bool
lister = (`elem` ["find", "ls"])

-- | The paths that the command has written, as a tree, which is traversed once
-- for each call.
data Tree = Tree !(Maybe Place) !(Map ByteString Tree)

leaf :: Tree
leaf = Tree Nothing Map.empty

put :: Place -> [ByteString] -> Tree -> Tree
put p [] (Tree _ below) = Tree (Just p) (case p of Folder -> Map.empty; Gone -> Map.empty; _ -> below)
put p (c : cs) (Tree q below) = Tree q (Map.insert c (put p cs (Map.findWithDefault leaf c below)) below)

-- | The path that results from following the links that the command has made,
-- with or without the last one, and what the command has left there itself:
-- in a folder that it made, this is 'Gone' where the tree has nothing.
follow :: Bool -> Tree -> Path -> (Path, Maybe Place)
follow last' top = go (40 :: Int)
 where
  go n path = walk [] Nothing top (parts path)
   where
    walk done own' (Tree p _) [] = (join' done, case p of Just q -> Just q; Nothing -> own')
    walk done own' t (c : cs) | c == "." = walk done own' t cs
                              | c == ".." = go n (B.intercalate "/" ("" : reverse (drop 1 done) ++ cs))
    walk done own' (Tree p below) (c : cs) =
      let inside = case p of Just Folder -> Just Gone; Just Gone -> Just Gone; _ -> own' in case Map.lookup c below of
        Nothing | ".." `elem` cs -> walk (c : done) inside leaf cs
                | otherwise -> (B.intercalate "/" ("" : reverse done ++ c : filter (/= ".") cs), inside)
        Just (Tree (Just (Link to)) _) | n > 0, last' || not (null cs) -> go (n - 1) (beside (join' done) to </> B.intercalate "/" cs)
        Just t -> walk (c : done) inside t cs
  join' done = if null done then "/" else B.intercalate "/" ("" : reverse done)

parts :: Path -> [ByteString]
parts = filter (not . B.null) . B.split '/'

(</>) :: Path -> ByteString -> Path
a </> b | b == "" = a
        | otherwise = if a == "/" then "/" <> b else a <> "/" <> b

-- | A name resolved from a folder.
beside :: Path -> ByteString -> Path
beside d f = if B.isPrefixOf "/" f then f else d </> f

-- | The folders in a name that come before a @..@: if one of them was a link
-- before the command began, the @..@ leads to another place than assumed
-- here.
hops :: Path -> [Path]
hops p = [B.intercalate "/" ("" : take n cs) | "/.." `B.isInfixOf` p, let cs = parts p, (n, "..") <- zip [0 ..] cs]

data Process = Process { at :: !Int, program :: !ByteString }  -- ^ the number of the cell that has its folder, which threads share

data State = State { processes :: !(IntMap Process), folders :: !(IntMap Path), halves :: !(IntMap ByteString), tree :: !Tree, found :: !(Map Path Asked), wrote :: !(Map Path Place), moved :: ![Path], lists, lacks :: !(Set Path), cell :: !Int }

-- | The result for the lines that strace has recorded, from the folder in which
-- the command began. The lines are passed twice, so that they need not all be
-- kept in memory: there can be a thousand million characters.
seen :: Path -> [ByteString] -> [ByteString] -> Trail
seen begin first again = Trail (Map.filterWithKey (\p _ -> not (mine p)) (found end)) (Map.filterWithKey (\p _ -> mine p) (found end)) (wrote end) (moved end) (Set.toList (lists end)) (Set.toList (lacks end))
 where
  parents = IntMap.fromList [(c, p) | l <- first, Just (p, r) <- [number l], any (`B.isPrefixOf` r) ["clone", "fork", "vfork", "<... clone", "<... fork", "<... vfork"], Just (c, "") <- [B.readInt (B.takeWhileEnd isDigit r)]]
  end = foldl' (line parents) (State IntMap.empty (IntMap.singleton 0 begin) IntMap.empty leaf Map.empty Map.empty [] Set.empty Set.empty 1) again
  mine p = isOwn (snd (follow False (tree end) p))

isOwn :: Maybe Place -> Bool
isOwn = isJust

number :: ByteString -> Maybe (Int, ByteString)
number l = B.readInt l >>= \(n, r) -> Just (n, B.dropWhile (== ' ') r)

line :: IntMap Int -> State -> ByteString -> State
line parents s0 l = case number l of
  Nothing -> s0
  Just (pid, r)
    | "+++" `B.isPrefixOf` r -> s { processes = IntMap.delete pid (processes s), halves = IntMap.delete pid (halves s) }
    | Just half <- B.stripSuffix "<unfinished ...>" r -> s { halves = IntMap.insert pid half (halves s) }
    | "<... " `B.isPrefixOf` r -> case IntMap.lookup pid (halves s) of
        Just half -> whole pid (half <> B.drop 8 (snd (B.breakSubstring "resumed>" r))) s { halves = IntMap.delete pid (halves s) }
        Nothing -> s
    | otherwise -> whole pid r s
   where s = born parents pid s0

-- | A process that appears for the first time is in the folder of the one that
-- started it, which is waiting for this call to return or has just returned
-- from it.
born :: IntMap Int -> Int -> State -> State
born parents pid s
  | IntMap.member pid (processes s) = s
  | Just p <- IntMap.lookup pid parents, Just q <- IntMap.lookup p (processes s) = child pid q (maybe False ("CLONE_FS" `B.isInfixOf`) (IntMap.lookup p (halves s))) s
  | otherwise = s { processes = IntMap.insert pid (Process 0 "") (processes s) }

child :: Int -> Process -> Bool -> State -> State
child pid q together s
  | together = s { processes = IntMap.insert pid q (processes s) }
  | otherwise = s { processes = IntMap.insert pid q { at = cell s } (processes s), folders = IntMap.insert (cell s) (folders s IntMap.! at q) (folders s), cell = cell s + 1 }

whole :: Int -> ByteString -> State -> State
whole pid l s = case name of
  "openat" | d : f : how : _ <- args -> open how (path d f)
  "open" | f : how : _ <- args -> open how (path "" f)
  "openat2" | d : f : how : _ <- args -> open how (path d f)
  "creat" | f : _ <- args -> open "O_WRONLY|O_CREAT|O_TRUNC" (path "" f)
  "newfstatat" | d : f : _ <- args -> (if any ("AT_SYMLINK_NOFOLLOW" `B.isInfixOf`) args then lstat else stat) (path d f)
  "statx" | d : f : _ <- args -> (if any ("AT_SYMLINK_NOFOLLOW" `B.isInfixOf`) args then lstat else stat) (path d f)
  "stat" | f : _ <- args -> stat (path "" f)
  "lstat" | f : _ <- args -> lstat (path "" f)
  "access" | f : _ <- args -> is (path "" f)
  "faccessat" | d : f : _ <- args -> is (path d f)
  "faccessat2" | d : f : _ <- args -> is (path d f)
  "readlink" | f : _ <- args -> link (path "" f)
  "readlinkat" | d : f : _ <- args -> link (path d f)
  "execve" | f : _ <- args -> exec (path "" f)
  "execveat" | d : f : _ <- args -> exec (path d f)
  "chdir" | f : _ <- args -> with (path "" f) (\p -> if good then goto p (note there' { place = True } p here) else failed True p)
  "fchdir" | d : _ <- args, good, Just p <- behind d -> goto p here
  -- what is removed is not an input
  "getdents64" | d : _ <- args, good, Just p <- behind d, program me /= "rm" -> note mempty { names = True, there = True } p here
  "mkdir" | f : _ <- args -> mkdir (path "" f)
  "mkdirat" | d : f : _ <- args -> mkdir (path d f)
  "rmdir" | f : _ <- args -> remove (path "" f)
  "unlink" | f : _ <- args -> remove (path "" f)
  "unlinkat" | d : f : _ <- args -> remove (path d f)
  "rename" | f : g : _ <- args -> rename (path "" f) (path "" g)
  "renameat" | d : f : e : g : _ <- args -> rename (path d f) (path e g)
  "renameat2" | d : f : e : g : _ <- args -> rename (path d f) (path e g)
  "link" | f : g : _ <- args -> second (path "" f) (path "" g)
  "linkat" | d : f : e : g : _ <- args -> second (path d f) (path e g)
  "symlink" | t : g : _ <- args -> symlink t (path "" g)
  "symlinkat" | t : e : g : _ <- args -> symlink t (path e g)
  "truncate" | f : _ <- args, good -> with (path "" f) (\p -> write File p here)
  "clone" -> begun
  "clone3" -> begun
  "fork" -> begun
  "vfork" -> begun
  _ -> here
 where
  (name, rest) = B.break (== '(') l; (args, after) = arguments (B.drop 1 rest); result = B.dropWhile (`elem` (" =" :: String)) after
  good = not ("-1" `B.isPrefixOf` result) && not ("?" `B.isPrefixOf` result); missing = any (`B.isPrefixOf` result) ["-1 ENOENT", "-1 ENOTDIR"]
  -- a call that needs a folder gives the same error for a file at that path as
  -- for a name below a file
  lacks' folder p = missing && not ("-1 ENOTDIR" `B.isPrefixOf` result && (folder || any (`B.isSuffixOf` p) ["/", "/."]))
  me = processes s IntMap.! pid; there' = mempty { there = True }; absent' = mempty { absent = True }
  -- the folder of the process, which strace prints at every call that is
  -- relative to it
  here = case [d | a : _ <- [args], "AT_FDCWD<" `B.isPrefixOf` a, Just d <- [behind a]] of d : _ | d /= folders s IntMap.! at me -> goto d s; _ -> s
  goto p t = t { folders = IntMap.insert (at me) (fst (follow True (tree t) p)) (folders t) }
  path d f = case text' f of
    Just "" -> Nothing  -- the open file itself
    Just x | "/" `B.isPrefixOf` x -> Just x
           | d == "" || d == "AT_FDCWD" -> Just (beside (folders here IntMap.! at me) x)
           | otherwise -> (`beside` x) <$> behind d
    Nothing -> Nothing
  with p f = maybe here f p
  note = noted True
  noted last0 a p t = foldr (\h -> one mempty { hop = True, place = True } (follow False (tree t) h)) (one (if null hs then a { through = last' } else a { absent = False, through = last' }) (follow last' (tree t) p) t) hs
   -- with a slash after it a link is followed
   where { hs = hops p; last' = last0 || any (`B.isSuffixOf` p) ["/", "/."] }
  one a (q, o) t = if aside q then t else if isOwn o then t { lists = if names a then Set.insert q (lists t) else lists t, lacks = if absent a then Set.insert q (lacks t) else lacks t } else t { found = Map.insertWith (<>) q a (found t) }
  -- a write that succeeds shows that the folder is there, and something about
  -- what was in this place before
  write k p t0 = let { q' = fst (follow (k == File) (tree t0) p); asked = noted False mempty { target = True }; t = foldr (\x -> note there' { place = True } (up x)) (asked p (asked q' t0)) [p, q'] } in  -- a write through a link goes to its file, and everything else is done to the link
    if aside q' then t else t { tree = put k (parts q') (tree t), wrote = Map.insert q' k (wrote t) }
  -- the folder that something is in; a @..@ in the path of this folder is kept,
  -- since it shows where the folder was
  up x = let { y = B.dropWhileEnd (== '/') x; d = B.dropWhileEnd (== '/') (fst (B.breakEnd (== '/') y)) } in if d == "" then "/" else d
  open how = \case
    Nothing -> here
    Just p | has "O_WRONLY" || has "O_RDWR" || has "O_CREAT" || has "O_TRUNC" -> if
               | good -> let read' = if has "O_RDWR" && not (has "O_TRUNC") && not (has "O_EXCL") then note mempty { content = True } p else id in maybe id (write File) real (write File p (read' here))
               | has "O_CREAT" -> new p
               | otherwise -> failed False p
           | good -> let { a = if has "O_DIRECTORY" || has "O_PATH" then there' else there' { content = True }; (_, o) = follow False (tree here) p } in case real of
               -- a link that was there before leads to it
               Just r | isOwn (snd (follow False (tree here) r)) -> noted False mempty { target = True } p (note mempty { place = True } (up p) (note mempty p here))
                      -- through a path that the command made to a file that it
                      -- did not make
                      | isOwn o || not (null (hops p)) -> note a r (noted False mempty { target = True } p (note mempty p here))
                      | r /= fst (follow True (tree here) p), has "O_DIRECTORY" -> note a { place = True } p here
               _ -> note a p here
           | has "O_NOFOLLOW" -> noted False (if lacks' (has "O_DIRECTORY") p then absent' else mempty { target = True }) p here
           | otherwise -> failed (has "O_DIRECTORY") p
    where has w = w `B.isInfixOf` how; real = behind result
  missingAt = maybe missing (lacks' False)
  -- what a call that fails shows about a path: that it is absent, or only that
  -- the failure depends on what is there
  failed folder p = note (if lacks' folder p then absent' else mempty) p here
  new p = note (gone' (up p)) { place = True } (up p) (note mempty p (noted False mempty { target = True } p here))
  asks last' p yes = with p (\q -> if good then yes q else if missingAt p then noted last' absent' q here else noted last' mempty q here)
  kindOnly w = lister (program me) || any (\a -> any (`B.isInfixOf` a) w) args
  stat p = asks True p (\q -> note (if kindOnly ["S_IFDIR"] then there' else there' { content = True }) q here)
  -- a call about the link itself asks where the link leads, or finds that the
  -- path is not a link
  lstat p = asks False p (\q -> noted False there' { target = True, content = not (kindOnly ["S_IFDIR", "S_IFLNK"]) } q here)
  is p = asks True p (\q -> note there' q here)
  link p = with p (\q -> noted False (if missingAt p then absent' else there' { target = True }) q here)
  exec p = asks True p (\q -> (note there' { content = True } q here) { processes = IntMap.insert pid me { program = B.takeWhileEnd (/= '/') q } (processes s) })
  mkdir p = with p (\q -> if good then write Folder q here else new q)
  remove p = with p (\q -> if good then write Gone q (noted False there' { names = emptied } q here) else noted False mempty { target = True } q (note mempty { names = emptied || not missing } q here))
   -- succeeds only for a folder with nothing in it, also the next time, when it
   -- may be one that the command has left
   where emptied = name == "rmdir" || any (B.isInfixOf "AT_REMOVEDIR") args
  rename p q = case (p, q) of
    (Just a, Just b) | good -> let (a', o) = follow False (tree here) a in write (fromMaybe Folder o) b (write Gone a (if isOwn o then here else (noted False there' { content = True } a' here) { moved = a' : moved here }))
                     | otherwise -> neither a b
    _ -> here
  second p q = case (p, q) of
    (Just a, Just b) | good -> write File b (noted False there' { content = True, target = True } a here)
                     | otherwise -> neither a b
    _ -> here
  neither a b = foldr (\(p, x) -> noted False x p) here [(a, (gone' a) { target = True }), (up a, mempty { place = True }), (up b, (gone' (up b)) { place = True }), (b, mempty { names = True }), (b, mempty { target = True })]
  -- in a folder that the command has made itself, the disk is only asked
  -- whether a path is absent, and such a call has found that too
  gone' p = if missing && snd (follow False (tree here) p) == Just Gone then absent' else mempty
  symlink t p = case (text' t, p) of
    (Just to, Just q) | good -> write (Link to) q here
                      | otherwise -> new q
    _ -> here
  begun = case B.readInt result of
    Just (c, _) | c > 0, not (IntMap.member c (processes s)) -> child c me (any ("CLONE_FS" `B.isInfixOf`) args) here
    _ -> here

-- | Paths that do not count as files.
aside :: Path -> Bool
aside p = any (`B.isPrefixOf` p) ["/proc/", "/dev/", "/sys/"] || p `elem` ["/", "/proc", "/dev", "/sys"]

-- | The path that strace prints after the number of an open file.
behind :: ByteString -> Maybe Path
behind a = case B.break (== '<') a of (_, r) | "</" `B.isPrefixOf` r -> Just (decoded (B.takeWhile (/= '>') (B.drop 1 r))); _ -> Nothing

-- | The text in an argument, if it is a quoted text.
text' :: ByteString -> Maybe ByteString
text' a = B.stripPrefix "\"" a >>= B.stripSuffix "\"" >>= Just . decoded

-- | Decodes the backslashes, after which strace writes a letter or up to three
-- octal digits.
decoded :: ByteString -> ByteString
decoded a = if B.elem '\\' a then B.concat (go a) else a
 where
  go s = case B.break (== '\\') s of
    (x, r) | B.length r < 2 -> [x, r]
           | (ds, r') <- B.span isOctDigit (B.take 3 (B.drop 1 r)), not (B.null ds) -> x : B.singleton (toEnum (fromIntegral (B.foldl' (\n d -> n `shiftL` 3 .|. fromIntegral (fromEnum d - 48)) (0 :: Word8) ds))) : go (r' <> B.drop 4 r)
           | otherwise -> x : (case B.index r 1 of 'n' -> "\n"; 't' -> "\t"; 'r' -> "\r"; 'v' -> "\v"; 'f' -> "\f"; c -> B.singleton c) : go (B.drop 2 r)

-- | The arguments up to the closing bracket, and what comes after it. A comma
-- inside a text, a path, or a pair of brackets does not separate arguments.
arguments :: ByteString -> ([ByteString], ByteString)
arguments s = go 0 0 (0 :: Int)
 where
  n = B.length s
  go from i depth
    | i >= n = ([cutOut from n | from < n], "")
    | otherwise = case B.unsafeIndex s i of
        0x22 -> go from (quoted (i + 1)) depth
        0x3c | i + 1 < n, B.unsafeIndex s (i + 1) /= 0x3c -> go from (maybe n (+ (i + 1)) (B.elemIndex '>' (B.drop i s))) depth
        0x2c | depth == 0 -> let (as, r) = go (i + 1) (i + 1) 0 in (cutOut from i : as, r)
        0x29 | depth == 0 -> ([cutOut from i | from < i], B.drop (i + 1) s)
             | otherwise -> go from (i + 1) (depth - 1)
        c | c == 0x28 || c == 0x5b || c == 0x7b -> go from (i + 1) (depth + 1)
          | c == 0x5d || c == 0x7d -> go from (i + 1) (max 0 (depth - 1))
          | otherwise -> go from (i + 1) depth
  quoted i | i >= n = n
           | otherwise = case B.unsafeIndex s i of 0x5c -> quoted (i + 2); 0x22 -> i + 1; _ -> quoted (i + 1)
  cutOut a b = B.dropWhile (== ' ') (B.dropWhileEnd (== ' ') (B.take (b - a) (B.drop a s)))
