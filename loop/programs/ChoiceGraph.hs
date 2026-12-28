-- | A program with more than one right answer: the groups of vertices of a
-- graph that reach each other, each group after those that it points to. Many
-- orders are right. There are a prototype that takes any of them, a judge
-- that says whether an answer is right, and a fast program, which gives a
-- right answer but often not that of the prototype.
module ChoiceGraph where

import Assoc (Map)
import Assoc qualified as Map
import Data.List (delete, nub, sort)

-- | For each vertex, those that it points to; one that is not a key does not
-- count.
type Graph = Map [Int]

-- | What a vertex reaches, including itself.
reach :: Graph -> Int -> [Int]
reach g v = foldl' further [v] (Map.keys g)
  where
    further met _ = met ++ nub (sort [w | u <- met, w <- Map.findWithDefault [] u g, Map.member w g, w `notElem` met])

-- | Any of the numbers is fine. This one takes the first.
pick :: Int -> [Int] -> Int
pick x _ = x

-- | The prototype: repeatedly takes any group that points to no other one among
-- those that are left.
groups :: Graph -> [[Int]]
groups g = go (Map.keys g)
  where
    left `reaches` v = [w | w <- left, w `elem` reach g v]
    go left = case [v | v <- left, all (elem v . reach g) (left `reaches` v)] of
      [] -> []  -- nothing is left
      v : vs -> let c = left `reaches` pick v vs in anyOrder c : go (filter (`notElem` c) left)

anyOrder :: [Int] -> [Int]
anyOrder [] = []
anyOrder (x : xs) = let y = pick x xs in y : anyOrder (delete y (x : xs))

judge :: Graph -> [[Int]] -> Bool
judge g cs = sort (concat cs) == Map.keys g && right cs
  where
    right [] = True
    right (c : later) = not (null c) && and [w `elem` reach g v | v <- c, w <- c]
      && and [w `notElem` reach g v | v <- c, w <- concat later] && right later

-- | The state of the walk: the next number, the number of each vertex met, the
-- vertices that have no group yet, and the groups.
data Walk = Walk !Int !(Map Int) [Int] [[Int]]

-- | Tarjan's walk: each vertex and each edge once.
fast :: Graph -> [[Int]]
fast g = case foldl' root (Walk 0 [] [] []) (Map.keys g) of Walk _ _ _ cs -> reverse cs
  where
    done = maxBound
    root w@(Walk _ number _ _) v = if Map.member v number then w else fst (visit w v)
    visit (Walk n number open cs) v =
      let (Walk n' number' open' cs', low) =
            foldl' edge (Walk (n + 1) (Map.insert v n number) (v : open) cs, n) (Map.findWithDefault [] v g)
          (inside, rest) = span (/= v) open'
          c = v : reverse inside
      in if low < n then (Walk n' number' open' cs', low)
         else (Walk n' (foldl' (\m u -> Map.insert u done m) number' c) (drop 1 rest) (c : cs'), done)
    edge (w@(Walk _ number _ _), low) u
      | Map.notMember u g = (w, low)
      | otherwise = case Map.lookup u number of
          Just k -> (w, min low k)
          Nothing -> let (w', k) = visit w u in (w', min low k)

-- | What has to hold for every list of edges, given by the vertex at which they
-- start.
bothRight :: [(Int, [Int])] -> Bool
bothRight edges = judge g (groups g) && judge g (fast g)
  where
    g = Map.fromList edges
