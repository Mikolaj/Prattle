-- Copyright 2026 Anthropic PBC
-- SPDX-License-Identifier: Apache-2.0
-- Changed for Prattle: `by_halves` of
-- rattle/examples/ray_tracer/ordinary/src/search.rt of Rattle and what it calls
-- there, in ties.rt and in ray_tracer/optics, rewritten in Haskell, with loops
-- as functions over lists; `findInCopies` and `moved` are new.

-- | A search for two things in a scene that overlap, are flush and look
-- different. The list is split in two until few things are left, and then all
-- pairs are tried.
module SceneFight where

data Point = Point
  { px :: Int
  , py :: Int
  , pz :: Int
  }

data Color = Color
  { red :: Int
  , green :: Int
  , blue :: Int
  }

-- | A ball by its centre and radius, a block by its lowest and highest corner.
data Shape
  = Ball Point Int
  | Block Point Point

data Thing = Thing
  { shape :: Shape
  , color :: Color
  , gloss :: Int
  , glow :: Color
  }

-- | Two things that are visible at the same place: which of them one sees is
-- chance.
data Flaw = ZFighting Shape Shape

data Axis = X | Y | Z

-- | A plane across an axis.
data Cut = Cut Axis Int

-- | Two things that fight overlap, so both are on at least one side of each
-- cut. The first number limits how deep the cuts may be nested.
findFight :: Int -> [Thing] -> Either Flaw ()
findFight depth things
  | depth == 0 || length things <= 12 = checkPairs things
  | otherwise = case chooseCut things of
      Nothing -> checkPairs things
      Just cut -> do
        findFight (depth - 1) (side cut False things)
        findFight (depth - 1) (side cut True things)

-- | Tries all pairs, including a thing with itself.
checkPairs :: [Thing] -> Either Flaw ()
checkPairs things = go things things
  where
    go [] _ = Right ()
    go (_ : as) [] = go as things
    go (a : as) (b : bs)
      | fight a b = Left (ZFighting (shape a) (shape b))
      | otherwise = go (a : as) bs

-- | The things that reach one side of a cut, or the other.
side :: Cut -> Bool -> [Thing] -> [Thing]
side _ _ [] = []
side cut@(Cut axis place) isAbove (thing : things)
  | reaches = thing : side cut isAbove things
  | otherwise = side cut isAbove things
  where
    (start, end) = extent axis (shape thing)
    reaches = if isAbove then place < end else start < place

-- | Midway between the two things that are furthest apart on some axis, unless
-- all things overlap.
chooseCut :: [Thing] -> Maybe Cut
chooseCut things = go [X, Y, Z] Nothing 0
  where
    go [] best _ = best
    go (axis : axes) best widest
      | gap >= widest = go axes (Just (Cut axis middle)) gap
      | otherwise = go axes best widest
      where
        (firstEnd, lastStart) = extremes axis things
        gap = lastStart - firstEnd
        middle = (firstEnd + lastStart) `quot` 2

-- | The first end and the last start.
extremes :: Axis -> [Thing] -> (Int, Int)
extremes axis = go 2147483647 (-2147483648)
  where
    go firstEnd lastStart [] = (firstEnd, lastStart)
    go firstEnd lastStart (thing : things) = go (min firstEnd end) (max lastStart start) things
      where
        (start, end) = extent axis (shape thing)

coordinate :: Axis -> Point -> Int
coordinate X = px
coordinate Y = py
coordinate Z = pz

-- | The start and the end. A ball counts as one cell at its centre.
extent :: Axis -> Shape -> (Int, Int)
extent axis (Ball center _) = (coordinate axis center, coordinate axis center + 1)
extent axis (Block low high) = (coordinate axis low, coordinate axis high)

overlapAlong :: Shape -> Shape -> Axis -> Bool
overlapAlong a b axis = max startA startB < min endA endB
  where
    (startA, endA) = extent axis a
    (startB, endB) = extent axis b

overlap :: Shape -> Shape -> Bool
overlap a b = overlapAlong a b X && overlapAlong a b Y && overlapAlong a b Z

-- | Whether two balls have the same radius, or two blocks have the same start
-- or the same end on some axis.
areFlush :: Shape -> Shape -> Bool
areFlush (Ball _ r) (Ball _ s) = r == s
areFlush (Block p q) (Block r s) =
  px p == px r || py p == py r || pz p == pz r
    || px q == px s || py q == py s || pz q == pz s
areFlush _ _ = False

sameColor :: Color -> Color -> Bool
sameColor a b = red a == red b && green a == green b && blue a == blue b

-- | Whether two things overlap and are flush but do not look the same.
fight :: Thing -> Thing -> Bool
fight a b =
  overlap (shape a) (shape b)
    && areFlush (shape a) (shape b)
    && not (sameColor (color a) (color b) && gloss a == gloss b && sameColor (glow a) (glow b))

-- | The same with three copies of the things, far apart, so that the list is
-- long enough for a cut.
findInCopies :: Int -> [Thing] -> Either Flaw ()
findInCopies depth things = findFight (depth `mod` 5) (concatMap (\far -> map (moved far) things) [0, 1000, 2000])

moved :: Int -> Thing -> Thing
moved far thing = thing {shape = case shape thing of { Ball p r -> Ball (off p) r; Block p q -> Block (off p) (off q) }}
  where
    off p = p {px = px p + far}
