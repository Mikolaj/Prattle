-- | Properties of the pure functions here. A fault in the list of results would
-- hide what the other tests find.
module Laws (laws) where

import Data.Char (isAlphaNum)
import Data.Either (isLeft)
import Data.List (dropWhileEnd, isInfixOf, isPrefixOf, nub)
import Data.Map.Strict qualified as Map
import Ledger
import Matrix (Cell (..), Code (..), Facts (..), Holes (..), Kind (..), Refusal (..), Step (..), answered, cells, held, kindly, kinds, mark', moved, reasons, refusedAs, stepOf)
import Matrix qualified
import Output
import System.IO (readFile')
import Test.Tasty
import Test.Tasty.QuickCheck

-- | A table as runs and people produce it, with few names and few times, so
-- that these often coincide.
newtype Listed = Listed Table deriving Show
instance Arbitrary Listed where
  arbitrary = Listed <$> ((\w a es -> Table w (if w /= "" && a > w then a else "") es) <$> stamp <*> stamp <*> (Map.fromList <$> listOf ((,) <$> test <*> entry)))
   where
    stamp = frequency [(1, pure ""), (4, stampOf <$> choose (1, 5))]
    entry = do (p, f) <- (,) <$> stamp <*> stamp; x <- words'; Entry p f x <$> (if f == "" then pure "" else words' `suchThat` (\w -> w /= "" || x == "" || p > f))
  shrink (Listed (Table w a es)) = [Listed (Table w a (Map.delete n es)) | n <- Map.keys es]

stampOf :: Int -> Stamp
stampOf n = "2030-01-02 03:04:0" ++ show n ++ " abc1234"

test, words' :: Gen String
test = elements ["Cuts", "Lists", "Board.kindOf", "imaginary/bernouilli.Main:main", "Main:<+>"]
words' = elements ["", "exit 1", "* - #", "refused: GHC", "expected: 3, got: 4", "different: at 3"]

verdicts :: Gen [(Name, Verdict)]
verdicts = Map.toList . Map.fromList <$> listOf1 ((,) <$> test <*> oneof [pure Passed, PassedIf <$> words', Foreseen <$> words' <*> words', Failed <$> words'])

failing :: Verdict -> Bool
failing = (>= Foreseen "" "")

-- | A run later than everything in the table.
later :: Stamp
later = stampOf 9

-- | The output of a step with two cells: the lines of the verdicts, and the
-- number given in the last line.
answer :: [String] -> Int -> String
answer ls n = unlines (ls ++ ["end\trun\tLift\t" ++ show n])

lift :: Code
lift = Code ["program"] "Lift" "checked/programs/Lift.hs"

runs :: Step
runs = Step "*" "run" ["function"] 5 "x"

-- | The checks and the planted faults that a page names. In the first cell of a
-- table the kind given with one name also holds for the names after it.
onPage :: String -> [String]
onPage page = nub (concatMap line (lines page))
 where
  line l = case l of
    '|' : r | (cell', rest) <- break (== '|') r -> snd (foldl more ("", []) (spans cell')) ++ full rest
    _ -> full l
  more (k, ns) w = case kindOf w of "" | '.' `notElem` w && k /= "" -> (k, ns ++ [k ++ w]); k' -> (k', ns ++ [w | k' /= ""])
  kindOf w = concat [k | k <- ["check.", "fault."], k `isPrefixOf` w]
  full = map (dropWhileEnd (`elem` "./")) . filter ((/= "") . kindOf) . split'
  -- a slash is part of a word, so that a file `MADE/check.out` is not taken for
  -- a check
  split' s = case break inName s of (_, "") -> []; (_, r) -> let (w, r') = span inName r in w : split' r'
  inName c = isAlphaNum c || c `elem` "._-/"
  spans s = case break (== '`') s of (_, _ : r) | (w, _ : r') <- break (== '`') r -> w : spans r'; _ -> []

laws :: [TestTree]
laws =
  [ testProperty "a table is read back as it was written" $ \(Listed t) -> table (text t) === Right t
  , testProperty "the order in which tables are joined does not matter" $ \(Listed a) (Listed b) (Listed c) -> joined a b === joined b a .&&. joined (joined a b) c === joined a (joined b c) .&&. joined a a === a
  , testProperty "a table keeps the time of the last pass and of the last failure of a test" $ \(Listed t) -> forAll verdicts $ \vs -> let new = joined t (ofRun later False vs) in
      conjoin [counterexample n (if failing v then failed e === later .&&. passed e === old passed n else passed e === later .&&. failed e === old failed n)
              | (n, v) <- vs, let e = entries new Map.! n; old f m = maybe "" f (Map.lookup m (entries t))]
  , testProperty "a run with the same results changes only one line" $ \(Listed t) -> forAll verdicts $ \vs ->
      let one = joined t (ofRun later True vs); two = joined one (ofRun (stampOf 9 ++ "+") True vs); (a, b) = (lines (text one), lines (text two)) in
      length a === length b .&&. length (filter id (zipWith (/=) a b)) === 1
  , testProperty "a run that skips tests that have passed changes only one line if the others have the same results; each test has the time of its last run" $ \(Listed t) -> forAll verdicts $ \vs -> forAll verdicts $ \ws -> forAll (sublistOf [n | (n, v) <- vs, not (failing v)]) $ \ns ->
      let { one = entered later Map.empty True vs t; left = Map.fromList [(n, later) | n <- ns]; then' = stampOf 9 ++ "+"; two = entered then' left True vs one; (a, b) = (lines (text one), lines (text two))
          ; other = entered then' (Map.fromList [(n, stampOf 1) | n <- ns, n `elem` map fst ws]) False ws one; seen' (n, v) = maximum (map ($ (entries other Map.! n)) [if failing v then failed else passed]) } in
      length a === length b .&&. length (filter id (zipWith (/=) a b)) === 1 .&&. (whole two, partly two) === (if null ns then (then', "") else (later, then'))
        .&&. conjoin [counterexample n (seen' (n, v) === then') | (n, v) <- ws, n `notElem` ns] .&&. conjoin [counterexample n (seen' (n, v) >= stampOf 1 && seen' (n, v) < then') | (n, v) <- ws, n `elem` ns]
  , testProperty "a run is red if a test fails unexpectedly or has a different value than GHC" $ \(Listed t) -> forAll verdicts $ \vs ->
      length (wrong (\_ _ -> False) Map.empty t vs) === length [() | (n, Failed w) <- vs, worst w || maybe True (\e -> passes e || mark e == "") (Map.lookup n (entries t))]
  , testProperty "a new failure is expected only if its script says so" $ forAll verdicts $ \vs -> let t = ofRun later False vs in
      conjoin [counterexample n (unexpected (entries t Map.! n) === (case v of Failed _ -> True; _ -> False)) | (n, v) <- vs]
  , testProperty "a test that passes loses its mark, except for a condition that it reports, and it is reported if its failure was expected" $ \(Listed t) -> forAll verdicts $ \vs -> let new = joined t (ofRun later False vs) in
      conjoin [counterexample n (mark (entries new Map.! n) === (case v of PassedIf w -> w; _ -> "")) | (n, v) <- vs, not (failing v)] .&&. length (better Map.empty t vs) === length [() | (n, v) <- vs, not (failing v), Just e <- [Map.lookup n (entries t)], expected e]
  , testProperty "marks: every failure of a test that never passed gets one, and that of a test that has passed only by its name" $ \(Listed t) -> let new = marked (const True) (== "Cuts") t in
      conjoin [counterexample n (unexpected e === (unexpected (entries t Map.! n) && (worst (said e) || passed e /= "" && n /= "Cuts"))) | (n, e) <- Map.toList (entries new)]
  , testProperty "a table has only the first line of a message" $ once $ said (entries (ofRun later False [("Lists", Failed "exit 1: this\nand that")]) Map.! "Lists") === "exit 1: this"
  , testProperty "each test that is left out has its origin and a reason" $ once $ ioProperty $ (\s -> leftOut s === []) <$> readFile' "tests/left-out.tsv"
  , testProperty "a test is not left out without a reason" $ once $ map (length . leftOut) ["# a\nx\tan experiment\tcovered\tcheck.Lists\n", "x\tan experiment\t\t\n", "x\ty\n", "x\ta\tb\tc\nx\ta\tb\tc\n"] === [0, 1, 1, 1]
  , testProperty "a failure that is known beforehand is expected, whatever the table has, unless its value differs from that of GHC" $ \(Listed t) -> forAll verdicts $ \vs ->
      let given = Map.fromList [(n, "known") | (n, _) <- vs]; new = noted given (joined t (ofRun later False vs)) in length (wrong (\_ _ -> False) given t vs) === length [() | (_, Failed w) <- vs, worst w] .&&. conjoin [mark (entries new Map.! n) === "known" | (n, v) <- vs, failing v]
  , testProperty "the list of the known failures has a reason for each, and none twice" $ once $
      map (either (const 0) length . foreseen ["run"]) ["# a\nx.y\t*\tso\nx.z\t9.14.2\tso\nx.z\t9.12.5\tso\nrun.y\t*\tso\tfew\n", "x.y\t*\t\n", "x.y\tso\n", "x.y\t*\tso\nx.y\t9.14.2\tso\n", "run.y\t*\tso\n"] === [4 :: Int, 0, 0, 0, 0]
  , testProperty "a table has one line for each test, and two lines for one test are an error" $ once $ map (isLeft . table) ["a\t-\t*\nb\t-\t*\n", "a\t*\t-\nb\t-\t*\na\t-\t*\n"] === [False, True]
  , testProperty "without the line about the last run of all tests, a table has no time for such a run" $ once $ map (either (const ("no table", "")) (\t -> (whole t, partly t)) . table) ["", "a\t-\t*\n", "# test\tlast passed\n"] === [("", ""), ("", ""), ("", "")]
  , testProperty "a mark for a different reason than that of the failure is ignored where the table is shown" $ once $
      let t = ofRun later False [("Lists", Failed "b")]; marked' = t { entries = (\e -> e { mark = "a" }) <$> entries t } in
      [unexpected (entries (strays other given marked') Map.! "Lists") | other <- [(/=), \_ _ -> False], given <- [Map.empty, Map.fromList [("Lists", "a")]]] === [True, False, False, False]
  , testProperty "a table has no path of this machine" $ once $ placed [("/k/made", "MADE"), ("/k", "KIT"), ("", "HOME")] "error in /k/made/loop/One.hs, /k/checked/on" === "error in MADE/loop/One.hs, KIT/checked/on"
  , testProperty "if a test has both a pass and a failure, the failure counts" $ forAll (shuffle [("Cuts", Passed), ("Cuts", Failed "exit 1")]) $ \vs -> not (any passes (entries (ofRun later True vs)))
  , testProperty "a word selects a test by its name or by a complete first part of the name" $ once $
      map (`chosen` "loop.Board.kindOf") ["loop", "loop.Board", "loop.Board.kindOf", "loop.Bo", "Board", "loop.Board.kindOf.x"] === [True, True, True, False, False, False]
  , testProperty "a check without a pattern is refused, and so is a name that occurs twice" $ once $
      checks "# a\nzlib | zlib.* 0 wrong | runs.py zlib | cat\n" === Right [Check "zlib" "zlib.* 0 wrong" "runs.py zlib | cat"] .&&. all (either (const True) (const False) . checks) ["zlib | | runs.py\n", "zlib |  | runs.py\n", "zlib | 0 wrong\n", "zlib | 0 wrong | runs.py\nzlib | 0 wrong | runs.py zlib\n"]
  , testProperty "a condition is found in the output of a test" $ once $ map pass ["fine\n", "symbols: exit 0; 41 declarations; CONDITIONAL: on six claims\n  EqTake: fine\n"] === [Passed, PassedIf "on six claims"]
  , testProperty "the loop" $ once $ rows "loop" (unlines
      ["../checked/programs/Board.hs  [3 s]", "  kindOf: closed", "  onboard: refused: clause: too long", "  more: of it", "programs/Rope/Rope.hs  [1 s]", "  weight: closed: alone: beside", "", "closed 2 of 3 functions in 2 programs", "  above: closed"])
      === [("loop", "Board.kindOf", Passed), ("loop", "Board.onboard", Failed "refused: clause: too long"), ("loop", "Rope.weight", Passed)]
  , testProperty "the survey" $ once $ rows "nofib" "3 s, of which on the CPU 2 s\nreal/eff\tMain:f\tfunction\t\t\tx\nreal/eff\tMain:g\tfunction\ta|b\tc\t\nnofib\treal/smallpt.printed\tfailed\tno module\n" === [("nofib", "real/smallpt.printed", Failed "no module"), ("nofib", "real/eff.Main:f", Passed), ("nofib", "real/eff.Main:g", Failed "a|b; c")]
  , testProperty "a failure is expected only if it has the words of its line, and never if the script died" $ once $ let given = Map.fromList [("Move.queen", "so")] in
      [length (wrong (\_ _ -> False) given empty [("Move.queen", asForeseen pure ["weaker:"] v)]) | v <- [Failed "weaker: No at 1", Failed "refused: clause", Failed "refused: the loop: NameError", Passed]] === [0, 1, 1, 0]
        .&&. length (wrong (\_ _ -> False) given empty [("Move.queen", asForeseen pure [""] (Failed w)) | w <- ["refused: clause", "refused: the loop: NameError"]]) === 1
  , testProperty "a failure for which the script gives the reason" $ once $ rows "many" "many\tAgain.late\tfailed\tpasses all\texpected: only slower\nmany\tAgain.twice\tnone\t300 s\t\n1 rows of many\n"
      === [("many", "Again.late", Foreseen "only slower" "passes all"), ("many", "Again.twice", Failed "no answer: 300 s")]
  , testProperty "the common form" $ once $ rows "many" "begin\nmany-programs\tList.append\tpassed\t\nmany-claims\tList.p_len\tfailed\tidle\nmany: 2 tests\n" === [("many-programs", "List.append", Passed), ("many-claims", "List.p_len", Failed "idle")]
  , testProperty "matrix: each cell of a step has one verdict, and a pass needs enough compared values" $ once $
      answered [] runs lift (Just ["a", "b"]) Nothing (answer ["run\tLift.a\tpassed\t5 calls", "run\tLift.b\tpassed\t4 calls: 9 asked"] 2) === Right (Map.fromList [("a", Passed), ("b", Failed "too few are compared: 4, and the least is 5")])
      .&&. answered [] runs lift (Just ["a"]) Nothing (answer ["run\tLift.a\tpassed\tall 2 values"] 1) === Right (Map.fromList [("a", Passed)])
      .&&. answered [] runs lift (Just ["a"]) Nothing (answer ["run\tLift.a\tpassed\tall 0 values the same; 3 calls throw on both sides"] 1) === Right (Map.fromList [("a", Failed "too few are compared: 0, and the least is 5")])
      .&&. answered [] runs lift (Just ["a"]) Nothing (answer ["run\tLift.a\tpassed\tfine"] 1) === Right (Map.fromList [("a", Failed "too few are compared: fine, and the least is 5")])
  , testProperty "matrix: no pass counts if the step fails, stops early, has no verdict for a cell, or has one for another name" $ once $ let ok = "run\tLift.a\tpassed\t9 calls" in
      all (\(cs, end, said') -> isLeft (answered [] runs lift (Just cs) end said'))
        [(["a"], Just "exit 1", answer [ok] 1), (["a"], Nothing, ok ++ "\n"), (["a"], Nothing, answer [ok] 2), (["a", "b"], Nothing, answer [ok] 1), ([], Nothing, answer [ok] 1), (["a"], Nothing, answer [ok, ok] 2), (["a"], Nothing, "")]
  , testProperty "matrix: a field of a record is not a cell, a definition without a signature is one, and the kinds have to agree with the Core" $ once $
      let m = "module M where\ndata R = R { called, saying :: String, many :: Int } | S { other :: Int -> Int }\nf x = x\nc = 1\ng :: Int\ng = 2\n" in
      Matrix.selectors m === ["called", "saying", "many", "other"] .&&. map fst (Matrix.signed "foreign import ccall unsafe \"stdlib.h labs\" distance :: Int -> Int\n") === ["distance"] .&&. kinds Map.empty m === [("g", Constant), ("c", Constant), ("f", Function)]
      .&&. answered ["called"] runs lift (Just ["a"]) Nothing (answer ["run\tLift.a\tpassed\t9", "run\tLift.called\tpassed\t9"] 2) === Right (Map.fromList [("a", Passed)])
      .&&. map (length . Matrix.otherKinds m (kinds Map.empty m)) ["g\tconstant\nc\tfunction\n", "g\tfunction\n"] === [0, 1]
  , testProperty "matrix: a file belongs to the last line that matches it; a file without a line, a wrong number and a name that occurs twice are reported" $ once $
      let texts = Map.fromList [(f, "import Test.Tasty\n") | f <- ["p/A.hs", "p/B.hs", "q/A.hs", "q/r/C.hs"]]; ruled t = snd (Matrix.codes (Map.fromList [("A.hs", t)]) Map.empty "none | refused RULES | 1 | A.hs\n"); says l w = any (w `isInfixOf`) (snd (Matrix.codes texts Map.empty l)) in
      map (length . ruled) ["{-# RULES #-}", "a = 1"] === [0, 1] .&&. Matrix.codes texts Map.empty "program | - | 1 | p/*.hs\ncustomer+hardening | q/ | 2 | q/*.hs q/*/*.hs\nnone | needs Test.Tasty | 1 | p/B.hs\n" === ([Code ["program"] "A" "p/A.hs", Code ["customer", "hardening"] "q/A" "q/A.hs", Code ["customer", "hardening"] "q/C" "q/r/C.hs"], [])
      .&&. counterexample "gone" (says "program | - | 1 | p/Z.hs\n" "p/Z.hs is not there" && not (says "program | - | 1 | $MADE/Z.hs\n" "is not there"))
      .&&. counterexample "home" (says "program | - | 2 | p/*.hs\nprogram | q/ | 1 | q/*.hs\n" "q/r/C.hs has no line in the list") .&&. counterexample "number" (says "program | - | 3 | p/*.hs\n" "2 files, and the list says 3")
      .&&. counterexample "class" (all (`says` "no class of a spec") ["codes | - | 2 | p/*.hs\n", "program+customer | - | 2 | p/*.hs\n", "customer+customer | - | 2 | p/*.hs\n"])
      .&&. counterexample "twice" (says "program | - | 2 | p/*.hs\nprogram | - | 2 | q/*.hs q/*/*.hs\n" "two rows of the name A") .&&. counterexample "nothing" (says "program | x/ | 1 | x/*.hs\n" "0 files, and the list says 1")
      .&&. counterexample "reason" (says "none | needs GHC.Plugins | 1 | p/A.hs\n" "does not import GHC.Plugins" && says "none | needs Data.List | 1 | p/A.hs\n" "is not a reason to have no row" && says "none | serves Z | 1 | p/A.hs\n" "there is no row Z")
  , testProperty "matrix: names with a signature are found, also several names in one signature and a signature on several lines, and so are their kinds behind newtypes" $ once $
      kinds (Matrix.opened "type Parser = StateT [Natural] Maybe\n") (unlines
        ["module M where", "-- f :: Int", "{- g :: Int", "-}", "a, b,", "  c :: [Natural]", "a = [1]", "next :: Parser Natural", "newtype Step a = Step { first_ :: [a] -> a }", "step :: Step Int", "(<+>) :: Int", "  -> Int -> Int"
        , "main :: IO ()", "say :: String -> IO ()", "h :: forall a. (Eq a, Show a) => a -> (Int -> Int)", "k :: (Int, Int -> Int)", "k = (w, w) where", "  w :: Int -> Int", "s = \"-- x\"; t :: Int"
        , "u :: forall a -> Int -> Int", "v :: forall (f :: Type -> Type) -> Int", "x :: forall (f :: Type -> Type) a. f a -> Int"])
      === [("a", Constant), ("b", Constant), ("c", Constant), ("next", Function), ("step", Function), ("<+>", Function), ("main", Io), ("say", Io), ("h", Function), ("k", Constant), ("u", Function), ("v", Constant), ("x", Function), ("s", Constant)]
  , testProperty "matrix: names without a signature are found, also an operator that is defined between its arguments" $ once $
      kinds Map.empty "{-# OPTIONS_GHC -fx=1 #-}\nx <+> y = x\n(x, y) `both` _ = y\n(<->) = (<+>)\nf (-1) ~(a :| _) !n k@(Just _) 12# = n\nc | True = 1\ninstance A B where\n  z = 1\n(p, q) = (1, 2)\n" === [("<+>", Function), ("<->", Constant), ("both", Function), ("c", Constant), ("f", Function)]
  , testProperty "matrix: a cell that needs something that has not been written is a hole" $ once $ let fs = Facts ["f"] [] ["p_a"] ["wrongOne"] ["free"] ["g"] [] ["g"] Map.empty; ns = [("f", Function), ("g", Function), ("c", Constant)]; of' w = cells fs ns (Step "*" "x" w 0 "") in
      map of' [["function"], ["function?theorem", "constant?theorem"], ["property", "function~property"], ["function~version"], ["constant?never"], ["theorem"], ["allowed", "function~settled"]]
      === [[Cell "f" False, Cell "g" False], [Cell "c" True, Cell "f" False, Cell "g" True], [Cell "f" True, Cell "p_a" False], [Cell "f" True, Cell "g" True], [Cell "c" True], [Cell "f" False], [Cell "f" True, Cell "free" False]]
  , testProperty "matrix: holes.tsv has the number and a hash of the holes, and a hole belongs to the line with the longest name that fits" $ once $
      let hs = either error id (Matrix.holes ("# a\nproof\tloop/\t" ++ mark' ["loop/A.x"] ++ "\tso\nproof\tloop/B\t" ++ mark' ["loop/B.y"] ++ "\tso too\n")); wrongs = length . snd . held (const ["customer"]) hs in
      map wrongs [[("proof", "loop/A", "x"), ("proof", "loop/B", "y")], [("proof", "loop/A", "z"), ("proof", "loop/B", "y")], [("proof", "loop/A", "x")], [("proof", "loop/A", "x"), ("proof", "loop/B", "y"), ("run", "loop/A", "x")]] === [0, 1, 1, 1]
  , testProperty "matrix: the holes of a row belong to the line of the row, or else to that of the longest prefix, of its class, or of all rows" $ once $
      let line w = "proof\t" ++ w ++ "\t0\tso\n"; at' ws = [where' h | (h, _ : _) <- fst (held (\r -> [if r == "Gcd" then "customer" else "program"]) (either error id (Matrix.holes (concatMap line ws))) [("proof", "Gcd", "x")])] in
      [at' ws | ws <- [["*", "customer", "Gcd"], ["*", "customer", "program"], ["program", "*"], ["program"]]] === [["Gcd"], ["customer"], ["*"], []]
  , testProperty "matrix: a program has the classes of the specs about it, and each of its properties counts in the class of its spec" $ once $
      let { a = Code ["customer", "hardening"] "A" "checked/programs/A.hs"; props = [Code [k] ("props/" ++ m ++ "Props") ("checked/properties/" ++ m ++ "Props.hs") | (k, m) <- [("customer", "A"), ("hardening", "B")]]
          ; texts = Map.fromList [("checked/programs/A.hs", "f :: Int -> Int\nf x = x\n"), ("checked/properties/of.sh", "B A\n"), ("checked/properties/AProps.hs", "p_one :: Say\np_one = f 1\n"), ("checked/properties/BProps.hs", "p_two :: Say\np_two = f 2\n")]
          ; wrongs p k = Matrix.misplaced texts (p : k); fs = Matrix.facts texts (a : props) a
          ; columns = Matrix.chart [(("customer", "programs"), [a]), (("hardening", "programs"), [a])] ["run", "property"] (\_ n -> Map.lookup n (origin fs)) (\_ s -> Just (cells fs [("f", Function)] (Step "*" s [if s == "run" then "function" else s] 0 ""))) (\_ _ _ -> Nothing) } in
      wrongs a props === [] .&&. map (\t -> length (Matrix.misplaced (Map.insert "tests/outside.tsv" t (Map.insert "checked/proofs.list" "a A f\n" texts)) (a : props))) ["# a line\nA.f\t1:ab\tso\n", "A.g\t1:ab\tso\nA.f\t1:ab\tso\nA.f\t2:cd\tso\n"] === [0, 2] .&&. map length [wrongs a { class' = ["customer"] } props, wrongs a { class' = ["program"] } [], wrongs a [], wrongs a (map (\p -> p { class' = ["program"] }) props), wrongs a { row = "C", file = "checked/programs/C.hs", class' = ["program"] } props] === [1, 0, 1, 3, 2]
      .&&. drop 3 columns === [["run", "1?", "0"], ["property", "1?", "1?"]]
  , testProperty "matrix: a wrong version belongs to the function whose text it changes, and to none if it changes an instance; a property is about the names that it does not bind" $ once $
      let { a = Code ["hardening"] "A" "checked/programs/A.hs"; p = Code ["hardening"] "props/AProps" "checked/properties/AProps.hs"
          ; program = unlines ["f :: Int -> Int", "f x = z", "-- a remark", "  where z = x", "instance Eq T where", "  a == b = True", "(<+>), g, h :: Int -> Int -> Int", "x <+> y = x", "x `g` y = y", "h 0 _ = 1", "h x y = 2", "bare z = 3"]
          ; props = unlines ["p_one :: (Int -> Int) -> Say", "p_one f = f 1", "p_two :: Say", "p_two = all_ (\\h -> is (h == 1 <+> 2))", "p_three :: Say", "p_three = is (let (x, h) = g 1 2 in x)", "p_four :: Say", "p_four = do { h <- g 1 2; h + bare 1 }"]
          ; changed' at' = changed (Matrix.facts (Map.fromList [("checked/programs/A.hs", program), ("checked/properties/AProps.hs", props), ("checked/properties/wrong/A.txt", "w\t" ++ at' ++ "\tx\n")]) [a, p] a) } in
      map changed' ["z = x", "a == b = True", "@8:x", "@9:y", "h x y = 2", "f x = z", "z = 3"] === [["f"], [], ["<+>"], ["g"], ["h"], ["f"], ["bare"]]
      .&&. named (Matrix.facts (Map.fromList [("checked/programs/A.hs", program), ("checked/properties/AProps.hs", props)]) [a, p] a) === ["<+>", "g", "bare"]
  , testProperty "matrix: a property is about the functions that it uses, also in a guard or a generator, but not about a helper of its module or a name in a pattern; a line `fixed` counts only for those functions" $ once $
      let { a = Code ["hardening"] "A" "checked/programs/A.hs"; p = Code ["hardening"] "props/AProps" "checked/properties/AProps.hs"
          ; program = unlines ["both, less, more, other, size, used, x, z :: Int -> Int", "both a = a"]
          ; props = unlines ["-- fixed: used: so", "-- fixed: other: so", "size :: Int -> Int", "size = id", "p_one :: Say", "p_one = is [x + z | (x, _) <- used 1, z <- size 2]", "p_two :: Say", "p_two = is (if | less 1 -> True | both 2 -> False)", "p_three :: Int -> Say", "p_three x | more x, z <- x = is z"]
          ; fs = Matrix.facts (Map.fromList [("checked/programs/A.hs", program), ("checked/properties/AProps.hs", props)]) [a, p] a } in
      (named fs, settled fs) === (["both", "less", "more", "used"], ["used"])
  , testProperty "matrix: if a module is not printed no cell counts, and the message is that of GHC" $ once $
      map (either id (const "")) [answered [] runs lift (Just ["a"]) Nothing (answer ["run\tLift.printed\tfailed\tGHC: no parse"] 1)] === ["the module is not printed: GHC: no parse"]
  , testProperty "a tier leaves out what its list says, except for what is named beside the tier" $ once $
      let { list = "smoke run.Lift\nci run\nci loop\nfull run.nofib/\n"; asked w = [t | t <- ["run.Lift.f", "run.nofib/a/b.M:f", "run.nofibs.f", "loop.Lift.f"], meant (asWords list w) t] } in
      [t | t <- ["run.nofib/a/b.M:f", "run.nofib/c/d.M:g"], meant (asWords list ["ci", "run.nofib/a/b"]) t] === ["run.nofib/a/b.M:f"] .&&.
      map asked [["smoke"], ["ci"], ["ci", "run.nofib/a/b"], ["run"], ["full"]] === [["run.Lift.f"], ["run.Lift.f", "run.nofibs.f", "loop.Lift.f"], ["run.Lift.f", "run.nofib/a/b.M:f", "run.nofibs.f", "loop.Lift.f"], ["run.Lift.f", "run.nofib/a/b.M:f", "run.nofibs.f"], ["run.Lift.f", "run.nofib/a/b.M:f", "run.nofibs.f", "loop.Lift.f"]]
  , testProperty "matrix: a mark covers all the kinds of refusal for which it was given, however long the words are" $ once $
      let { rs = [Refusal "take" "loop" "library|loop|", Refusal "take" "type" "type|*|", Refusal "take" "module" "the linker: * is not printed"]; long = "the linker: " ++ replicate 120 'm' ++ " is not printed"
          ; mark100 w = said (entries (ofRun later False [("Lists", Failed (kindly rs "take" w))]) Map.! "Lists") } in
      map (uncurry (moved rs "take")) [("library|loop|a", "library|loop|b"), ("library|loop|a", "type|x|"), ("library|loop|a; type|x|", "type|y|"), ("library|loop|a", "something else"), ("by its name", "type|x|"), ("library|loop|a", "library|loop|b; other|x|"), ("by its name", "by its name")]
        === [False, True, False, True, True, True, False]
      .&&. map (moved rs "take" (mark100 long)) [long, "library|loop|b", "weaker"] === [False, True, True] .&&. moved rs "take" (mark100 "library|loop|a; type|x|") "type|y|; library|loop|b" === False
      .&&. (let { many = [Refusal "take" (replicate 60 c) [c, '|'] | c <- "xyz"]; mark2 = said (entries (ofRun later False [("Lists", Failed (kindly many "take" "x|a; y|b"))]) Map.! "Lists") } in map (moved many "take" mark2) ["y|c", "x|a; y|b; z|c", "z|c"]) === [False, True, True]
  , testProperty "matrix: a value different from that in GHC has no kind, whatever else the failure says, and a refusal has a kind only if each of its parts has one" $ once $
      let { rs = [Refusal "run" "weaker" "weaker, *", Refusal "take" "loop" "library|loop|"]; weak = "weaker, it throws: f 1"; other = "different by name: f 2" } in
      map (kindly rs "run") [weak, weak ++ "; and " ++ other, weak ++ "; and more", other] === ["{weaker} " ++ weak, other ++ "; and " ++ weak, weak ++ "; and more", other]
      .&&. map (kindly rs "take") ["library|loop|a; library|loop|b", "library|loop|a; more", "no parse; more"] === ["{loop} library|loop|a; library|loop|b", "library|loop|a; more", "no parse; more"]
  , testProperty "a line of expected.tsv excuses a failure only if each part of the failure contains words of that line" $ once $
      let said' = asForeseen (reasons "run") ["throws", "no end"] . Failed; same w = said' w === Failed w; another w = counterexample w (worst (case said' w of { Failed x -> x; _ -> "" })) in
      conjoin [same "it throws", same "it throws; and no end: 3"] .&&. conjoin [another "it throws; and different: 3", another "different: 3"]
  , testProperty "matrix: a failure of another kind than its mark is red, and `expect` with the name of the test marks it with the new kind" $ once $
      let { rs = [Refusal "take" "loop" "library|loop|", Refusal "take" "type" "type|*|"]; w = kindly rs "take" "type|x|"; red t = length (wrong (moved rs "take") Map.empty t [("Lists", Failed w)])
          ; t0 = marked (const True) (const False) (ofRun (stampOf 1) True [("Lists", Failed (kindly rs "take" "library|loop|a"))]); t1 = t0 `joined` ofRun (stampOf 2) True [("Lists", Failed w)] } in
      [red t0, red (marked (const True) (const False) t1), red (marked (const False) (== "Lists") t1)] === [1, 1, 0]
  , testProperty "matrix: a name that has a theorem and that `take` refuses is a contradiction" $ once $
      let fs = Facts ["f", "g", "h", "l"] ["l"] [] [] [] [] [] [] Map.empty; at' _ s n = Map.lookup (s, n) (Map.fromList [(("take", "f"), Entry later "" "" ""), (("take", "g"), Entry "" later "a ring" "a ring"), (("take", "k"), Entry "" later "" ""), (("loop", "k"), Entry later "" "" ""), (("loop", "f"), Entry later "" "" ""), (("loop", "m"), Entry later "" "" ""), (("take", "m"), Entry "" later "" "library|library loop without a hand file|a"), (("take", "l"), Entry "" later "" "")]) in
      Matrix.against [Refusal "take" "a loop" "library|library loop without a hand file|"] [(lift, ["f", "g", "h", "k", "l", "m"], fs)] at' === ["Lift.g: it has a theorem, and `take` says that the kit does not support it: a ring", "Lift.k: it closes in `loop`, and `take` says that the kit does not support it: "]
  , testProperty "matrix: the line of a step for some rows takes precedence over the line for all rows" $ once $ let ss = either error id (Matrix.steps "* | ok | theorem | 5 | c\nprops/ | ok | - | - | why\n") in
      map (\r -> wants <$> stepOf ss (Code ["program"] r "") "ok") ["Lift", "props/LiftProps"] === [Just ["theorem"], Just []]
  , testProperty "matrix: each step has a line for all rows, each kind of refusal is recognised by its words, and a function in IO is recognised by its line in a table" $ once $ ioProperty $ do
      ss <- either error id . Matrix.steps <$> readFile' "tests/steps.list"; rs <- either error id . Matrix.refusals <$> readFile' "tests/refusals.list"
      pure (conjoin [counterexample n (n `elem` [step s | s <- ss, for' s == "*"]) | n <- map step ss]
        .&&. conjoin [counterexample (called r) (refusedAs rs (of' r) (saying r) === [called r]) | r <- rs]
        .&&. map (Matrix.ofIO rs . (\w -> said (entries (ofRun later False [("Lists", Failed (kindly rs "take" w))]) Map.! "Lists")))
               ["type|class|Eq; library|library loop without a hand file|a; linker|IO and state|its type; ring|functions in a ring|b; end|has no end|c", "linker|IO and state|IORef; type|class|Eq", "linker|IO and state|its type"] === [True, False, True])
  , testProperty "DEVELOPING names every test of faults.list, and only checks and planted faults that are in a list" $ once $ ioProperty $ do
      page <- readFile' "DEVELOPING.md"; [cs, fs] <- mapM (fmap (either error (map (\(Check n _ _) -> n)) . checks) . readFile') ["checked/checks.list", "tests/faults.list"]
      let there = onPage page; both = map ("check." ++) cs ++ map ("fault." ++) fs
      pure ([n | n <- there, n `notElem` both] === [] .&&. [n | n <- both, "fault." `isPrefixOf` n, n `notElem` there] === [] .&&. length there > 60)
  , testProperty "the tests that a page names include those without the kind in the first cell of a table" $ once $
      onPage "| `check.A`, `b-c` | `d` |\n| `make.kit` | x |\nrun `t fault.E/ law` and MADE/check.out\n" === ["check.A", "check.b-c", "fault.E"]
  , testProperty "a message that is too long is cut" $ \s -> let t = ofRun later True [("Cuts", Failed s)] in all ((<= 300) . length) (drop 2 (lines (text t))) .&&. ("Cuts\t" `isPrefixOf` last (lines (text t))) .&&. table (text t) === Right t
  ]
