{-# LANGUAGE GHC2024 #-}
{-# OPTIONS_GHC -Wno-x-partial #-}
-- | Five derivations of a fast program from a definition, with one law for each
-- step (`ChainLaws.hs`). Each step gives the parameters of the law and the
-- place where it is used. `tests` compares the two sides of the law, at that
-- place, with the function before the step and the one after it, and tests
-- the premise. So a step that is not an instance of its law fails, and so
-- does one whose premise is false at a list that is tested.
module Chains where

import Data.Function (on)
import Data.List (inits, sortBy, tails)
import Data.Map.Strict qualified as M
import Data.Maybe (listToMaybe)
import ChainLaws

-- | From the slow function to the fast one: the functions, and a step between
-- each two of them. `fits` is the place with the left side of the law, or
-- with the right side after `back`; `gives` is the place with the other side.
data Chain s t = Chain { chain :: String, functions :: [(String, s -> t)], steps :: [Step s t], wrong :: (Int, String, s -> t) }
data Step s t = Step { law, says :: String, fits, gives :: s -> t, premise :: s -> Bool }

step :: String -> String -> Law p s' t' -> ((s' -> t') -> s -> t) -> (s -> [p]) -> Step s t
step name why l at params = Step name why (at (left l)) (at (right l)) (all (needs l) . params)

back :: Step s t -> Step s t
back s = s { fits = gives s, gives = fits s }

-- ---- 1. The h-index: the greatest h such that h papers have at least h citations each

falling :: [Int] -> [Int]
falling = sortBy (flip compare)

hIndex :: Chain [Int] Int
hIndex = Chain "HIndex"
  [ ("by the definition", h0), ("of the list in falling order", h1), ("counting stops at the first small one", h2), ("one look for each h", h3)
  , ("stops at the first h that fails", h4), ("how many h pass", h5), ("along the list", h6), ("one loop", h7), ("the count is the counter", h8) ]
  [ step "anyOrder" "the order of the papers does not matter" (anyOrder falling h0) id (\xs -> [(take i xs, x, y, zs) | (i, x : y : zs) <- zip [0 ..] (tails xs)])
  , step "stopEarly" "in falling order those with at least h stand in front" (stopEarly' ()) (\f xs -> let ys = falling xs in maximum [h | h <- [0 .. length ys], length (f (h, ys)) >= h]) hs
  , step "place" "at least h have at least h if the h-th has" (place' ()) (\f xs -> let ys = falling xs in maximum (0 : [h | h <- [1 .. length ys], f (h, ys)])) hs
  , step "stopEarly" "if h fails, all above fail" (stopEarly'' ()) (\f xs -> let ys = falling xs in maximum (0 : map fst (f [(h, ys !! (h - 1)) | h <- [1 .. length ys]]))) (\xs -> let ys = falling xs in [[(h, ys !! (h - 1)) | h <- [1 .. length ys]]])
  , step "special" "the largest of 1, 2, 3 .. is their number" (special (\ns -> ns == [1 .. length ns]) (maximum . (0 :)) length) (\f xs -> let ys = falling xs in f (takeWhile (\h -> ys !! (h - 1) >= h) [1 .. length ys])) (\xs -> [xs, [1 .. length xs]])
  , step "alongside" "the h-th element is met on the way" (alongside (\i y -> y >= i + 1)) (\f xs -> length (takeWhile id (f (falling xs)))) (const [()])
  , step "oneLoop" "nothing is built" (oneLoop (\() n -> 1 + n) 0 (\(h, ys) -> case ys of { y : zs | y >= h + 1 -> Just ((), (h + 1, zs)); _ -> Nothing })) (\f xs -> f (0 :: Int, falling xs)) (const [()])
  , Step "-" "the number of turns is the counter: no law of the list" h7 h8 (const True) ]
  (8, "the last test is weak: a paper with h citations counts for h + 1", \xs -> let { go h (y : ys) | h <= y = go (h + 1) ys; go h _ = h } in go 0 (falling xs))
  where
    hs xs = [(h, falling xs) | h <- [1 .. length xs]]
    -- the law for each h, with h as part of the argument
    stopEarly' () = Law (\(h, ys) -> left (stopEarly (>= h)) ys) (\(h, ys) -> right (stopEarly (>= h)) ys) (\(h, ys) -> needs (stopEarly (>= h)) ys)
    place' () = Law (\(h, ys) -> left (place (>= h)) (h, ys)) (\(h, ys) -> right (place (>= h)) (h, ys)) (\(h, ys) -> needs (place (>= h)) ys)
    stopEarly'' () = stopEarly (\(h, y) -> y >= h)

h0, h1, h2, h3, h4, h5, h6, h7, h8 :: [Int] -> Int
h0 xs = maximum [h | h <- [0 .. length xs], length (filter (>= h) xs) >= h]
h1 = h0 . falling
h2 xs = let ys = falling xs in maximum [h | h <- [0 .. length ys], length (takeWhile (>= h) ys) >= h]
h3 xs = let ys = falling xs in maximum (0 : [h | h <- [1 .. length ys], ys !! (h - 1) >= h])
h4 xs = let ys = falling xs in maximum (0 : takeWhile (\h -> ys !! (h - 1) >= h) [1 .. length ys])
h5 xs = let ys = falling xs in length (takeWhile (\h -> ys !! (h - 1) >= h) [1 .. length ys])
h6 xs = length (takeWhile id (zipWith (\i y -> y >= i + 1) [0 ..] (falling xs)))
h7 = go 0 . falling
  where { go h (y : ys) | y >= h + 1 = 1 + go (h + 1) ys; go _ _ = 0 :: Int }
h8 = go 0 . falling  -- the challenge's `scan`
  where { go h (y : ys) | h < y = go (h + 1) ys; go h _ = h }

-- ---- 2. The largest sum of a run of adjacent elements

segment :: Chain [Integer] Integer
segment = Chain "Segment"
  [("by the definition", s0), ("the best for each beginning", s1), ("each by one fold", s2), ("all in one table", s3), ("no table", s4), ("from the left", s5)]
  [ step "promote" "the best of all is the best of the bests" (promote top max) (\f xs -> f [map sum (inits rest) | rest <- tails xs]) (\xs -> [(map sum (inits ys), map sum (inits zs)) | (ys, zs) <- zip (tails xs) (drop 1 (tails xs))])
  , step "foldFusion" "+ distributes over max" (foldFusion (top . map sum) (\x is -> [] : map (x :) is) [[]] grow) (\f xs -> foldr max 0 [f rest | rest <- tails xs]) ends
  , step "table" "the best from here is made from the best from the next" (table (foldr grow 0) (\x bs -> grow x (head bs))) (\f -> foldr max 0 . f) ends
  , step "foldFusion" "of the table only its first and its largest are used" (foldFusion (\bs -> (foldr max 0 bs, head bs)) (\x bs -> grow x (head bs) : bs) [0] wider) (\f -> fst . f) ends
  , step "mirror" "the largest sum is the same from the other side" (mirror fst wider (0, 0)) id (: []) ]
  (3, "the best run is not allowed to be empty in the middle: no 0 in the step", \xs -> foldr max 0 (foldr (\x bs -> x + head bs : bs) [0] xs))
  where
    top = foldr max 0
    grow x b = max 0 (x + b)
    wider x (t, b) = let b' = max 0 (x + b) in (max b' t, b')
    ends xs = [(x, rest) | x : rest <- tails xs]

-- | Step 2 again at `Int`, where sums wrap around: there the law says nothing.
plusOverMax :: Law (Int, [Int]) [Int] Int
plusOverMax = foldFusion (foldr max 0 . map sum) (\x is -> [] : map (x :) is) [[]] (\x b -> max 0 (x + b))

s0, s1, s2, s3, s4, s5 :: [Integer] -> Integer
s0 xs = maximum [sum run | rest <- tails xs, run <- inits rest]
s1 xs = foldr max 0 [foldr max 0 (map sum (inits rest)) | rest <- tails xs]
s2 xs = foldr max 0 [foldr (\x b -> max 0 (x + b)) 0 rest | rest <- tails xs]
s3 xs = foldr max 0 (foldr (\x bs -> max 0 (x + head bs) : bs) [0] xs)
s4 = fst . foldr (\x (t, b) -> let b' = max 0 (x + b) in (max b' t, b')) (0, 0)
s5 = go 0 0  -- the challenge's `walk`
  where { go t _ [] = t; go t b (x : xs) = let b' = max 0 (b + x) in go (max t b') b' xs }

-- ---- 3. The value of more than half of the elements of a list

majority :: Chain [Int] (Maybe Int)
majority = Chain "Majority"
  [("by the definition", m0), ("one candidate, from pairing off", m1), ("those that are left, as a number", m2), ("from the left", m3)]
  [ step "candidate" "what has the majority is left when different ones are paired off" (candidate most (listToMaybe . foldr cancel [])) id (: [])
  , back (step "foldFusion" "those that are left are all the same" (foldFusion several count' Nothing cancel) (\f xs -> checked xs (listToMaybe (f xs))) ends)
  , Step "mirror" "a majority is one from either side" (\xs -> left (from xs) xs) (\xs -> right (from xs) xs) (\xs -> needs (from xs) xs) ]
  (1, "the candidate is not tested", listToMaybe . foldr cancel [])
  where
    from xs = mirror (checked xs . fmap fst) count' Nothing
    several = maybe [] (\(x, n) -> replicate n x)
    ends xs = [(x, rest) | x : rest <- tails xs]

most :: [Int] -> Int -> Bool
most xs x = 2 * length (filter (== x) xs) > length xs

checked :: [Int] -> Maybe Int -> Maybe Int
checked xs c = case c of { Just x | most xs x -> Just x; _ -> Nothing }

cancel :: Int -> [Int] -> [Int]
cancel x kept = if all (== x) kept then x : kept else drop 1 kept

count' :: Int -> Maybe (Int, Int) -> Maybe (Int, Int)
count' x kept = case kept of
  Nothing -> Just (x, 1)
  Just (y, n) | x == y -> Just (y, n + 1)
              | n == 1 -> Nothing
              | otherwise -> Just (y, n - 1)

m0, m1, m2, m3 :: [Int] -> Maybe Int
m0 xs = listToMaybe (filter (most xs) xs)
m1 xs = checked xs (listToMaybe (foldr cancel [] xs))
m2 xs = checked xs (fst <$> foldr count' Nothing xs)
m3 xs = checked xs (vote Nothing xs)  -- the challenge's `majority`
  where vote kept ys = case ys of { [] -> fst <$> kept; y : zs -> vote (count' y kept) zs }

-- ---- 4. A sort by runs; elements that compare equal differ in the second component

type Pair = (Int, Int)

runSort :: Chain [Pair] [Pair]
runSort = Chain "RunSort"
  [ ("by insertion", r0), ("in pieces, then merged", r1), ("a piece that rises is taken as it is", r2), ("one that falls is turned round", r3)
  , ("turned round while it is read", r4), ("no list of pieces before", r5), ("merged in rounds", r6) ]
  [ step "promote" "the sort of two lists is the merge of their sorts" (promote slowly merge) (. cut) (\xs -> zip (cut xs) (drop 1 (cut xs)))
  , step "special" "a list that rises is sorted" (special rises slowly id) (\f -> foldr merge [] . map f . cut) cut
  , step "special" "a list that falls strictly is sorted when turned round" (special falls slowly turned) (\f -> foldr merge [] . map (\p -> if rises p then p else f p) . cut) cut
  , step "accumulate" "to append at the end is to put in front, from the other side" (accumulate (flip (++)) [] (: [])) (\f -> foldr merge [] . map (\p -> if rises p then p else f p) . cut) (\xs -> [(a, b, c) | [a, b, c] <- [take 3 (cut xs)]])
  , step "oneLoop" "each piece is turned as it is cut" (oneLoop (\p ps -> upright p : ps) [] next) (\f -> foldr merge [] . f) (const [()])
  , step "balance" "merging is associative" (balance merge []) (. runs) (\xs -> [(slowly a, slowly b, slowly c) | (a, b, c) <- [(take 2 xs, take 2 (drop 2 xs), drop 4 xs)]]) ]
  (5, "a piece that falls may have ties, so these change places", foldr merge [] . (let { go [] = []; go xs = let p = front (>=) xs in (if length p > 1 then reverse p else front (<=) xs) : go (drop (max (length p) 1 `max` (if length p > 1 then 0 else length (front (<=) xs))) xs) } in go))
  where upright p = if rises p then p else foldl (flip (:)) [] p

by :: Pair -> Pair -> Ordering
by = compare `on` fst

slowly, turned :: [Pair] -> [Pair]
slowly = foldr put []
  where { put x (y : ys) | GT <- by x y = y : put x ys; put x ys = x : ys }
turned = foldr (\x ys -> ys ++ [x]) []

merge :: [Pair] -> [Pair] -> [Pair]
merge xs ys = case (xs, ys) of { ([], _) -> ys; (_, []) -> xs; (a : as, b : bs) | GT <- by a b -> b : merge xs bs | otherwise -> a : merge as ys }

-- | The longest prefix in which the keys of all neighbours pass the test.
front :: (Int -> Int -> Bool) -> [Pair] -> [Pair]
front ok xs = case xs of { a : b : rest | ok (fst a) (fst b) -> a : front ok (b : rest); a : _ -> [a]; [] -> [] }

next :: [Pair] -> Maybe ([Pair], [Pair])
next xs = case xs of { [] -> Nothing; a : b : _ | fst a > fst b -> Just (splitAt (length (front (>) xs)) xs); _ -> Just (splitAt (length (front (<=) xs)) xs) }

cut, runs :: [Pair] -> [[Pair]]
cut xs = maybe [] (\(p, rest) -> p : cut rest) (next xs)
runs xs = maybe [] (\(p, rest) -> (if rises p then p else foldl (flip (:)) [] p) : runs rest) (next xs)

rises, falls :: [Pair] -> Bool
rises p = length (front (<=) p) == length p
falls p = length (front (>) p) == length p

r0, r1, r2, r3, r4, r5, r6 :: [Pair] -> [Pair]
r0 = slowly
r1 = foldr merge [] . map slowly . cut
r2 = foldr merge [] . map (\p -> if rises p then p else slowly p) . cut
r3 = foldr merge [] . map (\p -> if rises p then p else turned p) . cut
r4 = foldr merge [] . map (\p -> if rises p then p else foldl (flip (:)) [] p) . cut
r5 = foldr merge [] . runs
-- the challenge's `sorted`, which also collects a rising run as it is read
r6 = rounds . runs
  where { rounds [] = []; rounds [p] = p; rounds (a : b : rest) = rounds (merge a b : pairs rest); pairs (a : b : rest) = merge a b : pairs rest; pairs rest = rest }

-- ---- 5. The largest choice of books on a shelf that are in order; of several such choices, the one that keeps the first book on which they differ

data Book = Book { spot :: Int, key :: Int } deriving (Eq, Show)

shelf :: Chain [Int] [Int]
shelf = Chain "ShelfCheck"
  [("by the wish: of all choices", k0), ("only choices that rise", k1), ("one for each first book", k2), ("with their lengths", k3), ("only those that no other one beats, by key", k4)]
  [ step "foldFusion" "what does not rise never rises again" (foldFusion (filter rising) (\b cs -> map (b :) cs ++ cs) [[]] extend) (\f -> spots . best . f . books) ends
  , step "foldFusion" "of the choices with one first book only the best can win" (foldFusion firsts extend [[]] (\b cs -> (b : best (fitting b cs)) : cs)) (\f -> spots . best . f . books) ends
  , back (step "foldFusion" "a choice and its length" (foldFusion (map snd) measured [(0, [])] (\b cs -> (b : best (fitting b cs)) : cs)) (\f -> spots . best . f . books) ends)
  , step "foldFusion" "a choice that another one beats is never asked for" (unbeaten climb) (\f -> spots . longest . M.elems . f . books) ends ]
  (4, "a book does not go before one with the same key", spots . longest . M.elems . foldr climbWrong (stairs [(0, [])]) . books)
  where
    firsts cs = [best (c : [d | d <- cs, map spot (take 1 d) == map spot (take 1 c)]) | c <- distinct cs]
    distinct cs = [c | (i, c) <- zip [0 :: Int ..] cs, map spot (take 1 c) `notElem` [map spot (take 1 d) | d <- take i cs]]

ends :: [Int] -> [(Book, [Book])]
ends xs = [(b, rest) | b : rest <- tails (books xs)]

type Stairs = M.Map (Either Int ()) (Int, [Book])

unbeaten :: (Book -> Stairs -> Stairs) -> Law (Book, [Book]) [Book] Stairs
unbeaten next' = foldFusion stairs measured [(0, [])] next'

premiseOf4 :: (Book -> Stairs -> Stairs) -> [Int] -> Bool
premiseOf4 next' = all (needs (unbeaten next')) . ends

-- | The choices that no other one beats, by the key of their first book.
stairs :: [(Int, [Book])] -> Stairs
stairs cs = M.fromList [(k, c) | c@(_, bs) <- cs, let k = top bs, not (any (beats c) cs)]
  where
    beats (n, bs) (m, ds) = top ds >= top bs && (m > n || m == n && map spot (take 1 ds) /= map spot (take 1 bs) && earlier ds bs)
    earlier ds bs = case (ds, bs) of { (d : _, b : _) -> spot d < spot b; (_ : _, []) -> True; _ -> False }

books :: [Int] -> [Book]
books = zipWith Book [1 ..]

spots :: [Book] -> [Int]
spots = map spot

rising :: [Book] -> Bool
rising bs = and (zipWith ((<=) `on` key) bs (drop 1 bs))

before :: Book -> [Book] -> Bool
before b c = case c of { [] -> True; d : _ -> key b <= key d }

fitting :: Book -> [[Book]] -> [[Book]]
fitting b = filter (before b)

extend :: Book -> [[Book]] -> [[Book]]
extend b cs = map (b :) (fitting b cs) ++ cs

-- | The longest choice, and of equally long ones the one that keeps the first
-- book on which they differ.
best :: [[Book]] -> [Book]
best = foldr better []
  where better c d = case compare (length c) (length d) of { GT -> c; LT -> d; EQ -> if map spot c <= map spot d then c else d }

longest :: [(Int, [Book])] -> [Book]
longest = snd . foldr (\c d -> if fst c > fst d || fst c == fst d && first c <= first d then c else d) (0, [])
  where first = map spot . take 1 . snd

measured :: Book -> [(Int, [Book])] -> [(Int, [Book])]
measured b cs = let (n, c) = foldr (\d e -> if fst d >= fst e then d else e) (0, []) [d | d <- cs, before b (snd d)] in (n + 1, b : c) : cs

-- | The key of the first book; an empty choice has a key after all others.
top :: [Book] -> Either Int ()
top c = case c of { b : _ -> Left (key b); [] -> Right () }

-- | The lengths fall as the keys rise, so the first choice that fits is the
-- longest.
climb, climbWrong, climbKept, climbOnce :: Book -> Stairs -> Stairs
climb = climbBy (\i n -> i <= n) True
climbKept = climbBy (\i n -> i < n) True
climbOnce = climbBy (\i n -> i <= n) False

-- | The first argument says which of the choices before this book are removed,
-- given their length and the new one; the second says whether the search
-- continues after the first.
climbBy :: (Int -> Int -> Bool) -> Bool -> Book -> Stairs -> Stairs
climbBy beaten on' b m = M.insert k (n, b : c) (clear m)
  where
    k = Left (key b)
    n = maybe 0 (fst . snd) fit + 1
    c = maybe [] (snd . snd) fit
    fit = M.lookupGE k m
    clear t = case M.lookupLE k t of { Just (l, (i, _)) | beaten i n -> (if on' then clear else id) (M.delete l t); _ -> t }
climbWrong b m = let { fit = M.lookupGT (Left (key b)) m; n = maybe 0 (fst . snd) fit + 1 } in M.insert (Left (key b)) (n, b : maybe [] (snd . snd) fit) (M.filterWithKey (\l (i, _) -> l > Left (key b) || i > n) m)

k0, k1, k2, k3, k4 :: [Int] -> [Int]
k0 = spots . best . filter rising . foldr (\b cs -> map (b :) cs ++ cs) [[]] . books
k1 = spots . best . foldr extend [[]] . books
k2 = spots . best . foldr (\b cs -> (b : best (fitting b cs)) : cs) [[]] . books
k3 = spots . longest . foldr measured [(0, [])] . books
k4 = k4With climb

k4With :: (Book -> Stairs -> Stairs) -> [Int] -> [Int]
k4With next' = spots . longest . M.elems . foldr next' (M.singleton (Right ()) (0, [])) . books
