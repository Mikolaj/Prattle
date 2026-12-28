{-# LANGUAGE GHC2024 #-}
-- | The complete list of laws, written before any step was.
--
-- A law is an equation between two functions, with a premise about its
-- parameters. A step of a chain is an instance of a law: at one place, the
-- function before the step has the left side with the parameters filled in, and
-- the function after the step has the right side there, or the reverse. So a
-- law that is used in two chains is the same Haskell function in both, and not
-- only the same word.
module ChainLaws where

import Data.List (tails)

-- | `needs` is tested at a value of type @p@; where it fails, the law says
-- nothing.
data Law p s t = Law { left, right :: s -> t, needs :: p -> Bool }

-- | 1. If a result does not change when two neighbours are swapped, it is the
-- result for the sorted list.
anyOrder :: Eq t => ([a] -> [a]) -> ([a] -> t) -> Law ([a], a, a, [a]) [a] t
anyOrder sortIt f = Law f (f . sortIt) (\(xs, y, z, zs) -> f (xs ++ y : z : zs) == f (xs ++ z : y : zs))

-- | 2. If a test holds up to some place and nowhere after it, filtering is the
-- same as stopping early. The premise is about the given list.
stopEarly :: (a -> Bool) -> Law [a] [a] [a]
stopEarly p = Law (filter p) (takeWhile p) (\xs -> not (any p (dropWhile p xs)))

-- | 3. A function applied after a fold can be moved into the fold. Read from
-- right to left: the state of a loop is kept in another form, and @f@ says
-- which old state it stands for. The premise is tested at the states that the
-- fold reaches.
foldFusion :: Eq c => (b -> c) -> (a -> b -> b) -> b -> (a -> c -> c) -> Law (a, [a]) [a] c
foldFusion f g e h = Law (f . foldr g e) (foldr h (f e)) (\(x, xs) -> let y = foldr g e xs in f (g x y) == h x (f y))

-- | 4. The result of a function for a list in pieces is combined from its
-- results for the pieces.
promote :: Eq t => ([a] -> t) -> (t -> t -> t) -> Law ([a], [a]) [[a]] t
promote f (<+>) = Law (f . concat) (foldr (<+>) (f []) . map f) (\(xs, ys) -> f (xs ++ ys) == f xs <+> f ys)

-- | 5. The results for all suffixes of a list, where each is computed from
-- those for the shorter suffixes: a table, filled from the right.
table :: Eq t => ([a] -> t) -> (a -> [t] -> t) -> Law (a, [a]) [a] [t]
table f g = Law (map f . tails) (foldr (\x ts -> g x ts : ts) [f []]) (\(x, xs) -> f (x : xs) == g x (map f (tails xs)))

-- | 6. Two folds over one list are one fold with a pair as its state.
together :: (a -> b -> b) -> b -> (a -> c -> c) -> c -> Law () [a] (b, c)
together f a g b = Law (\xs -> (foldr f a xs, foldr g b xs)) (foldr (\x (p, q) -> (f x p, g x q)) (a, b)) (const True)

-- | 7. What is combined from the right can be accumulated from the left, if the
-- operation is associative and has a unit.
accumulate :: Eq m => (m -> m -> m) -> m -> (a -> m) -> Law (m, m, m) [a] m
accumulate (<+>) e h = Law (foldr (\x r -> h x <+> r) e) (foldl (\r x -> r <+> h x) e) (\(a, b, c) -> (a <+> b) <+> c == a <+> (b <+> c) && e <+> a == a && a <+> e == a)

-- | 8. If the result read from a right fold is the same for the reversed list,
-- the fold may go from the left.
mirror :: Eq c => (b -> c) -> (a -> b -> b) -> b -> Law [a] [a] c
mirror k g e = Law (k . foldr g e) (k . foldl (flip g) e) (\xs -> k (foldr g e (reverse xs)) == k (foldr g e xs))

-- | 9. A chain of an associative operation can be evaluated in any grouping,
-- here in rounds that combine neighbours.
balance :: Eq m => (m -> m -> m) -> m -> Law (m, m, m) [m] m
balance (<+>) e = Law (foldr (<+>) e) rounds (\(a, b, c) -> (a <+> b) <+> c == a <+> (b <+> c) && e <+> a == a && a <+> e == a)
  where
    rounds ms = case ms of { [] -> e; [m] -> m; a : b : rest -> rounds ((a <+> b) : pairs rest) }
    pairs ms = case ms of { a : b : rest -> (a <+> b) : pairs rest; _ -> ms }

-- | 10. Instead of searching for an element that passes a test, take the only
-- candidate and test it.
candidate :: Eq a => ([a] -> a -> Bool) -> ([a] -> Maybe a) -> Law [a] [a] (Maybe a)
candidate p guess = Law (\xs -> case filter (p xs) xs of { x : _ -> Just x; [] -> Nothing })
  (\xs -> case guess xs of { Just x | p xs x -> Just x; _ -> Nothing })
  (\xs -> all (\x -> not (p xs x) || guess xs == Just x) xs && maybe True (`elem` xs) (guess xs))

-- | 11. If a test holds up to some place and nowhere after it, then at least n
-- elements come before the first that fails it exactly if the n-th element
-- passes. For n from 1 to the length.
place :: (a -> Bool) -> Law [a] (Int, [a]) Bool
place p = Law (\(n, xs) -> length (takeWhile p xs) >= n) (\(n, xs) -> p (xs !! (n - 1))) (\xs -> not (any p (dropWhile p xs)))

-- | 12. Going through the indices and looking up each element is the same as
-- going along the list with a counter.
alongside :: (Int -> a -> b) -> Law () [a] [b]
alongside g = Law (\xs -> [g i (xs !! i) | i <- [0 .. length xs - 1]]) (zipWith g [0 ..]) (const True)

-- | 13. A function that builds a list step by step and a fold over that list
-- are one loop without the list. The loop terminates for the lists that are
-- tested.
oneLoop :: (a -> b -> b) -> b -> (s -> Maybe (a, s)) -> Law () s b
oneLoop f e next = Law (foldr f e . build) go (const True)
  where
    build s = maybe [] (\(x, t) -> x : build t) (next s)
    go s = maybe e (\(x, t) -> f x (go t)) (next s)

-- | 14. For arguments of a certain kind there is a shorter way.
special :: Eq t => (s -> Bool) -> (s -> t) -> (s -> t) -> Law s s t
special p f g = Law f (\x -> if p x then g x else f x) (\x -> not (p x) || f x == g x)
