-- From compiler/GHC/Cmm/Switch.hs of the Glasgow Haskell Compiler, Copyright
-- 2002, The University Court of the University of Glasgow, under the license in
-- LICENSES/GHC.txt.
-- Changed for Prattle: lists of pairs instead of `Data.Map`, numbers instead of
-- labels, `error` instead of panics, fewer functions and shorter comments.
-- `planFor` and `fromCases` are new.

-- | How GHC lays out a `case` over numbers: as a tree of comparisons with dense
-- jump tables in the leaves.
module SwitchPlan where

import Numeric.Natural (Natural)

type Label = Natural

-- | The label for each value, in ascending order of the values, with each value
-- once.
type Branches = [(Integer, Label)]

-- | A jump table may have at most this many consecutive values without a
-- branch; where there are more, it is split.
maxJumpTableHole :: Integer
maxJumpTableHole = 7

-- | A table with at most this many entries is replaced by comparisons.
minJumpTableSize :: Int
minJumpTableSize = 5

-- | Whether the value is signed, its range, the default label, and the
-- branches. Without a default, nothing is said about values without a branch.
data SwitchTargets = SwitchTargets Bool (Integer, Integer) (Maybe Label) Branches

-- | Removes entries that are outside the range or equal to the default, and the
-- default if all values have an entry.
mkSwitchTargets :: Bool -> (Integer, Integer) -> Maybe Label -> Branches -> SwitchTargets
mkSwitchTargets signed range@(lo, hi) mbdef ids = SwitchTargets signed range mbdef' ids'
  where
    ids' = dropDefault $ restrict ids
    mbdef'
      | defaultNeeded = mbdef
      | otherwise = Nothing
    restrict = restrictMap (lo, hi)
    dropDefault
      | Just l <- mbdef = filter ((/= l) . snd)
      | otherwise = id
    defaultNeeded = fromIntegral (length ids') /= hi - lo + 1

data SwitchPlan
  = Unconditionally Label
  | IfEqual Integer Label SwitchPlan
  | IfLT Bool Integer SwitchPlan SwitchPlan
  | JumpTable SwitchTargets

createSwitchPlan :: SwitchTargets -> SwitchPlan
-- one branch
createSwitchPlan (SwitchTargets _signed _range (Just defLabel) m)
  | [(x, l)] <- m
  = IfEqual x l (Unconditionally defLabel)
-- exactly two values, as for `Bool`
createSwitchPlan (SwitchTargets _signed (lo, hi) Nothing m)
  | [(x1, l1), (_x2, l2)] <- m
  , hi - lo == 1
  = IfEqual x1 l1 (Unconditionally l2)
-- two branches and a default: the range is not tested
createSwitchPlan (SwitchTargets _signed _range (Just defLabel) m)
  | [(x1, l1), (x2, l2)] <- m
  = IfEqual x1 l1 (IfEqual x2 l2 (Unconditionally defLabel))
createSwitchPlan (SwitchTargets signed range mbdef m) = plan
  where
    pieces = concatMap breakTooSmall $ splitAtHoles maxJumpTableHole m
    flatPlan = findSingleValues $ mkFlatSwitchPlan signed mbdef range pieces
    plan = buildTree signed $ flatPlan

-- ---- step 1: splitting at large holes

splitAtHoles :: Integer -> Branches -> [Branches]
splitAtHoles _ [] = []
splitAtHoles holeSize m = map (\range -> restrictMap range m) nonHoles
  where
    holes = filter (\(l, h) -> h - l > holeSize) $ zip (map fst m) (tail (map fst m))
    nonHoles = reassocTuples lo holes hi
    (lo, _) = head m
    (hi, _) = last m

-- ---- step 2: no small jump tables

breakTooSmall :: Branches -> [Branches]
breakTooSmall m
  | length m > minJumpTableSize = [m]
  | otherwise = [[(k, v)] | (k, v) <- m]

-- ---- step 3: the default between the pieces

-- | Plans with a number between each two of them: in [plan1, n, plan2], plan1
-- is for the values below n, and plan2 for the others.
type FlatSwitchPlan = SeparatedList Integer SwitchPlan

mkFlatSwitchPlan :: Bool -> Maybe Label -> (Integer, Integer) -> [Branches] -> FlatSwitchPlan
-- without a default it can branch at the least value of each piece
mkFlatSwitchPlan _ Nothing _ [] = error "mkFlatSwitchPlan with nothing left to do"
mkFlatSwitchPlan signed Nothing _ (m : ms) =
  (mkLeafPlan signed Nothing m, [(fst (head m'), mkLeafPlan signed Nothing m') | m' <- ms])
-- with one, there are parts between the pieces that go to the default
mkFlatSwitchPlan signed (Just l) r ms = let ((_, p1) : ps) = go r ms in (p1, ps)
  where
    go (lo, hi) []
      | lo > hi = []
      | otherwise = [(lo, Unconditionally l)]
    go (lo, hi) (m : ms)
      | lo < min = (lo, Unconditionally l) : go (min, hi) (m : ms)
      | lo == min = (lo, mkLeafPlan signed (Just l) m) : go (max + 1, hi) ms
      | otherwise = error "mkFlatSwitchPlan"
      where
        min = fst (head m)
        max = fst (last m)

mkLeafPlan :: Bool -> Maybe Label -> Branches -> SwitchPlan
mkLeafPlan signed mbdef m
  | [(_, l)] <- m = Unconditionally l
  | otherwise = JumpTable $ mkSwitchTargets signed (min, max) mbdef m
  where
    min = fst (head m)
    max = fst (last m)

-- ---- step 4: one test for equality instead of two comparisons

-- | Finds three consecutive jumps where the outer two have the same target and
-- the middle one is for a single value.
findSingleValues :: FlatSwitchPlan -> FlatSwitchPlan
findSingleValues (Unconditionally l, (i, Unconditionally l2) : (i', Unconditionally l3) : xs)
  | l == l3 && i + 1 == i'
  = findSingleValues (IfEqual i l2 (Unconditionally l), xs)
findSingleValues (p, (i, p') : xs) = (p, i) `consSL` findSingleValues (p', xs)
findSingleValues (p, []) = (p, [])

-- ---- step 5: a balanced tree

buildTree :: Bool -> FlatSwitchPlan -> SwitchPlan
buildTree _ (p, []) = p
buildTree signed sl = IfLT signed m (buildTree signed sl1) (buildTree signed sl2)
  where
    (sl1, m, sl2) = divideSL sl

-- ---- non-empty lists with a separator between elements

type SeparatedList b a = (a, [(b, a)])

consSL :: (a, b) -> SeparatedList b a -> SeparatedList b a
consSL (a, b) (a', xs) = (a, (b, a') : xs)

divideSL :: SeparatedList b a -> (SeparatedList b a, b, SeparatedList b a)
divideSL (_, []) = error "divideSL: Singleton SeparatedList"
divideSL (p, xs) = ((p, xs1), m, (p', xs2))
  where
    (xs1, (m, p') : xs2) = splitAt (length xs `div` 2) xs

-- ---- other functions

restrictMap :: (Integer, Integer) -> Branches -> Branches
restrictMap (lo, hi) = filter (\(k, _) -> lo <= k && k <= hi)

-- | From a, [(b, c), (d, e)] and f it builds [(a, b), (c, d), (e, f)].
reassocTuples :: a -> [(a, a)] -> a -> [(a, a)]
reassocTuples initial [] last = [(initial, last)]
reassocTuples initial ((a, b) : tuples) last = (initial, a) : reassocTuples b tuples last

-- | The plan for cases in any order. It throws if no case is left and there is
-- no default, or if the range is empty.
planFor :: Bool -> (Integer, Integer) -> Maybe Label -> [(Integer, Label)] -> SwitchPlan
planFor signed range mbdef cases = createSwitchPlan (mkSwitchTargets signed range mbdef (fromCases cases))

-- | If there are several cases for one value, the last one is used.
fromCases :: [(Integer, Label)] -> Branches
fromCases = foldl' (\m (k, l) -> put k l m) []
  where
    put k l [] = [(k, l)]
    put k l ((j, l') : m) = case compare k j of { LT -> (k, l) : (j, l') : m; EQ -> (k, l) : m; GT -> (j, l') : put k l m }
