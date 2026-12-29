{-# LANGUAGE OverloadedStrings #-}
-- | Whether a record contains everything that the command could have found
-- out. A small file system stands here for that of Linux: some processes
-- query and change it at random, each call is written down as strace does it,
-- "Trace" reads that, and 'recorded', which "Leave" uses too, gives what the
-- record would have. The disk is then as the command has left it. Next the
-- disk is changed from outside, and if the record still holds, the same calls
-- must get the same answers.
-- Not covered are: commands for which their own files give other answers the
-- next time, except for `mkdir` and `rm`, where it does not matter whether they
-- had something to do; a `..` after a link; and cases in which a link was put
-- in the place of what was there.
module TraceLaws (laws) where

import Data.ByteString (ByteString)
import Data.ByteString.Char8 qualified as B
import Data.Functor.Identity (runIdentity)
import Data.List (elemIndex, intercalate, isPrefixOf, nub, sort)
import Data.Map.Strict (Map)
import Data.Map.Strict qualified as Map
import Data.Maybe (fromMaybe, isJust, isNothing)
import Once (Ask (Ask), How (..), Input (Input, answer, ask), Kept (outside, taken), Record (..), lacking, recorded, readRecord, recordText, stands, unsure)
import Once qualified
import Test.Tasty
import Test.Tasty.QuickCheck
import Trace (Asked (hop), Trail (..), seen)

data Node = F Int | D | L String deriving (Eq, Show)
type Disk = Map [String] Node  -- by names from the root, which always exists

-- | What a process does, with the names as the process gives them.
data Call = Read String | Write String | Append String | Fresh String | Both String | Stat String | LStat String | List String | Where String | Run String | Rename String String | Link String String | Sym String String
  | Remove String | RemoveFolder String | Make String | Go String | Peek String | Fork deriving (Eq, Show)

newtype Case = Case (Disk, [([String], Maybe Node)], [(Int, Bool, Call)]) deriving Show
instance Arbitrary Case where
  arbitrary = do
    d <- disk; e <- frequency [(3, vectorOf 1 edit), (1, vectorOf 2 edit)]; n <- choose (1, 12); cs <- vectorOf n ((,,) <$> choose (0, 2) <*> frequency [(1, pure True), (4, pure False)] <*> call); pure (Case (d, e, cs))
   where
    disk = foldr add (Map.fromList [(["w"], D), (["v"], D)]) <$> listOf ((,) <$> path' <*> node)
    path' = (:) <$> elements ["w", "v"] <*> (choose (1, 2) >>= \n -> vectorOf n name)
    name = elements ["a", "b", "c \"<é"]
    node = frequency [(4, F <$> choose (0, 3)), (2, pure D), (2, L <$> said)]
    said = frequency [(3, ('/' :) . intercalate "/" <$> path'), (2, intercalate "/" <$> resize 2 (listOf1 (frequency [(3, name), (1, pure ".."), (1, pure ".")])))]
    add (p, x) d = if Map.lookup (init p) d == Just D && Map.notMember p d then Map.insert p x d else d
    edit = (,) <$> path' <*> oneof [pure Nothing, Just <$> node]
    call = oneof ([k <$> said | k <- [Read, Read, Write, Append, Fresh, Both, Stat, LStat, List, Where, Run, Remove, RemoveFolder, Make, Go, Peek]] ++ [Rename <$> said <*> said, Link <$> said <*> said, Sym <$> said <*> said, pure Fork])
  shrink (Case (d, e, cs)) = [Case (d, e, take i cs ++ drop (i + 1) cs) | i <- [0 .. length cs - 1]] ++ [Case (d, take i e ++ drop (i + 1) e, cs) | i <- [0 .. length e - 1]]
    ++ [Case (Map.delete p d, e, cs) | p <- Map.keys d, length p > 1, not (any (\q -> p `isPrefixOf` q && p /= q) (Map.keys d))]

-- | The changes made afterwards: a path is removed, with everything in it, and
-- something else may be put in its place, if the folder is there.
edited :: Disk -> [([String], Maybe Node)] -> Disk
edited = foldl' (\d (p, x) -> let d' = Map.filterWithKey (\q _ -> not (p `isPrefixOf` q)) d in maybe d' (\n -> if Map.lookup (init p) d' == Just D then Map.insert p n d' else d') x)

-- | The place of a name as the kernel finds it, through links; the last link
-- is followed or not. Nothing if a folder on the way is missing or is not a
-- folder.
found' :: Bool -> Disk -> [String] -> String -> Maybe [String]
found' last' d at s = go (20 :: Int) (if take 1 s == "/" then [] else at) (pieces s)
 where
  go n _ _ | n < 0 = Nothing
  go _ done [] = Just done
  go n done (c : cs)
    | not (folder d done) = Nothing
    | c == "." || c == "" = go n done cs
    | c == ".." = go n (if null done then [] else init done) cs
    | Just (L t) <- Map.lookup (done ++ [c]) d, last' || not (null cs) = go (n - 1) (if take 1 t == "/" then [] else done) (pieces t ++ cs)
    | otherwise = go n (done ++ [c]) cs

folder :: Disk -> [String] -> Bool
folder d p = null p || Map.lookup p d == Just D

pieces :: String -> [String]
pieces s = case break (== '/') s of (a, _ : r) -> [a | a /= ""] ++ pieces r; (a, "") -> [a | a /= ""]

below :: Disk -> [String] -> [String]
below d p = sort [last q | q <- Map.keys d, length q == length p + 1, p `isPrefixOf` q]

-- | The result of a call: the disk after it, the folder where the process is
-- then, the answer to the process, and the line of strace.
data After = After { disk' :: Disk, at' :: [String], told, noted :: String }

does :: Int -> [String] -> Disk -> Call -> After
does new at d c = case c of
  Read s -> open s "O_RDONLY|O_CLOEXEC" (\p -> case Map.lookup p d of Just (F n) -> ok (show n) p; _ | folder d p -> ok "a folder" p; _ -> absent')
  Write s -> writes s "O_WRONLY|O_CREAT|O_TRUNC, 0666" (const (F 9)); Append s -> writes s "O_WRONLY|O_CREAT|O_APPEND, 0666" (const (F 8))
  Both s -> open s "O_RDWR|O_CREAT, 0666" (\p -> case Map.lookup p d of Just (F n) -> (ok (show n) p) { disk' = Map.insert p (F 7) d }; Nothing | not (null p), folder d (init p) -> (ok "new" p) { disk' = Map.insert p (F 7) d }; _ -> refused "EISDIR (Is a directory)")
  Fresh s -> on False s (\p -> if isJust (Map.lookup p d) || null p then told'' "there" "-1 EEXIST (File exists)" else if folder d (init p) then (ok "" p) { disk' = Map.insert p (F 6) d } else absent') (\r -> "openat(" ++ here ++ ", " ++ quoted s ++ ", O_WRONLY|O_CREAT|O_EXCL, 0666) = " ++ r)
  Stat s -> on True s kind' (\r -> "newfstatat(" ++ here ++ ", " ++ quoted s ++ ", " ++ mode r ++ ", 0) = " ++ code r)
  LStat s -> on False s kind' (\r -> "newfstatat(" ++ here ++ ", " ++ quoted s ++ ", " ++ mode r ++ ", AT_SYMLINK_NOFOLLOW) = " ++ code r)
  List s -> on True s (\p -> if folder d p then told'' (unwords (below d p)) (path p) else if isNothing (Map.lookup p d) then absent' else told'' "no folder" "-1 ENOTDIR (Not a directory)") (\r ->
    "openat(" ++ here ++ ", " ++ quoted s ++ ", O_RDONLY|O_NONBLOCK|O_CLOEXEC|O_DIRECTORY) = " ++ (if "/" `isPrefixOf` r then "3<" ++ inside r ++ ">\n1 getdents64(3<" ++ inside r ++ ">, 0x55 /* 4 entries */, 32768) = 96" else r))
  Where s -> on False s (\p -> case Map.lookup p d of Just (L t) -> told'' t ("L" ++ t); Nothing | not (null p) -> absent'; _ -> told'' "no link" "-1 EINVAL (Invalid argument)") (\r -> "readlink(" ++ quoted s ++ ", " ++ (if take 1 r == "L" then quoted (drop 1 r) ++ ", 4096) = 1" else "0x7ff, 4096) = " ++ r))
  Run s -> on True s (\p -> case Map.lookup p d of Just (F n) -> told'' (show n) "0"; Nothing | not (null p) -> absent'; _ -> told'' "no program" "-1 EACCES (Permission denied)") (\r -> "execve(" ++ quoted s ++ ", [\"x\", \"a, b\"], 0x7ffe /* 12 vars */) = " ++ r)
  Rename s t -> two s t (\p r -> case Map.lookup p d of
    Just x | r /= p, not (p `isPrefixOf` r), folder d (init r), not (r `isPrefixOf` p), Map.notMember r d || x /= D && Map.lookup r d /= Just D -> (told'' "" "0") { disk' = Map.fromList [(if p `isPrefixOf` k then r ++ drop (length p) k else k, y) | (k, y) <- Map.toList (Map.delete r d)] }
    Nothing -> absent'; _ -> told'' "no" "-1 ENOTEMPTY (Directory not empty)") "rename"
  Link s t -> two s t (\p r -> case Map.lookup p d of Just x | x /= D, Map.notMember r d, folder d (init r) -> (told'' "" "0") { disk' = Map.insert r x d }; Nothing -> absent'; _ -> told'' "no" "-1 EEXIST (File exists)") "link"
  Sym s t -> on False t (\p -> if null p || Map.member p d then told'' "there" "-1 EEXIST (File exists)" else (told'' "" "0") { disk' = Map.insert p (L s) d }) (\r -> "symlink(" ++ quoted s ++ ", " ++ quoted t ++ ") = " ++ r)
  Remove s -> on False s (\p -> case Map.lookup p d of Just D -> told'' "a folder" "-1 EISDIR (Is a directory)"; Just _ -> (told'' "" "0") { disk' = Map.delete p d }; Nothing -> absent') (\r -> "unlink(" ++ quoted s ++ ") = " ++ r)
  RemoveFolder s -> on False s (\p -> if Map.notMember p d && not (null p) then absent' else if not (folder d p) then told'' "no folder" "-1 ENOTDIR (Not a directory)" else if null (below d p) then (told'' "" "0") { disk' = Map.delete p d } else told'' "not empty" "-1 ENOTEMPTY (Directory not empty)") (\r -> "unlinkat(" ++ here ++ ", " ++ quoted s ++ ", AT_REMOVEDIR) = " ++ r)
  Make s -> on False s (\p -> if null p || Map.member p d then told'' "there" "-1 EEXIST (File exists)" else (told'' "" "0") { disk' = Map.insert p D d }) (\r -> "mkdir(" ++ quoted s ++ ", 0777) = " ++ r)
  Go s -> on True s (\p -> if folder d p then (told'' "" "0") { at' = p } else if isNothing (Map.lookup p d) then absent' else told'' "no folder" "-1 ENOTDIR (Not a directory)") (\r -> "chdir(" ++ quoted s ++ ") = " ++ r)
  Peek s -> on False s (\p -> if folder d p then told'' "a folder" ("3<" ++ inside (path p) ++ ">") else if isNothing (Map.lookup p d) then absent' else told'' "no folder" "-1 ENOTDIR (Not a directory)") (\r -> "openat(" ++ here ++ ", " ++ quoted s ++ ", O_RDONLY|O_NOFOLLOW|O_PATH|O_DIRECTORY) = " ++ r)
  Fork -> After d at "" ("clone(child_stack=NULL, flags=CLONE_CHILD_CLEARTID|SIGCHLD, child_tidptr=0x7) = " ++ show new)
 where
  told'' t r = After d at t r; absent' = told'' "absent" "-1 ENOENT (No such file or directory)"; refused = told'' "refused" . ("-1 " ++)
  ok t p = After d at t ("3<" ++ inside (path p) ++ ">"); here = "AT_FDCWD<" ++ inside (path at) ++ ">"
  on last' s f line = maybe absent' f (found' last' d at s) & \a -> a { noted = line (noted a) }
  two s t f name = (case (found' False d at s, found' False d at t) of (Just p, Just r) | not (null p), not (null r) -> f p r; _ -> absent') & \a -> a { noted = name ++ "(" ++ quoted s ++ ", " ++ quoted t ++ ") = " ++ noted a }
  open s how f = on True s f (\r -> "openat(" ++ here ++ ", " ++ quoted s ++ ", " ++ how ++ ") = " ++ r)
  writes s how f = open s how (\p -> if folder d p then refused "EISDIR (Is a directory)" else if folder d (init p) then (ok "" p) { disk' = Map.insert p (f ()) d } else absent')
  kind' p = maybe (if null p then told'' "D" "S_IFDIR" else absent') (\case { D -> told'' "D" "S_IFDIR"; F n -> told'' (show n) "S_IFREG"; L _ -> told'' "L" "S_IFLNK" }) (Map.lookup p d)
  mode r = if take 1 r == "S" then "{st_mode=" ++ r ++ "|0644, st_size=3, ...}" else "0x7ffd"; code r = if take 1 r == "S" then "0" else r
  a & f = f a

path :: [String] -> String
path p = '/' : intercalate "/" p

-- | A text as strace writes it in quotes, and one as strace writes it after a
-- file descriptor, where the angle brackets are escaped too.
quoted, inside :: String -> String
quoted s = "\"" ++ concatMap (\case '"' -> "\\\""; 'é' -> "\\303\\251"; c -> [c]) s ++ "\""
inside = concatMap (\case '"' -> "\\\""; 'é' -> "\\303\\251"; '<' -> "\\74"; '>' -> "\\76"; c -> [c])

-- | All answers to the processes, and the output of strace. A child begins in
-- the folder of its parent; the processes are numbered in the order in which
-- they start. Some lines are split into two halves.
runs :: Disk -> [(Int, Bool, Call)] -> ([String], String, Disk)
runs d0 cs = let (d1, _, ts, ls) = foldl' step (d0, [["w"]], [], []) cs in (reverse ts, unlines (reverse ls), d1)
 where
  step (d, ps, ts, ls) (i, halved, c) =
    let { n = i `mod` length ps; a = does (length ps + 1) (ps !! n) d c; pid = show (n + 1); named l = case lines l of x : more -> (pid ++ "    " ++ x) : [pid ++ dropWhile (/= ' ') m | m <- more]; [] -> []
        ; ps' = [if k == n then at' a else p | (k, p) <- zip [0 ..] ps] ++ [ps !! n | c == Fork]
        ; split l = let { (x, r) = break (== ',') l; (y, _) = break (== '(') (dropWhile (== ' ') (dropWhile (/= ' ') x)) } in if halved && r /= "" && '"' `notElem` x then [pid ++ "    <... " ++ y ++ " resumed>" ++ r, "77    exit_group(0) = ?", x ++ " <unfinished ...>"] else [l] } in
    (disk' a, ps', (case c of { Make _ -> ""; Remove _ -> ""; RemoveFolder _ -> ""; _ -> told a }) : ts, concatMap split (reverse (named (noted a))) ++ ls)

-- | The answer of a disk, in the form in which "Leave" gives it for the disk of
-- the machine.
answers :: Disk -> Ask -> ByteString
answers d (Ask k p xs) = case k of
  There -> kind; Found -> "?"
  Content -> case at True of Just r | Just (F n) <- Map.lookup r d -> "f " <> B.pack (show n); _ -> kind
  Names -> case at True of Just r | folder d r -> B.pack (show [(x, case Map.lookup (r ++ [x]) d of { Just D -> 'd'; Just (L _) -> 'l'; _ -> 'f' }) | x <- below d r, B.pack (utf8 x) `notElem` xs]); _ -> kind
  Place -> if kind == "d" then maybe kind (B.pack . path) (at True) else kind
  Target -> case at False of Just r | Just (L t) <- Map.lookup r d -> "l " <> B.pack t <> " " <> maybe "" (B.pack . path) (at True); _ -> kind
 where
  at l = found' l d [] (from (B.unpack p)); gone' = if isJust (at False >>= (`Map.lookup` d)) then "b" else "-"
  kind = maybe gone' (\r -> if folder d r then "d" else maybe gone' (\case F _ -> "f"; _ -> "o") (Map.lookup r d)) (at True)

-- | The files and links at a path or below it, under the name that was asked
-- for, even if a folder on the way is a link.
filesAt :: Disk -> String -> [Ask]
filesAt d p = [Ask (case x of L _ -> Target; _ -> Content) (B.pack (path (map utf8 (pieces p ++ drop (length r) q)))) [] | Just r <- [found' False d [] p], (q, x) <- Map.toList d, x /= D, r `isPrefixOf` q]

-- | A name in the bytes that Linux uses, and the inverse.
utf8, from :: String -> String
utf8 = concatMap (\case 'é' -> "\xc3\xa9"; c -> [c])
from = \case '\xc3' : '\xa9' : r -> 'é' : from r; c : r -> c : from r; "" -> ""

laws :: [TestTree]
laws =
  [ testProperty "if a record is still valid, the command would get the same answers from the system, whatever else has changed" $ withNumTests 50000 $ \(Case (d, edits, cs)) ->
      let { (told', noted', d1) = runs d cs; ls = B.lines (B.pack noted'); s = seen "/w" ls ls; e = edited d1 edits; look = answers d1; none a t = t == [False] || null t && look a == "-"
          ; k = runIdentity (recorded (pure . look) (\p -> pure (maybe [] (map (B.pack . utf8) . below d1) (found' True d1 [] (from (B.unpack p))))) (\p -> pure (filesAt d1 (from (B.unpack p)))) (const False) [] [] s)
          ; lack p = Ask There (runIdentity (lacking (\x -> pure (look (Ask There x []))) p)) []; lacks = [lack p | (a@(Ask _ p _), t) <- outside k, none a t] ++ map lack (taken k); qs = lacks ++ [a | (a, t) <- outside k, not (none a t)] ++ Once.left k
          ; may = null (away s) && and [(look a `elem` ["-", "b"]) == not there' | (a, [there']) <- outside k] && and [length t < 2 | (_, t) <- outside k] && and [answers d a == look a | (a@(Ask h _ _), _) <- outside k, h `elem` [Content, Names, Target, Place]]
              && all (\a -> look a /= "b" || a `elem` lacks) qs && and [look (Ask Place p []) `elem` [p, "-"] | (p, a) <- Map.toList (looked s) ++ Map.toList (later s), hop a] && (let (t, _, _) = runs d1 cs in t == told')
          ; same = may && all (\a -> look a == answers e a) qs && not (or (Map.elems (Map.intersectionWith (\x y -> case (x, y) of { (L _, _) -> False; (_, L _) -> True; _ -> False }) d1 e))) } in
      classify may "a record is made" $ classify (same && d1 /= e) "it stands though something has changed" $ counterexample noted' $ counterexample (show e) $ counterexample (show qs) $ if same then (let (t, _, _) = runs e cs in t) === told' else property True
  , testProperty "a record is read back as it was written, and is refused if it was cut short" $ \(Recorded r) -> let { is = nub (reads' r); of' i = fromMaybe (-1) (elemIndex i is); at' n = if n >= 0 && n < length is then Just (is !! n) else Nothing } in case recordText of' r of
      Nothing -> counterexample "it has no text" False
      Just t -> readRecord at' t === Just r .&&. forAll (choose (0, B.length t - 1)) (\n -> readRecord at' (B.take n t) === (if n == B.length t - 1 then Just r else Nothing))
  , testProperty "a record is valid exactly if each query has the answer that it had, or is about a file that the command had left and the test program has deleted" $ \(Recorded r0) -> forAll (listOf (elements paths)) $ \deleted ->
      forAll (elements ["-", "f 1", "f 2", "d"]) $ \other ->
        let { r = r0 { mine = [i | i <- mine r0, ask i `notElem` map ask (reads' r0)] }; old = Map.fromList ([(ask i, answer i) | i <- mine r] ++ [(ask i, answer i) | i <- reads' r])
            ; after' changed = runIdentity (stands (\a -> pure (if Just a == changed then other else old Map.! a)) (`elem` deleted) (asked' r) (given r) r) } in not (null (reads' r)) ==>
        after' Nothing === Nothing .&&. runIdentity (stands (pure . (old Map.!)) (const True) (asked' r) (given r) (unsure r)) =/= Nothing .&&. runIdentity (stands (pure . (old Map.!)) (const True) ("x" : asked' r) (given r) r) =/= Nothing
          .&&. runIdentity (stands (pure . (old Map.!)) (const True) (asked' r) (("NEW", "") : given r) r) =/= Nothing
          .&&. conjoin [counterexample (show a) (isNothing (after' (Just a)) === (other == x || other == "-" && p `elem` deleted && a `notElem` map ask (reads' r))) | (a@(Ask _ p _), x) <- Map.toList old]
  ]

paths :: [ByteString]
paths = ["/w/a", "/w/b", "/w/a/c", "/v", "/w/a b", "/v/\\n"]

newtype Recorded = Recorded Record deriving Show
instance Arbitrary Recorded where
  arbitrary = Recorded <$> (Record "2030-01-01 00:00:00 a+" <$> choose (0, 9) <*> liftArbitrary text' <*> resize 3 (listOf text') <*> resize 3 (listOf ((,) <$> elements ["A", "B_C"] <*> text')) <*> inputs' <*> inputs' <*> sublistOf paths)
   where
    text' = listOf (elements "ab \\\n\t='$u7;é∷\xdcff")
    inputs' = Map.elems . Map.fromList . map (\i -> (ask i, i)) <$> listOf (Input <$> (Ask <$> elements [minBound ..] <*> elements paths <*> pure []) <*> elements ["-", "f 1", "x 3", "d"])
