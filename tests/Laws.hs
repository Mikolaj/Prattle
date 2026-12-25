-- | Properties of the pure functions here. A fault in the list of results would
-- hide what the other tests find.
module Laws (laws) where

import Data.List (isPrefixOf)
import Data.Map.Strict qualified as Map
import Ledger
import Output
import System.IO (readFile')
import Test.Tasty
import Test.Tasty.QuickCheck

-- | A table as runs and people produce it, with few names and few times, so
-- that these often coincide.
newtype Listed = Listed Table deriving Show
instance Arbitrary Listed where
  arbitrary = Listed <$> (Table <$> stamp <*> (Map.fromList <$> listOf ((,) <$> test <*> entry)))
   where
    stamp = frequency [(1, pure ""), (4, stampOf <$> choose (1, 5))]
    entry = do (p, f) <- (,) <$> stamp <*> stamp; x <- words'; Entry p f x <$> (if f == "" then pure "" else words' `suchThat` (\w -> w /= "" || x == "" || p > f))
  shrink (Listed (Table w es)) = [Listed (Table w (Map.delete n es)) | n <- Map.keys es]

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
  , testProperty "a run is red if a test fails unexpectedly or has a different value than GHC" $ \(Listed t) -> forAll verdicts $ \vs ->
      length (wrong Map.empty t vs) === length [() | (n, Failed w) <- vs, worst w || maybe True (\e -> passes e || mark e == "") (Map.lookup n (entries t))]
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
      let given = Map.fromList [(n, "known") | (n, _) <- vs]; new = noted given (joined t (ofRun later False vs)) in length (wrong given t vs) === length [() | (_, Failed w) <- vs, worst w] .&&. conjoin [mark (entries new Map.! n) === "known" | (n, v) <- vs, failing v]
  , testProperty "the list of the known failures has a reason for each, and none twice" $ once $
      map (either (const 0) length . foreseen) ["# a\nx.y\t*\tso\nx.z\t9.14.2\tso\nx.z\t9.12.5\tso\n", "x.y\t*\t\n", "x.y\tso\n", "x.y\t*\tso\nx.y\t9.14.2\tso\n"] === [3 :: Int, 0, 0, 0]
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
  , testProperty "a failure for which the script gives the reason" $ once $ rows "many" "many\tAgain.late\tfailed\tpasses all\texpected: only slower\nmany\tAgain.twice\tnone\t300 s\t\n1 rows of many\n"
      === [("many", "Again.late", Foreseen "only slower" "passes all"), ("many", "Again.twice", Failed "no answer: 300 s")]
  , testProperty "the common form" $ once $ rows "many" "begin\nmany-programs\tList.append\tpassed\t\nmany-claims\tList.p_len\tfailed\tidle\nmany: 2 tests\n" === [("many-programs", "List.append", Passed), ("many-claims", "List.p_len", Failed "idle")]
  , testProperty "a message that is too long is cut" $ \s -> let t = ofRun later True [("Cuts", Failed s)] in all ((<= 200) . length) (drop 2 (lines (text t))) .&&. ("Cuts\t" `isPrefixOf` last (lines (text t))) .&&. table (text t) === Right t
  ]
