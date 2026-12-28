-- | A map as a balanced tree: insertion with a function for a key that is
-- already there, and deletion, with the rotations that keep the sizes of the
-- two sides similar.
module GrownTree where

-- | The size, the key, the value, and the left and the right subtree.
data Map = Tip | Bin Int Int Int Map Map

size :: Map -> Int
size Tip = 0
size (Bin s _ _ _ _) = s

node :: Int -> Int -> Map -> Map -> Map
node k v l r = Bin (size l + size r + 1) k v l r

balance :: Int -> Int -> Map -> Map -> Map
balance k v l r
  | size l + size r <= 1 = node k v l r
  | size r > 3 * size l = rotateL k v l r
  | size l > 3 * size r = rotateR k v l r
  | otherwise = node k v l r

-- | Where no guard of the first clause holds, the second clause is used.
rotateL, rotateR :: Int -> Int -> Map -> Map -> Map
rotateL k v l (Bin _ rk rv rl rr)
  | size rl < 2 * size rr = node rk rv (node k v l rl) rr
  | Bin _ mk mv ml mr <- rl = node mk mv (node k v l ml) (node rk rv mr rr)
rotateL k v l r = node k v l r
rotateR k v (Bin _ lk lv ll lr) r
  | size lr < 2 * size ll = node lk lv ll (node k v lr r)
  | Bin _ mk mv ml mr <- lr = node mk mv (node lk lv ll ml) (node k v mr r)
rotateR k v l r = node k v l r

insertWith :: (Int -> Int -> Int) -> Int -> Int -> Map -> Map
insertWith _ k v Tip = Bin 1 k v Tip Tip
insertWith f k v (Bin s y w l r) = case compare k y of
  LT -> balance y w (insertWith f k v l) r
  GT -> balance y w l (insertWith f k v r)
  EQ -> Bin s y (f v w) l r

delete :: Int -> Map -> Map
delete _ Tip = Tip
delete k (Bin _ y w l r) = case compare k y of
  LT -> balance y w (delete k l) r
  GT -> balance y w l (delete k r)
  EQ -> glue l r

glue :: Map -> Map -> Map
glue Tip r = r
glue l Tip = l
glue l r = case takeMin r of
  Just ((k, v), r') -> balance k v l r'
  Nothing -> l

-- | The least key with its value, and the rest.
takeMin :: Map -> Maybe ((Int, Int), Map)
takeMin Tip = Nothing
takeMin (Bin _ k v l r) = case takeMin l of
  Nothing -> Just ((k, v), r)
  Just (kv, l') -> Just (kv, balance k v l' r)

find :: Int -> Map -> Maybe Int
find _ Tip = Nothing
find k (Bin _ y w l r) = case compare k y of
  LT -> find k l
  GT -> find k r
  EQ -> Just w

toList :: Map -> [(Int, Int)]
toList t = go t []
  where
    go Tip rest = rest
    go (Bin _ k v l r) rest = go l ((k, v) : go r rest)

-- | A tree that is built by insertion: the values with the same key are added
-- up.
fromList :: [(Int, Int)] -> Map
fromList = foldl (\m (k, v) -> insertWith (+) k v m) Tip
