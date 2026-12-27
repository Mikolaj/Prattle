-- | The laws of the linker, @trusted/Link.hs@, over small random sets of
-- modules. *If it reports no stop, then each name that was requested has
-- exactly one definition in the result; that definition, and every other
-- one, is the text that the rule gives for the name, with each name in it
-- replaced by the AnTT name of what it means there by the rule; every name
-- written in this way is defined in the result too; and different names have
-- different AnTT names.* Where it does stop, it stops at the names, and for
-- the reasons, that the rule gives, and at two names that are the same in
-- AnTT.
-- The first, the third and the fourth law use only the linked text, as AnTT
-- reads it. The rule is 'LinkerRule'. The order of the definitions, the chain
-- of callers and the wording of a message are left to @checked/LinkTest.hs@.
module LinkerLaws (laws) where

import Data.List (inits, isPrefixOf, nub, sort, stripPrefix, tails)
import Data.Maybe (fromMaybe)
import Link
import LinkerRule (Input (..))
import LinkerRule qualified as R
import Test.Tasty
import Test.Tasty.QuickCheck

-- | Each law on this many inputs, of which about half link; all of them
-- together take some seconds.
laws :: [TestTree]
laws = [ localOption (QuickCheckTests 10000) (testProperty ("the linker: " ++ n) (forAllShrink genInput shrinkInput (within 5000000 . p))) | (n, p) <- holds ]

linked :: (Input, [String]) -> Linked
linked (i, roots) = link (mainModule i) (sources i) (map (nameIn (mainModule i)) roots)

sources :: Input -> Sources
sources i = Sources { program = ours i, library = theirs i, cuts = cut i, builtIn = wired i, moved = movedRows i }

-- | A name given to the linker is read like a name in a text of the main
-- module: here by the rule, not by the linker.
wordIn :: Input -> String -> (String, String)
-- given on its own, a name is taken as it is, including its brackets
wordIn i w = case R.pieces (mainModule i) ('`' : map (\c -> if c == ')' then '\1' else c) w) of
  [R.Name (m, n)] -> (m, map (\c -> if c == '\1' then ')' else c) n)
  _ -> (mainModule i, w)

-- | The definitions of the linked program: the lines `program NAME = TEXT`.
definitionsIn :: String -> [(String, String)]
definitionsIn t = [(n, drop 3 e) | l <- lines t, Just d <- [stripPrefix "program " l], let (n, e) = break (== ' ') d]

-- | The names that a linked text calls, outside remarks.
callsIn :: String -> [String]
callsIn t = case t of
  '{' : '-' : s -> callsIn (afterRemark s)
  _ | Just s <- stripPrefix "(top " t -> let (n, rest) = break (`elem` " )") s in n : callsIn rest
  _ : s -> callsIn s
  "" -> []
  where afterRemark s = if "-}" `isPrefixOf` s || null s then drop 2 s else afterRemark (drop 1 s)

holds :: [(String, (Input, [String]) -> Bool)]
holds =
  [ ("each requested name has exactly one definition", \x@(i, roots) -> whenLinked x $ \t -> all (\r -> length [() | (n, _) <- definitionsIn t, n == R.antt i (wordIn i r)] == 1) roots)
  , ("each definition is the one that the rule gives", \x@(i, _) -> whenLinked x $ \t -> case ruled x of
      Left _ -> False
      Right ds -> sort (definitionsIn t) == sort [(R.antt i n, e) | (n, e) <- ds])
  , ("every name that a definition calls is defined", \x -> whenLinked x $ \t -> let ds = definitionsIn t in all (`elem` map fst ds) (concatMap (callsIn . snd) ds))
  , ("no name has two definitions", \x -> whenLinked x $ \t -> let ns = map fst (definitionsIn t) in length (nub ns) == length ns)
  , ("it stops at the names and for the reasons that the rule gives", \x@(i, _) -> let Linked _ failed = linked x in case ruled x of
      Left whys -> sort [(home n, called n, show w) | Stop n r _ <- failed, Just w <- [reasonOf r]] == sort [(m, n, show w) | ((m, n), w) <- whys]
      Right ds -> let ns = map (R.antt i . fst) ds; same n m = (home n, called n) /= (home m, called m) && R.antt i (home n, called n) == R.antt i (home m, called m)
        in length failed == length ns - length (nub ns) && and [case r of { Alike m -> same n m; _ -> False } | Stop n r _ <- failed]) ]
  where
    whenLinked x p = let Linked defs failed = linked x in not (null failed) || p (programText (mark (sources (fst x)) (mainModule (fst x))) defs)
    ruled (i, roots) = R.expected i (nub (map (wordIn i) roots))

reasonOf :: Reason -> Maybe R.Why
reasonOf r = case r of
  NoModule -> Just R.NoModule
  Missing -> Just R.Missing
  Refused _ -> Just R.Refused
  BuiltIn -> Just R.BuiltIn
  InBoth -> Just R.InBoth
  Bracket -> Just R.Bracket
  Unreadable _ -> Just R.Unreadable
  Alike _ -> Nothing

-- Small sets of printed modules: few names, so that they often coincide, and of
-- every kind that the printer writes. Most references are to something that is
-- defined, so that many inputs link; a few lines are broken.

-- | The names of a module, including those that need care: dots, colons,
-- quotes, brackets, two that are the same in AnTT. The second group from the
-- end has the kinds that are most frequent in GHC's library.
wordFor :: Gen String
wordFor = frequency
  [ (12, elements ["f", "g", "h", "k"]), (6, elements ["f_2", "f'", "$cf", "$f:+:", "==", "=", "+#", "text", "original", "dot", "."])
  , (3, elements ["$fA_$cf", "$c.&.", "$c.", "f#", "&&", ".&.", ":~:", "<:>", "$tc'C:Show"])
  , (1, elements ["$c()", "$c", "a.b", "adotb", "M:f", "A:", ":", "-}", "refused"])]

programModules, libraryModules, oldModules :: [String]
programModules = ["A.B", "A'", "List", "Aa", "Data.Semigroup"]
libraryModules = ["Data.Semigroup@base", "GHC.Internal.CString", "GHC.Internal.Base", "GHC.Internal.List", "GHC.Internal.Types", "GHC.Internal.Bignum.Integer", "Data.Map"]
oldModules = ["GHC.Num.Integer", "GHC.CString", "GHC.Prim"]

rows :: [String]
rows = ["GHC.Internal.CString GHC.Internal.Types", "GHC.Num.Integer GHC.Internal.Bignum.Integer", "GHC.Prim GHC.Internal.Prim", "GHC.CString GHC.Internal.Types"]

rarely :: Int -> Gen a -> Gen a -> Gen a
rarely n odd' usual = frequency [(1, odd'), (n, usual)]

some :: Int -> [a] -> Gen [a]
some percent xs = concat <$> mapM (\x -> (\k -> [x | k <= percent]) <$> chooseInt (1, 100)) xs

genInput :: Gen (Input, [String])
genInput = do
  mine <- ("M" :) <$> some 35 programModules
  clash <- rarely 25 (pure ["GHC.Internal.Base"]) (pure [])
  theirs' <- (\a b -> "GHC.Internal.Prim" : a ++ b) <$> some 45 libraryModules <*> some 25 oldModules
  let modules = nub (mine ++ clash) ++ theirs'
  tables <- mapM (\m -> chooseInt (1, 4) >>= \n -> (,) m . nub <$> vectorOf n wordFor) modules
  let defined = [(m, n) | (m, ns) <- tables, n <- ns]
  texts <- mapM (\(m, ns) -> (,) m <$> moduleText m ns defined) tables
  moved <- some 85 rows
  let here m = fromMaybe m (lookup m [(a, b) | r <- moved, [a, b] <- [words r]])
      library = [(m, n) | (m, n) <- defined, m `elem` theirs']
  cutNames <- (++) <$> some 20 library <*> rarely 12 ((: []) <$> ((,) <$> elements ("GHC.Internal.Prim" : libraryModules ++ oldModules) <*> wordFor)) (pure [])
  cutLines <- mapM (cutLine defined) (nub [(here m, n) | (m, n) <- cutNames])
  oldCut <- rarely 15 (mapM (cutLine defined) =<< some 50 [x | x@(m, _) <- library, m `elem` oldModules]) (pure [])
  wiredIn <- some 8 (library ++ [(here m, n) | (m, n) <- library, here m /= m])
  junk <- rarely 60 (elements [["GHC.Prim"], ["a b c"]]) (pure [])
  roots <- resize 3 (listOf1 (rarely 12 wordFor (qualified "M" <$> elements ([x | x@(m, _) <- defined, m == "M"] ++ defined))))
  let split = splitAt (length (nub (mine ++ clash))) texts
  commented <- some 30 ["-- a remark", "", "-- `x = y"]
  pure (Input { ours = fst split, theirs = snd split, cut = unlines (cutLines ++ oldCut), wired = unlines [m ++ ":" ++ n | (m, n) <- wiredIn], movedRows = unlines (commented ++ moved ++ junk), mainModule = "M" }, nub roots)

-- | A name as it is written in the module @m@.
qualified :: String -> (String, String) -> String
qualified m (m', n) = if m == m' then n else m' ++ ":" ++ n

moduleText :: String -> [String] -> [(String, String)] -> Gen String
moduleText m ns defined = do
  ls <- mapM (\n -> line n <$> meaning m defined <*> remark) ns
  extra <- some 15 ["", "-- nothing", "-- `f = (con 9)"]
  broken <- rarely 60 (elements [["f = (con 1)"], ["`f  (con 1)"], ["`" ++ take 1 (concat ns) ++ " = raise"], ["`f ="], [" "]]) (pure [])
  unlines <$> shuffle (ls ++ extra ++ broken)
  where line n e r = "`" ++ n ++ " = " ++ e ++ r

remark :: Gen String
remark = frequency [(6, pure ""), (2, pure " -- 12ab 34cd"), (1, pure " -- a = b -- c")]

cutLine :: [(String, String)] -> (String, String) -> Gen String
cutLine defined (m, n) = (\e r -> "`" ++ m ++ ":" ++ n ++ " = " ++ e ++ r) <$> frequency [(1, pure "original"), (3, meaning m defined)] <*> remark

meaning :: String -> [(String, String)] -> Gen String
meaning m defined = frequency [(14, chooseInt (0, 3) >>= expression m defined), (1, elements ["refused \"no form\"", "refused no type"])]

expression :: String -> [(String, String)] -> Int -> Gen String
expression m defined n
  | n == 0 = frequency [(4, elements ["raise", "(con 0)", "(var 1)", "(lit 7)", "bor", "other"]), (3, ('`' :) <$> reference), (1, (\r s -> "{-" ++ r ++ "-}" ++ s) <$> elements [" text ", "", " `g ", " |- ", "$p1(%,%)", " - ", " --> ", " .&. ", " rem "] <*> elements [" raise", " `f", ""])]
  | otherwise = oneof [(\f x y -> "(" ++ f ++ " " ++ x ++ " " ++ y ++ ")") <$> elements ["app", "app", "add", "case"] <*> less <*> less, (\x -> "(lam " ++ x ++ ")") <$> less, (\r x -> "(field 1 {- " ++ r ++ " -} " ++ x ++ ")") <$> elements ["sel", "`f", "a - } b", "-", "-->", ".|.", "rem"] <*> less, rarely 40 (("{- open " ++) <$> less) less]
  where less = expression m defined (n - 1)
        reference = rarely 25 ((\m' n' -> m' ++ ":" ++ n') <$> elements (programModules ++ libraryModules ++ oldModules ++ ["GHC.Internal.Prim", "Gone", "M"]) <*> wordFor) (qualified m <$> elements ([x | x@(m', _) <- defined, m' == m] ++ defined))

-- | The inputs with one module, one line or one name less.
shrinkInput :: (Input, [String]) -> [(Input, [String])]
shrinkInput (i, roots) = [(i, r) | r <- less roots, not (null r)] ++ [(i { ours = o }, roots) | o <- texts (ours i), "M" `elem` map fst o] ++ [(i { theirs = t }, roots) | t <- texts (theirs i)]
  ++ [(i { cut = c }, roots) | c <- text (cut i)] ++ [(i { wired = w }, roots) | w <- text (wired i)] ++ [(i { movedRows = w }, roots) | w <- text (movedRows i)]
  where
    less xs = [a ++ b | (a, _ : b) <- zip (inits xs) (tails xs)]
    text s = map unlines (less (lines s))
    texts ts = less ts ++ [a ++ (m, t') : b | (a, (m, t) : b) <- zip (inits ts) (tails ts), t' <- text t]
