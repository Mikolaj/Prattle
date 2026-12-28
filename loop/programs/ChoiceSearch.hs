-- | A program with more than one right answer: a cheapest way from one vertex
-- to another, of which there may be many. There are two prototypes that take
-- any of them, a judge that says whether an answer is right, and a fast
-- program, which gives a right answer but not always that of a prototype.
module ChoiceSearch where

import Assoc (Map)
import Assoc qualified as Map
import Numeric.Natural (Natural)

-- | From, to, cost.
data Edge = Edge Int Int Natural

-- | The cost, and the vertices from the goal back to the start.
type Way = (Natural, [Int])

-- | One round for each edge: after k rounds it has the best ways that use at
-- most k edges.
shortest :: [Edge] -> Int -> Int -> Maybe Way
shortest es s t = Map.lookup t (foldl' further [(s, (0, [s]))] es)
  where
    further ways _ = foldl' (\m (w, new) -> Map.insertWith better w new m) ways
      [(w, (d + c, w : p)) | Edge u w c <- es, Just (d, p) <- [Map.lookup u ways]]

better :: Way -> Way -> Way
better new old = case compare (fst new) (fst old) of
  LT -> new
  GT -> old
  EQ -> anyOf old new

-- | Either is fine. This one takes the first.
anyOf :: Way -> Way -> Way
anyOf x _ = x

-- | Every way from s to t with at most n edges.
every :: Int -> [Edge] -> Int -> Int -> [Way]
every n es s t = [(0, [s]) | s == t]
  ++ [(d + c, t : p) | n > 0, Edge u w c <- es, w == t, (d, p) <- every (n - 1) es s u]

-- | The same as `shortest`, but it lists all ways.
shortest2 :: [Edge] -> Int -> Int -> Maybe Way
shortest2 es s t = case every (length es) es s t of
  [] -> Nothing
  w : ws -> Just (foldl' (flip better) w ws)

judge :: [Edge] -> Int -> Int -> Maybe Way -> Bool
judge es s t answer = case answer of
  Nothing -> null ways
  Just w -> w `elem` ways && all ((fst w <=) . fst) ways
  where
    ways = every (length es) es s t

-- | Dijkstra: takes the cheapest open vertex next, and stops when it is the
-- goal.
fast :: [Edge] -> Int -> Int -> Maybe Way
fast es s t = go [(0, s)] [(s, (0, [s]))]
  where
    from = Map.fromListWith (flip (++)) [(u, [(w, c)]) | Edge u w c <- es]
    go open ways = case open of
      [] -> Nothing
      (d, u) : rest
        | u == t -> Map.lookup u ways
        | otherwise ->
            uncurry go (foldl' (relax d (maybe [] snd (Map.lookup u ways))) (rest, ways) (Map.findWithDefault [] u from))
    relax :: Natural -> [Int] -> ([(Natural, Int)], Map Way) -> (Int, Natural) -> ([(Natural, Int)], Map Way)
    relax d p (open, ways) (w, c)
      | maybe True ((d + c <) . fst) (Map.lookup w ways) = (put (d + c, w) open, Map.insert w (d + c, w : p) ways)
      | otherwise = (open, ways)

-- | Inserts into a sorted list that has each pair once.
put :: (Natural, Int) -> [(Natural, Int)] -> [(Natural, Int)]
put x [] = [x]
put x (y : ys) = case compare x y of { LT -> x : y : ys; EQ -> y : ys; GT -> y : put x ys }

-- | What has to hold for all edges and vertices.
allRight :: [Edge] -> Int -> Int -> Bool
allRight es s t = judge es s t (shortest es s t) && judge es s t (shortest2 es s t) && judge es s t (fast es s t)
